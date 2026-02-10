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
            
            // Get content snapshot at current index
            val contentWithMeta = ContentManager.getContentSnapshotForNotification(applicationContext)
            val content = SimpleContent(contentWithMeta.arabicText, contentWithMeta.reference)
            // Advance index so overlay does not show the same content (Quran ayah or Hisn adhkar)
            when (contentWithMeta.contentType) {
                "quran" -> ContentManager.advanceQuranIndexAfterDisplay(applicationContext)
                "hisn" -> ContentManager.advanceHisnIndexAfterDisplay(applicationContext)
            }
            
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
    
    private data class SimpleContent(val arabicText: String, val reference: String)
}
