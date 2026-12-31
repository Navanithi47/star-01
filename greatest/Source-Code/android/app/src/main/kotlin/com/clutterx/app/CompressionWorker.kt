package com.clutterx.app

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ExifInterface
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.io.File
import java.io.FileOutputStream
import java.time.Instant

/**
 * Persistent WorkManager worker for background image compression.
 * Respects battery saver, low-battery, and low-memory constraints, enforces
 * bounded retries, and updates SQLite processing_queue & processing_history.
 */
class CompressionWorker(
    appContext: Context,
    params: WorkerParameters
) : Worker(appContext, params) {

    companion object {
        const val KEY_JOB_ID = "jobId"
        const val KEY_MEDIA_ID = "mediaId"
        const val KEY_MEDIA_URI = "mediaUri"
        const val KEY_TITLE = "title"
        const val KEY_QUALITY = "quality"
        const val KEY_MAX_DIMENSION = "maxDimension"
        const val KEY_ORIGINAL_BYTES = "originalBytes"
        private const val MAX_RETRIES = 3
    }

    override fun doWork(): Result {
        val jobId = inputData.getString(KEY_JOB_ID) ?: return Result.failure()
        val mediaId = inputData.getLong(KEY_MEDIA_ID, 0L)
        val uriString = inputData.getString(KEY_MEDIA_URI) ?: return Result.failure()
        val title = inputData.getString(KEY_TITLE) ?: "Photo"
        val quality = inputData.getInt(KEY_QUALITY, 88).coerceIn(60, 100)
        val maxDimension = inputData.getInt(KEY_MAX_DIMENSION, 0)
        val originalBytes = inputData.getLong(KEY_ORIGINAL_BYTES, 0L)

        if (isResourceConstrained()) {
            return if (runAttemptCount < MAX_RETRIES) Result.retry() else Result.failure()
        }

        return try {
            val uri = Uri.parse(uriString)
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            applicationContext.contentResolver.openInputStream(uri)?.use { input ->
                BitmapFactory.decodeStream(input, null, bounds)
            }
            val srcWidth = bounds.outWidth
            val srcHeight = bounds.outHeight
            if (srcWidth <= 0 || srcHeight <= 0) {
                markJobFailed(jobId, "Unable to decode bounds")
                return Result.failure()
            }

            var sampleSize = 1
            if (maxDimension > 0) {
                val maxEdge = maxOf(srcWidth, srcHeight)
                while ((maxEdge / sampleSize) > maxDimension) {
                    sampleSize *= 2
                }
            }

            val bitmap = applicationContext.contentResolver.openInputStream(uri)?.use { input ->
                BitmapFactory.decodeStream(
                    input,
                    null,
                    BitmapFactory.Options().apply { inSampleSize = sampleSize }
                )
            }
            if (bitmap == null) {
                markJobFailed(jobId, "Failed to decode bitmap")
                return Result.failure()
            }

            val hasAlpha = bitmap.hasAlpha()
            val outWidth = bitmap.width
            val outHeight = bitmap.height
            val (format, ext, actualQuality, formatName) = when {
                hasAlpha && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                    Quad(Bitmap.CompressFormat.WEBP_LOSSLESS, "webp", 100, "webp_lossless")
                hasAlpha ->
                    Quad(Bitmap.CompressFormat.PNG, "png", 100, "png")
                else ->
                    Quad(Bitmap.CompressFormat.JPEG, "jpg", quality, "jpeg")
            }

            val outDir = File(applicationContext.filesDir, "optimized").apply { mkdirs() }
            val outFile = File(outDir, "opt_${mediaId}_${System.currentTimeMillis()}.$ext")
            FileOutputStream(outFile).use { fos ->
                bitmap.compress(format, actualQuality, fos)
            }
            bitmap.recycle()

            val compressedBytes = outFile.length()
            if (!outFile.exists() || compressedBytes <= 0L ||
                (originalBytes > 0L && compressedBytes >= originalBytes)
            ) {
                outFile.delete()
                markJobCompleted(
                    jobId = jobId,
                    mediaKey = "media_$mediaId",
                    title = title,
                    formatName = "original",
                    originalBytes = originalBytes,
                    processedBytes = originalBytes,
                    outPath = null
                )
                return Result.success()
            }

            val verifyBitmap = BitmapFactory.decodeFile(outFile.absolutePath)
            val decodeOk = verifyBitmap != null &&
                verifyBitmap.width == outWidth &&
                verifyBitmap.height == outHeight
            verifyBitmap?.recycle()

            if (!decodeOk) {
                outFile.delete()
                markJobFailed(jobId, "Verification decode failed")
                return if (runAttemptCount < MAX_RETRIES) Result.retry() else Result.failure()
            }

            markJobCompleted(
                jobId = jobId,
                mediaKey = "media_$mediaId",
                title = title,
                formatName = formatName,
                originalBytes = originalBytes,
                processedBytes = compressedBytes,
                outPath = outFile.absolutePath
            )
            Result.success()
        } catch (e: Exception) {
            if (runAttemptCount < MAX_RETRIES) {
                Result.retry()
            } else {
                markJobFailed(jobId, e.message ?: "Worker failed")
                Result.failure()
            }
        }
    }

    private fun isResourceConstrained(): Boolean {
        val powerManager =
            applicationContext.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (powerManager.isPowerSaveMode) return true

        val activityManager =
            applicationContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memoryInfo = ActivityManager.MemoryInfo()
        activityManager.getMemoryInfo(memoryInfo)
        if (memoryInfo.lowMemory) return true

        val batteryIntent = applicationContext.registerReceiver(
            null,
            IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        )
        val level = batteryIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = batteryIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val pct = if (level >= 0 && scale > 0) (level * 100) / scale else 100
        val status = batteryIntent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
        return pct <= 15 && !isCharging
    }

    private fun markJobCompleted(
        jobId: String,
        mediaKey: String,
        title: String,
        formatName: String,
        originalBytes: Long,
        processedBytes: Long,
        outPath: String?
    ) {
        val dbFile = applicationContext.getDatabasePath("clutterx.db")
        if (!dbFile.exists()) return
        val now = Instant.now().toString()
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.beginTransaction()
            try {
                db.execSQL(
                    "UPDATE processing_queue SET status = 'completed', updated_at = ? WHERE id = ?",
                    arrayOf<Any>(now, jobId)
                )
                if (outPath != null) {
                    db.execSQL(
                        "INSERT OR REPLACE INTO file_references (id, media_id, role, file_path, file_size_bytes, is_active, created_at) VALUES (?, ?, 'optimized', ?, ?, 1, ?)",
                        arrayOf<Any>("opt_$jobId", mediaKey, outPath, processedBytes, now)
                    )
                    db.execSQL(
                        "INSERT OR REPLACE INTO processing_history (id, media_id, title, operation_type, original_bytes, processed_bytes, is_recoverable, is_recovered, created_at, updated_at, sync_state) VALUES (?, ?, ?, ?, ?, ?, 1, 0, ?, ?, 'pending')",
                        arrayOf<Any>(
                            "hist_$jobId",
                            mediaKey,
                            title,
                            "Background ($formatName)",
                            originalBytes,
                            processedBytes,
                            now,
                            now
                        )
                    )
                }
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        }
    }

    private fun markJobFailed(jobId: String, error: String) {
        val dbFile = applicationContext.getDatabasePath("clutterx.db")
        if (!dbFile.exists()) return
        val now = Instant.now().toString()
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.execSQL(
                "UPDATE processing_queue SET status = 'failed', error_message = ?, attempts = attempts + 1, updated_at = ? WHERE id = ?",
                arrayOf<Any>(error, now, jobId)
            )
        }
    }

    private data class Quad<A, B, C, D>(val first: A, val second: B, val third: C, val fourth: D)
}
