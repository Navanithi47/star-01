package com.clutterx.app

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ExifInterface
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.StatFs
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkInfo
import androidx.work.WorkManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.time.Instant
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.clutterx.app/device_platform"
        private const val MEDIA_OBSERVER_CHANNEL = "com.clutterx.app/media_observer"
        private const val REQ_CAMERA = 1001
        private const val REQ_MEDIA = 1002
        private const val REQ_DELETE_MEDIA = 1003
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingAction: String? = null
    private val mediaExecutor = Executors.newFixedThreadPool(2)
    private var mediaContentObserver: ContentObserver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPermissionsStatus" -> result.success(buildPermissionsStatus())
                    "requestCameraPermission" -> handleCameraRequest(result)
                    "requestMediaPermission" -> handleMediaRequest(result)
                    "openAppSettings" -> {
                        openAppSettingsScreen()
                        result.success(true)
                    }
                    "getDeviceConditions" -> result.success(buildDeviceConditions())
                    "scanGalleryMedia" -> {
                        val limit = (call.argument<Number>("limit")?.toInt() ?: 30).coerceIn(1, 200)
                        val offset = (call.argument<Number>("offset")?.toInt() ?: 0).coerceAtLeast(0)
                        mediaExecutor.execute {
                            try {
                                val page = queryMediaStorePage(limit, offset)
                                runOnUiThread { result.success(page) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("MEDIASTORE_ERROR", e.message, null)
                                }
                            }
                        }
                    }
                    "loadMediaThumbnail" -> {
                        val uriString = call.argument<String>("uri")
                        val width = (call.argument<Number>("width")?.toInt() ?: 200).coerceIn(48, 512)
                        val height = (call.argument<Number>("height")?.toInt() ?: 200).coerceIn(48, 512)
                        val mediaType = call.argument<String>("mediaType") ?: "image"
                        val mediaId = call.argument<Number>("mediaId")?.toLong() ?: -1L
                        if (uriString.isNullOrBlank()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        mediaExecutor.execute {
                            val bytes = loadThumbnailBytes(uriString, mediaId, mediaType, width, height)
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    "getMediaStorageSummary" -> {
                        mediaExecutor.execute {
                            try {
                                val summary = queryMediaStorageSummary()
                                runOnUiThread { result.success(summary) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("MEDIASTORE_SUMMARY_ERROR", e.message, null)
                                }
                            }
                        }
                    }
                    "compressImageAdaptive" -> {
                        val uriString = call.argument<String>("uri")
                        val targetFormat = call.argument<String>("targetFormat") ?: "jpeg"
                        val quality = (call.argument<Number>("quality")?.toInt() ?: 88).coerceIn(1, 100)
                        val maxDimension = call.argument<Number>("maxDimension")?.toInt()
                        val originalBytes = call.argument<Number>("originalBytes")?.toLong() ?: 0L
                        val mediaId = call.argument<Number>("mediaId")?.toLong() ?: 0L
                        if (uriString.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing media URI", null)
                            return@setMethodCallHandler
                        }
                        mediaExecutor.execute {
                            try {
                                val res = executeAdaptiveImageCompression(
                                    uriString = uriString,
                                    mediaId = mediaId,
                                    targetFormat = targetFormat,
                                    quality = quality,
                                    maxDimension = maxDimension,
                                    originalBytes = originalBytes
                                )
                                runOnUiThread { result.success(res) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("COMPRESSION_ERROR", e.message, null)
                                }
                            }
                        }
                    }
                    "compressCapturedFile" -> {
                        val filePath = call.argument<String>("filePath")
                        val quality = (call.argument<Number>("quality")?.toInt() ?: 88).coerceIn(1, 100)
                        val maxDimension = call.argument<Number>("maxDimension")?.toInt()
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing captured file path", null)
                            return@setMethodCallHandler
                        }
                        mediaExecutor.execute {
                            try {
                                val srcFile = File(filePath)
                                val res = executeAdaptiveImageCompression(
                                    uriString = Uri.fromFile(srcFile).toString(),
                                    mediaId = System.currentTimeMillis(),
                                    targetFormat = "jpeg",
                                    quality = quality,
                                    maxDimension = maxDimension,
                                    originalBytes = srcFile.length()
                                )
                                runOnUiThread { result.success(res) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("CAPTURE_COMPRESS_ERROR", e.message, null)
                                }
                            }
                        }
                    }
                    "enqueueBackgroundCompression" -> {
                        val jobId = call.argument<String>("jobId") ?: ""
                        val mediaId = call.argument<Number>("mediaId")?.toLong() ?: 0L
                        val uriString = call.argument<String>("uri") ?: ""
                        val title = call.argument<String>("title") ?: "Photo"
                        val quality = (call.argument<Number>("quality")?.toInt() ?: 88).coerceIn(60, 100)
                        val maxDimension = call.argument<Number>("maxDimension")?.toInt() ?: 0
                        val originalBytes = call.argument<Number>("originalBytes")?.toLong() ?: 0L
                        val requiresCharging = call.argument<Boolean>("requiresCharging") ?: false
                        val requiresWifi = call.argument<Boolean>("requiresWifi") ?: false

                        if (jobId.isBlank() || uriString.isBlank()) {
                            result.error("INVALID_ARGS", "Missing jobId or uri", null)
                            return@setMethodCallHandler
                        }

                        val constraints = Constraints.Builder()
                            .setRequiresBatteryNotLow(true)
                            .setRequiresStorageNotLow(true)
                            .setRequiresCharging(requiresCharging)
                            .setRequiredNetworkType(
                                if (requiresWifi) NetworkType.UNMETERED else NetworkType.NOT_REQUIRED
                            )
                            .build()

                        val input = Data.Builder()
                            .putString(CompressionWorker.KEY_JOB_ID, jobId)
                            .putLong(CompressionWorker.KEY_MEDIA_ID, mediaId)
                            .putString(CompressionWorker.KEY_MEDIA_URI, uriString)
                            .putString(CompressionWorker.KEY_TITLE, title)
                            .putInt(CompressionWorker.KEY_QUALITY, quality)
                            .putInt(CompressionWorker.KEY_MAX_DIMENSION, maxDimension)
                            .putLong(CompressionWorker.KEY_ORIGINAL_BYTES, originalBytes)
                            .build()

                        val workRequest = OneTimeWorkRequestBuilder<CompressionWorker>()
                            .setConstraints(constraints)
                            .setInputData(input)
                            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
                            .addTag("clutterx_compression")
                            .build()

                        WorkManager.getInstance(applicationContext).enqueueUniqueWork(
                            "clutterx_compress_$mediaId",
                            ExistingWorkPolicy.KEEP,
                            workRequest
                        )
                        result.success(true)
                    }
                    "cancelBackgroundCompression" -> {
                        val mediaId = call.argument<Number>("mediaId")?.toLong() ?: 0L
                        WorkManager.getInstance(applicationContext)
                            .cancelUniqueWork("clutterx_compress_$mediaId")
                        result.success(true)
                    }
                    "getBackgroundWorkStatus" -> {
                        mediaExecutor.execute {
                            val statuses = WorkManager.getInstance(applicationContext)
                                .getWorkInfosByTag("clutterx_compression")
                                .get()
                            var queued = 0
                            var running = 0
                            for (info in statuses) {
                                when (info.state) {
                                    WorkInfo.State.ENQUEUED, WorkInfo.State.BLOCKED -> queued++
                                    WorkInfo.State.RUNNING -> running++
                                    else -> {}
                                }
                            }
                            runOnUiThread {
                                result.success(mapOf("queued" to queued, "running" to running))
                            }
                        }
                    }
                    "requestAuthorizedOriginalDelete" -> {
                        val uris = call.argument<List<String>>("uris") ?: emptyList()
                        handleAuthorizedOriginalDelete(uris, result)
                    }
                    "checkFileReferenceExists" -> {
                        val target = call.argument<String>("target") ?: ""
                        if (target.isBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        mediaExecutor.execute {
                            val exists = checkTargetReadable(target)
                            runOnUiThread { result.success(exists) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_OBSERVER_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    unregisterMediaObserver()
                    if (events == null) return
                    val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
                        override fun onChange(selfChange: Boolean, uri: Uri?) {
                            super.onChange(selfChange, uri)
                            mediaExecutor.execute {
                                val latest = queryLatestImageItem()
                                if (latest != null) {
                                    runOnUiThread { events.success(latest) }
                                }
                            }
                        }
                    }
                    contentResolver.registerContentObserver(
                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                        true,
                        observer
                    )
                    mediaContentObserver = observer
                }

                override fun onCancel(arguments: Any?) {
                    unregisterMediaObserver()
                }
            })
    }

    private fun handleCameraRequest(result: MethodChannel.Result) {
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)) {
            result.success(buildPermissionsStatus())
            return
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(buildPermissionsStatus())
            return
        }
        if (pendingResult != null) {
            result.error("BUSY", "Another permission request is in progress.", null)
            return
        }
        pendingResult = result
        pendingAction = "camera"
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.CAMERA),
            REQ_CAMERA
        )
    }

    private fun handleMediaRequest(result: MethodChannel.Result) {
        val permissions = mediaPermissionsForApi()
        if (permissions.isEmpty()) {
            result.success(buildPermissionsStatus())
            return
        }
        if (pendingResult != null) {
            result.error("BUSY", "Another permission request is in progress.", null)
            return
        }
        pendingResult = result
        pendingAction = "media"
        ActivityCompat.requestPermissions(this, permissions, REQ_MEDIA)
    }

    private fun mediaPermissionsForApi(): Array<String> {
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE -> arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO,
                Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED
            )
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO
            )
            else -> arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_CAMERA || requestCode == REQ_MEDIA) {
            val result = pendingResult
            pendingResult = null
            pendingAction = null
            result?.success(buildPermissionsStatus())
        }
    }

    private fun handleAuthorizedOriginalDelete(
        uriStrings: List<String>,
        result: MethodChannel.Result
    ) {
        if (uriStrings.isEmpty()) {
            result.success(false)
            return
        }
        val uris = uriStrings.mapNotNull { runCatching { Uri.parse(it) }.getOrNull() }
        if (uris.isEmpty()) {
            result.success(false)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (pendingDeleteResult != null) {
                result.error("BUSY", "Another deletion request is active.", null)
                return
            }
            try {
                pendingDeleteResult = result
                val pendingIntent = MediaStore.createDeleteRequest(contentResolver, uris)
                startIntentSenderForResult(
                    pendingIntent.intentSender,
                    REQ_DELETE_MEDIA,
                    null,
                    0,
                    0,
                    0
                )
            } catch (e: Exception) {
                pendingDeleteResult = null
                result.error("DELETE_REQUEST_ERROR", e.message, null)
            }
        } else {
            mediaExecutor.execute {
                var deletedCount = 0
                for (uri in uris) {
                    runCatching {
                        deletedCount += contentResolver.delete(uri, null, null)
                    }
                }
                runOnUiThread { result.success(deletedCount > 0) }
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_DELETE_MEDIA) {
            val result = pendingDeleteResult
            pendingDeleteResult = null
            result?.success(resultCode == Activity.RESULT_OK)
        }
    }

    private fun buildPermissionsStatus(): Map<String, Any> {
        val hasCameraHardware =
            packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
        val cameraGranted = hasCameraHardware &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED
        val cameraRationale = hasCameraHardware &&
            ActivityCompat.shouldShowRequestPermissionRationale(
                this,
                Manifest.permission.CAMERA
            )

        val mediaStatus = resolveMediaStatus()

        return mapOf(
            "sdkInt" to Build.VERSION.SDK_INT,
            "hasCamera" to hasCameraHardware,
            "cameraStatus" to when {
                !hasCameraHardware -> "unavailable"
                cameraGranted -> "granted"
                cameraRationale -> "denied"
                else -> "notDeterminedOrPermanentlyDenied"
            },
            "cameraGranted" to cameraGranted,
            "mediaStatus" to mediaStatus.first,
            "mediaImagesGranted" to mediaStatus.second,
            "mediaVideoGranted" to mediaStatus.third,
            "mediaSelectedOnly" to (mediaStatus.first == "selectedOnly")
        )
    }

    private fun resolveMediaStatus(): Triple<String, Boolean, Boolean> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val imagesGranted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_MEDIA_IMAGES
            ) == PackageManager.PERMISSION_GRANTED
            val videoGranted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_MEDIA_VIDEO
            ) == PackageManager.PERMISSION_GRANTED

            if (imagesGranted || videoGranted) {
                return Triple("granted", imagesGranted, videoGranted)
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val selectedGranted = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED
                ) == PackageManager.PERMISSION_GRANTED
                if (selectedGranted) {
                    return Triple("selectedOnly", true, true)
                }
            }

            val rationale = ActivityCompat.shouldShowRequestPermissionRationale(
                this,
                Manifest.permission.READ_MEDIA_IMAGES
            ) || ActivityCompat.shouldShowRequestPermissionRationale(
                this,
                Manifest.permission.READ_MEDIA_VIDEO
            )
            return Triple(
                if (rationale) "denied" else "notDeterminedOrPermanentlyDenied",
                false,
                false
            )
        } else {
            val legacyGranted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
            val rationale = ActivityCompat.shouldShowRequestPermissionRationale(
                this,
                Manifest.permission.READ_EXTERNAL_STORAGE
            )
            return Triple(
                when {
                    legacyGranted -> "granted"
                    rationale -> "denied"
                    else -> "notDeterminedOrPermanentlyDenied"
                },
                legacyGranted,
                legacyGranted
            )
        }
    }

    private fun openAppSettingsScreen() {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", packageName, null)
        ).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }

    private fun buildDeviceConditions(): Map<String, Any> {
        val hasCamera = packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
        val hasFlash = packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_FLASH)

        val statFs = StatFs(filesDir.absolutePath)
        val availableStorageBytes = statFs.availableBytes
        val totalStorageBytes = statFs.totalBytes

        val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memoryInfo = ActivityManager.MemoryInfo()
        activityManager.getMemoryInfo(memoryInfo)

        val batteryIntent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = batteryIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = batteryIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val batteryPct = if (level >= 0 && scale > 0) ((level * 100) / scale) else -1
        val status = batteryIntent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL

        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val isPowerSaveMode = powerManager.isPowerSaveMode

        return mapOf(
            "sdkInt" to Build.VERSION.SDK_INT,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "hasCamera" to hasCamera,
            "hasFlash" to hasFlash,
            "availableStorageBytes" to availableStorageBytes,
            "totalStorageBytes" to totalStorageBytes,
            "availableMemoryBytes" to memoryInfo.availMem,
            "totalMemoryBytes" to memoryInfo.totalMem,
            "isLowMemory" to memoryInfo.lowMemory,
            "batteryLevel" to batteryPct,
            "isCharging" to isCharging,
            "isPowerSaveMode" to isPowerSaveMode
        )
    }

    private fun queryMediaStorePage(limit: Int, offset: Int): Map<String, Any> {
        val collectionUri = MediaStore.Files.getContentUri("external")
        val projectionList = mutableListOf(
            MediaStore.Files.FileColumns._ID,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.MEDIA_TYPE,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Files.FileColumns.WIDTH,
            MediaStore.Files.FileColumns.HEIGHT,
            MediaStore.Video.Media.DURATION,
            MediaStore.Files.FileColumns.DATE_MODIFIED,
            MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            projectionList.add(MediaStore.Files.FileColumns.RELATIVE_PATH)
        }
        val projection = projectionList.toTypedArray()

        val selection = "${MediaStore.Files.FileColumns.MEDIA_TYPE} = ? OR ${MediaStore.Files.FileColumns.MEDIA_TYPE} = ?"
        val selectionArgs = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(),
            MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString()
        )

        val items = mutableListOf<Map<String, Any?>>()
        var hasMore = false

        val cursor = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val queryArgs = Bundle().apply {
                putString(ContentResolver.QUERY_ARG_SQL_SELECTION, selection)
                putStringArray(ContentResolver.QUERY_ARG_SQL_SELECTION_ARGS, selectionArgs)
                putStringArray(
                    ContentResolver.QUERY_ARG_SORT_COLUMNS,
                    arrayOf(MediaStore.Files.FileColumns.DATE_MODIFIED)
                )
                putInt(
                    ContentResolver.QUERY_ARG_SORT_DIRECTION,
                    ContentResolver.QUERY_SORT_DIRECTION_DESCENDING
                )
                putInt(ContentResolver.QUERY_ARG_LIMIT, limit + 1)
                putInt(ContentResolver.QUERY_ARG_OFFSET, offset)
            }
            contentResolver.query(collectionUri, projection, queryArgs, null)
        } else {
            val sortOrder = "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC LIMIT ${limit + 1} OFFSET $offset"
            contentResolver.query(collectionUri, projection, selection, selectionArgs, sortOrder)
        }

        cursor?.use { c ->
            val idIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns._ID)
            val nameIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
            val typeIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)
            val mimeIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)
            val sizeIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
            val widthIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.WIDTH)
            val heightIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.HEIGHT)
            val durationIdx = c.getColumnIndexOrThrow(MediaStore.Video.Media.DURATION)
            val dateIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DATE_MODIFIED)
            val bucketIdx = c.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME)
            val relPathIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                c.getColumnIndex(MediaStore.Files.FileColumns.RELATIVE_PATH)
            } else {
                -1
            }

            while (c.moveToNext()) {
                if (items.size >= limit) {
                    hasMore = true
                    break
                }
                val mediaId = c.getLong(idIdx)
                val rawType = c.getInt(typeIdx)
                val isVideo = rawType == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
                val baseUri = if (isVideo) {
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                } else {
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                }
                val contentUri = ContentUris.withAppendedId(baseUri, mediaId).toString()
                val modifiedSeconds = c.getLong(dateIdx)
                val capturedAt = Instant.ofEpochSecond(modifiedSeconds).toString()

                items.add(
                    mapOf(
                        "mediaId" to mediaId,
                        "uri" to contentUri,
                        "displayName" to (c.getString(nameIdx) ?: "media_$mediaId"),
                        "mediaType" to if (isVideo) "video" else "image",
                        "mimeType" to c.getString(mimeIdx),
                        "sizeBytes" to c.getLong(sizeIdx),
                        "width" to if (c.isNull(widthIdx)) null else c.getInt(widthIdx),
                        "height" to if (c.isNull(heightIdx)) null else c.getInt(heightIdx),
                        "durationMs" to if (isVideo && !c.isNull(durationIdx)) c.getLong(durationIdx) else null,
                        "bucketName" to if (bucketIdx >= 0 && !c.isNull(bucketIdx)) c.getString(bucketIdx) else null,
                        "relativePath" to if (relPathIdx >= 0 && !c.isNull(relPathIdx)) c.getString(relPathIdx) else null,
                        "capturedAt" to capturedAt
                    )
                )
            }
        }

        return mapOf(
            "items" to items,
            "hasMore" to hasMore,
            "nextOffset" to (offset + items.size)
        )
    }

    @Suppress("DEPRECATION")
    private fun loadThumbnailBytes(
        uriString: String,
        mediaId: Long,
        mediaType: String,
        width: Int,
        height: Int
    ): ByteArray? {
        return try {
            val uri = Uri.parse(uriString)
            val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentResolver.loadThumbnail(uri, Size(width, height), null)
            } else if (mediaId >= 0L) {
                if (mediaType == "video") {
                    MediaStore.Video.Thumbnails.getThumbnail(
                        contentResolver,
                        mediaId,
                        MediaStore.Video.Thumbnails.MINI_KIND,
                        null
                    )
                } else {
                    MediaStore.Images.Thumbnails.getThumbnail(
                        contentResolver,
                        mediaId,
                        MediaStore.Images.Thumbnails.MINI_KIND,
                        null
                    )
                }
            } else {
                null
            }

            if (bitmap == null) return null
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.JPEG, 75, out)
            bitmap.recycle()
            out.toByteArray()
        } catch (_: Exception) {
            null
        }
    }

    private fun queryMediaStorageSummary(): Map<String, Any> {
        val collectionUri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE,
            MediaStore.Files.FileColumns.SIZE
        )
        val selection =
            "${MediaStore.Files.FileColumns.MEDIA_TYPE} = ? OR ${MediaStore.Files.FileColumns.MEDIA_TYPE} = ?"
        val selectionArgs = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(),
            MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString()
        )

        var photoCount = 0
        var photoBytes = 0L
        var videoCount = 0
        var videoBytes = 0L

        contentResolver.query(collectionUri, projection, selection, selectionArgs, null)?.use { c ->
            val typeIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)
            val sizeIdx = c.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
            while (c.moveToNext()) {
                val mediaType = c.getInt(typeIdx)
                val size = c.getLong(sizeIdx).coerceAtLeast(0L)
                if (mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO) {
                    videoCount++
                    videoBytes += size
                } else if (mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE) {
                    photoCount++
                    photoBytes += size
                }
            }
        }

        return mapOf(
            "photoCount" to photoCount,
            "photoBytes" to photoBytes,
            "videoCount" to videoCount,
            "videoBytes" to videoBytes,
            "totalAccessibleBytes" to (photoBytes + videoBytes)
        )
    }

    @Suppress("DEPRECATION")
    private fun executeAdaptiveImageCompression(
        uriString: String,
        mediaId: Long,
        targetFormat: String,
        quality: Int,
        maxDimension: Int?,
        originalBytes: Long
    ): Map<String, Any?> {
        val uri = Uri.parse(uriString)
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { input ->
            BitmapFactory.decodeStream(input, null, bounds)
        }

        val srcWidth = bounds.outWidth
        val srcHeight = bounds.outHeight
        if (srcWidth <= 0 || srcHeight <= 0) {
            return mapOf(
                "originalBytes" to originalBytes,
                "compressedBytes" to originalBytes,
                "outputFormat" to "original",
                "width" to 0,
                "height" to 0,
                "preservedResolution" to true,
                "preservedTransparency" to true,
                "orientationPreserved" to true,
                "appliedQuality" to quality,
                "verified" to false,
                "skipped" to true,
                "reason" to "Unable to decode image bounds."
            )
        }

        val srcOrientation: Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                contentResolver.openInputStream(uri)?.use { input ->
                    ExifInterface(input).getAttributeInt(
                        ExifInterface.TAG_ORIENTATION,
                        ExifInterface.ORIENTATION_NORMAL
                    )
                } ?: ExifInterface.ORIENTATION_NORMAL
            } catch (_: Exception) {
                ExifInterface.ORIENTATION_NORMAL
            }
        } else {
            ExifInterface.ORIENTATION_NORMAL
        }

        var sampleSize = 1
        if (maxDimension != null && maxDimension > 0) {
            val maxEdge = maxOf(srcWidth, srcHeight)
            while ((maxEdge / sampleSize) > maxDimension) {
                sampleSize *= 2
            }
        }

        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        val bitmap = contentResolver.openInputStream(uri)?.use { input ->
            BitmapFactory.decodeStream(input, null, decodeOpts)
        } ?: return mapOf(
            "originalBytes" to originalBytes,
            "compressedBytes" to originalBytes,
            "outputFormat" to "original",
            "width" to srcWidth,
            "height" to srcHeight,
            "preservedResolution" to true,
            "preservedTransparency" to true,
            "skipped" to true,
            "reason" to "Failed to decode bitmap."
        )

        val hasAlpha = bitmap.hasAlpha()
        val outWidth = bitmap.width
        val outHeight = bitmap.height
        val preservedResolution = (outWidth == srcWidth && outHeight == srcHeight)

        val (compressFormat, ext, actualQuality, formatName) = when {
            hasAlpha && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                Quad(Bitmap.CompressFormat.WEBP_LOSSLESS, "webp", 100, "webp_lossless")
            hasAlpha || targetFormat == "png" ->
                Quad(Bitmap.CompressFormat.PNG, "png", 100, "png")
            targetFormat == "webp_lossless" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                Quad(Bitmap.CompressFormat.WEBP_LOSSLESS, "webp", 100, "webp_lossless")
            targetFormat == "webp_lossy" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                Quad(Bitmap.CompressFormat.WEBP_LOSSY, "webp", quality, "webp_lossy")
            targetFormat == "webp_lossy" ->
                Quad(Bitmap.CompressFormat.WEBP, "webp", quality, "webp")
            else ->
                Quad(Bitmap.CompressFormat.JPEG, "jpg", quality, "jpeg")
        }

        val outDir = File(filesDir, "optimized").apply { mkdirs() }
        val outFile = File(outDir, "opt_${mediaId}_${System.currentTimeMillis()}.$ext")
        FileOutputStream(outFile).use { fos ->
            bitmap.compress(compressFormat, actualQuality, fos)
        }
        bitmap.recycle()

        val compressedBytes = outFile.length()
        if (!outFile.exists() || !outFile.canRead() || compressedBytes <= 0L) {
            outFile.delete()
            return mapOf(
                "originalBytes" to originalBytes,
                "compressedBytes" to originalBytes,
                "outputFormat" to "original",
                "width" to srcWidth,
                "height" to srcHeight,
                "preservedResolution" to true,
                "preservedTransparency" to true,
                "orientationPreserved" to true,
                "appliedQuality" to actualQuality,
                "verified" to false,
                "skipped" to true,
                "reason" to "Optimized file was unreadable or empty; original preserved."
            )
        }

        if (originalBytes > 0L && compressedBytes >= originalBytes) {
            outFile.delete()
            return mapOf(
                "originalBytes" to originalBytes,
                "compressedBytes" to originalBytes,
                "outputFormat" to "original",
                "width" to srcWidth,
                "height" to srcHeight,
                "preservedResolution" to true,
                "preservedTransparency" to true,
                "orientationPreserved" to true,
                "appliedQuality" to actualQuality,
                "verified" to false,
                "skipped" to true,
                "reason" to "Compressed output was not smaller than original."
            )
        }

        var orientationPreserved = true
        if (srcOrientation != ExifInterface.ORIENTATION_NORMAL && formatName == "jpeg") {
            try {
                val outExif = ExifInterface(outFile.absolutePath)
                outExif.setAttribute(ExifInterface.TAG_ORIENTATION, srcOrientation.toString())
                outExif.saveAttributes()
                val verifyOrientation = ExifInterface(outFile.absolutePath).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL
                )
                orientationPreserved = (verifyOrientation == srcOrientation)
            } catch (_: Exception) {
                orientationPreserved = false
            }
        }

        val verifyBitmap = try {
            BitmapFactory.decodeFile(outFile.absolutePath)
        } catch (_: Exception) {
            null
        }
        val decodeOk = verifyBitmap != null &&
            verifyBitmap.width == outWidth &&
            verifyBitmap.height == outHeight
        verifyBitmap?.recycle()

        if (!decodeOk || !orientationPreserved) {
            outFile.delete()
            return mapOf(
                "originalBytes" to originalBytes,
                "compressedBytes" to originalBytes,
                "outputFormat" to "original",
                "width" to srcWidth,
                "height" to srcHeight,
                "preservedResolution" to true,
                "preservedTransparency" to true,
                "orientationPreserved" to orientationPreserved,
                "appliedQuality" to actualQuality,
                "verified" to false,
                "skipped" to true,
                "reason" to if (!decodeOk) {
                    "Corrupted or dimension-mismatched output rejected; original preserved."
                } else {
                    "Orientation verification failed; original preserved."
                }
            )
        }

        return mapOf(
            "originalBytes" to originalBytes,
            "compressedBytes" to compressedBytes,
            "outputFormat" to formatName,
            "width" to outWidth,
            "height" to outHeight,
            "preservedResolution" to preservedResolution,
            "preservedTransparency" to true,
            "orientationPreserved" to orientationPreserved,
            "appliedQuality" to actualQuality,
            "verified" to true,
            "skipped" to false,
            "outputPath" to outFile.absolutePath,
            "reason" to "Verified $formatName (Q$actualQuality)."
        )
    }

    private data class Quad<A, B, C, D>(val first: A, val second: B, val third: C, val fourth: D)

    private fun checkTargetReadable(target: String): Boolean {
        return try {
            if (target.startsWith("content://")) {
                val uri = Uri.parse(target)
                contentResolver.openAssetFileDescriptor(uri, "r")?.use { true } ?: false
            } else {
                val file = File(target)
                file.exists() && file.canRead()
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun unregisterMediaObserver() {
        mediaContentObserver?.let {
            contentResolver.unregisterContentObserver(it)
            mediaContentObserver = null
        }
    }

    private fun queryLatestImageItem(): Map<String, Any?>? {
        val page = queryMediaStorePage(limit = 1, offset = 0)
        @Suppress("UNCHECKED_CAST")
        val items = page["items"] as? List<Map<String, Any?>> ?: return null
        val first = items.firstOrNull() ?: return null
        if (first["mediaType"] != "image") return null
        return first
    }

    override fun onDestroy() {
        unregisterMediaObserver()
        mediaExecutor.shutdown()
        super.onDestroy()
    }
}
