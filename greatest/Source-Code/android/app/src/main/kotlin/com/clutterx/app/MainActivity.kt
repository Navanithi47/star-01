package com.clutterx.app

import android.Manifest
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.os.StatFs
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.clutterx.app/device_platform"
        private const val REQ_CAMERA = 1001
        private const val REQ_MEDIA = 1002
    }

    private var pendingResult: MethodChannel.Result? = null
    private var pendingAction: String? = null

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
}
