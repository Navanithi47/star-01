package com.clutterx.app

import android.Manifest
import android.app.ActivityManager
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.StatFs
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.time.Instant
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.clutterx.app/device_platform"
        private const val REQ_CAMERA = 1001
        private const val REQ_MEDIA = 1002
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingAction: String? = null
    private val mediaExecutor = Executors.newFixedThreadPool(2)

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
                    else -> result.notImplemented()
                }
            }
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
        val projection = arrayOf(
            MediaStore.Files.FileColumns._ID,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.MEDIA_TYPE,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Files.FileColumns.WIDTH,
            MediaStore.Files.FileColumns.HEIGHT,
            MediaStore.Video.Media.DURATION,
            MediaStore.Files.FileColumns.DATE_MODIFIED
        )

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

    override fun onDestroy() {
        mediaExecutor.shutdown()
        super.onDestroy()
    }
}
