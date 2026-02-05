package com.ahmed.hisn

import android.app.ActivityManager
import android.content.Context
import android.util.Log
import androidx.work.Worker
import androidx.work.WorkerParameters

/**
 * Periodic worker to check if HesnMonitorService is running.
 * If the service is dead, sets a flag for MainActivity to restart it.
 * This provides resilience against Android killing the service due to battery optimization.
 */
class ServiceHealthWorker(context: Context, workerParams: WorkerParameters) : Worker(context, workerParams) {

    companion object {
        private const val TAG = "ServiceHealthWorker"
    }

    override fun doWork(): Result {
        Log.d(TAG, "Health check running...")
        
        try {
            val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            
            // Check if HesnMonitorService is running
            if (!isServiceRunning(HesnMonitorService::class.java)) {
                Log.w(TAG, "HesnMonitorService is not running - setting restart flag")
                
                // Set flag so MainActivity can restart when app comes to foreground
                prefs.edit().putBoolean("service_needs_restart", true).apply()
                
                // Check if notification is already showing
                val notificationAlreadyShowing = prefs.getBoolean("health_notification_showing", false)
                
                if (!notificationAlreadyShowing) {
                    // Send notification and mark as showing
                    sendServiceStoppedNotification()
                    prefs.edit().putBoolean("health_notification_showing", true).apply()
                    Log.d(TAG, "Sent health notification")
                } else {
                    Log.d(TAG, "Health notification already showing, skipping")
                }
            } else {
                Log.d(TAG, "HesnMonitorService is running normally")
            }
            
            return Result.success()
        } catch (e: Exception) {
            Log.e(TAG, "Error in health check", e)
            return Result.retry()
        }
    }
    
    @Suppress("DEPRECATION")
    private fun isServiceRunning(serviceClass: Class<*>): Boolean {
        val manager = applicationContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return try {
            manager.getRunningServices(Int.MAX_VALUE).any { 
                it.service.className == serviceClass.name 
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking service status", e)
            false
        }
    }
    
    private fun sendServiceStoppedNotification() {
        // Show overlay content in notification when service stops
        // This way users still see the content even if monitoring is paused
        try {
            val notificationManager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) 
                as android.app.NotificationManager
            
            // Create notification channel for health alerts
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                val channel = android.app.NotificationChannel(
                    "service_health",
                    "Service Health",
                    android.app.NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Content notifications when monitoring is paused"
                }
                notificationManager.createNotificationChannel(channel)
            }
            
            // Get the content that would have been shown in the overlay
            val content = getContentFromStorage()
            
            // Create intent to open app (and restart service)
            val openAppIntent = android.content.Intent(applicationContext, MainActivity::class.java).apply {
                flags = android.content.Intent.FLAG_ACTIVITY_NEW_TASK or android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "CLEAR_HEALTH_NOTIFICATION" // Custom action to clear notification flag
            }
            val pendingIntent = android.app.PendingIntent.getActivity(
                applicationContext,
                0,
                openAppIntent,
                android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
            )
            
            val notification = androidx.core.app.NotificationCompat.Builder(applicationContext, "service_health")
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle("حِصْن المُسلم") // Hisn ul-Muslim
                .setContentText(content.arabicText)
                .setStyle(androidx.core.app.NotificationCompat.BigTextStyle()
                    .bigText(content.arabicText)
                    .setSummaryText(content.reference))
                .setPriority(androidx.core.app.NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()
            
            notificationManager.notify(9999, notification)
        } catch (e: Exception) {
            Log.e(TAG, "Error sending notification", e)
        }
    }
    
    /**
     * Data class for content with basic metadata
     */
    private data class SimpleContent(
        val arabicText: String,
        val reference: String
    )
    
    /**
     * Get content from storage (simplified version of OverlayService logic)
     */
    private fun getContentFromStorage(): SimpleContent {
        return try {
            val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val random = java.util.Random()
            
            val useQuran = random.nextBoolean()
            
            if (useQuran) {
                getQuranContent(prefs)
            } else {
                getHisnContent(prefs)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error loading content", e)
            SimpleContent(
                arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
                reference = "In the name of Allah, the Most Gracious, the Most Merciful"
            )
        }
    }
    
    private fun getQuranContent(prefs: android.content.SharedPreferences): SimpleContent {
        val quranIndex = try {
            prefs.getLong("flutter.quran_content_index", 0L).toInt()
        } catch (e: ClassCastException) {
            prefs.getInt("flutter.quran_content_index", 0)
        }
        
        val quranDb = applicationContext.getDatabasePath("Quraan.sqlite")
        if (quranDb.exists()) {
            val db = android.database.sqlite.SQLiteDatabase.openDatabase(quranDb.path, null, android.database.sqlite.SQLiteDatabase.OPEN_READONLY)
            
            // Get total count for wrap-around
            val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
            var totalVerses = 0
            if (countCursor.moveToFirst()) {
                totalVerses = countCursor.getInt(0)
            }
            countCursor.close()
            
            val cursor = db.rawQuery("SELECT SURA_num, AYA_num, AYA FROM `ALL` LIMIT 1 OFFSET $quranIndex", null)
            
            if (cursor.moveToFirst()) {
                val surahNum = cursor.getInt(0)
                val ayahNum = cursor.getInt(1)
                val text = cursor.getString(2)
                cursor.close()
                db.close()
                
                // Increment index for next time (with wrap-around)
                val nextIndex = if (totalVerses > 0) (quranIndex + 1) % totalVerses else 0
                prefs.edit().putLong("flutter.quran_content_index", nextIndex.toLong()).apply()
                
                return SimpleContent(
                    arabicText = text,
                    reference = "سورة $surahNum : آية $ayahNum"
                )
            }
            cursor.close()
            db.close()
        }
        
        return SimpleContent(
            arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
            reference = "القرآن الكريم"
        )
    }
    
    private fun getHisnContent(prefs: android.content.SharedPreferences): SimpleContent {
        val hisnIndex = prefs.getLong("flutter.hisn_content_index", 0L).toInt()
        
        val hisnDb = applicationContext.getDatabasePath("hisnul_muslim.sqlite")
        if (hisnDb.exists()) {
            val db = android.database.sqlite.SQLiteDatabase.openDatabase(hisnDb.path, null, android.database.sqlite.SQLiteDatabase.OPEN_READONLY)
            
            // Get total count for wrap-around
            val countCursor = db.rawQuery("SELECT COUNT(*) FROM adhkar", null)
            var totalSupplications = 0
            if (countCursor.moveToFirst()) {
                totalSupplications = countCursor.getInt(0)
            }
            countCursor.close()
            
            val cursor = db.rawQuery("SELECT arabic_text FROM adhkar LIMIT 1 OFFSET $hisnIndex", null)
            
            if (cursor.moveToFirst()) {
                val text = cursor.getString(0)
                cursor.close()
                db.close()
                
                // Increment index for next time (with wrap-around)
                val nextIndex = if (totalSupplications > 0) (hisnIndex + 1) % totalSupplications else 0
                prefs.edit().putLong("flutter.hisn_content_index", nextIndex.toLong()).apply()
                
                return SimpleContent(
                    arabicText = text,
                    reference = "حصن المسلم"
                )
            }
            cursor.close()
            db.close()
        }
        
        return SimpleContent(
            arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
            reference = "حصن المسلم"
        )
    }
}
