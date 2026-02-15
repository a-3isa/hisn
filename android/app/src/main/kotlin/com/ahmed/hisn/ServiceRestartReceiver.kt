package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * BroadcastReceiver responsible for "resurrecting" the HesnMonitorService
 * when triggered by the AlarmManager heartbeat. (T044)
 *
 * Handles service-restart events: heartbeat alarm fires → check if service running →
 * restart via HesnMonitorService.checkAndRestartIfNeeded if not.
 *
 * Strategy: Restart first, notify only on failure.
 * Also re-schedules the next heartbeat alarm so the chain never breaks,
 * even if the service itself stays dead.
 */
class ServiceRestartReceiver : BroadcastReceiver() {
    
    companion object {
        private const val TAG = "HesnRestartReceiver"
        
        /**
         * Centralized method to schedule the heartbeat alarm.
         * This is the single source of truth for heartbeat scheduling.
         * 
         * Called by:
         * - ServiceRestartReceiver.onReceive() (re-scheduling chain)
         * - HesnMonitorService.onStartCommand() (when service starts)
         * - BootWorker.doWork() (after device reboot)
         * - FCMService (when FCM health check is received)
         */
        fun scheduleHeartbeatAlarm(context: Context) {
            try {
                val restartIntent = Intent(context, ServiceRestartReceiver::class.java)
                val pendingIntent = android.app.PendingIntent.getBroadcast(
                    context,
                    999, // Same request code as HesnMonitorService uses
                    restartIntent,
                    android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
                )
                
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
                val triggerTime = System.currentTimeMillis() + HesnMonitorService.HEARTBEAT_INTERVAL_MS
                
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        android.app.AlarmManager.RTC_WAKEUP,
                        triggerTime,
                        pendingIntent
                    )
                } else {
                    alarmManager.setExact(
                        android.app.AlarmManager.RTC_WAKEUP,
                        triggerTime,
                        pendingIntent
                    )
                }
                Log.d(TAG, "Re-scheduled heartbeat alarm for +${HesnMonitorService.HEARTBEAT_INTERVAL_MS / 60000}min")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to re-schedule heartbeat alarm", e)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "Heartbeat alarm received - checking service health")
        
        // Acquire a WakeLock to ensure we can finish processing before CPU sleeps
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        val wakeLock = powerManager.newWakeLock(
            android.os.PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:HeartbeatWakeLock"
        )
        wakeLock.acquire(10 * 1000L) // 10 seconds max
        
        try {
            // ALWAYS re-schedule the next heartbeat first, so the chain never breaks
            scheduleHeartbeatAlarm(context)
            
            // Check if service is actually running
            val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
            @Suppress("DEPRECATION")
            val isRunning = manager.getRunningServices(Int.MAX_VALUE).any { 
                it.service.className == HesnMonitorService::class.java.name 
            }
            
            if (!isRunning) {
                Log.w(TAG, "Service not running - attempting restart from heartbeat")
                
                // Attempt restart FIRST
                val restarted = HesnMonitorService.checkAndRestartIfNeeded(context)
                
                if (!restarted) {
                    Log.e(TAG, "Service restart FAILED - sending content notification as fallback")
                    // Only send notification if restart failed
                    sendServiceDownNotification(context)
                } else {
                    Log.d(TAG, "Service successfully restarted from heartbeat - no notification needed")
                    // Clear any stale flags since service is back
                    val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("health_notification_showing", false)
                        .putBoolean("service_needs_restart", false)
                        .apply()
                }
            } else {
                Log.d(TAG, "Service is running - heartbeat OK")
                // Clear any stale flags since service is healthy
                val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("health_notification_showing", false)
                    .putBoolean("service_needs_restart", false)
                    .apply()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in heartbeat receiver", e)
            // Fallback: check if service is actually dead before attempting restart
            try {
                val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                @Suppress("DEPRECATION")
                val isRunning = manager.getRunningServices(Int.MAX_VALUE).any { 
                    it.service.className == HesnMonitorService::class.java.name 
                }
                
                if (!isRunning) {
                    // Service is actually dead, attempt restart
                    val restarted = HesnMonitorService.checkAndRestartIfNeeded(context)
                    if (!restarted) {
                        Log.e(TAG, "Service restart FAILED in exception handler")
                        sendServiceDownNotification(context)
                    }
                } else {
                    Log.d(TAG, "Service is running (exception was in check logic, not service state)")
                    // Clear flags since service is actually running
                    val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("health_notification_showing", false)
                        .putBoolean("service_needs_restart", false)
                        .apply()
                }
            } catch (e2: Exception) {
                Log.e(TAG, "Failed to check/restart service in exception handler", e2)
                // Don't send notification here - we don't know if service is actually dead
            }
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }
    
    /**
     * Send a content notification only when the service is dead and could not be restarted.
     */
    private fun sendServiceDownNotification(context: Context) {
        try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            
            // Don't spam: check if a health notification is already showing
            val alreadyShowing = prefs.getBoolean("health_notification_showing", false)
            if (alreadyShowing) {
                Log.d(TAG, "Health notification already showing, skipping")
                return
            }
            
            val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) 
                as android.app.NotificationManager
            
            // Create notification channel
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = android.app.NotificationChannel(
                    "service_health",
                    "Service Health",
                    android.app.NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Content notifications when monitoring is paused"
                }
                notificationManager.createNotificationChannel(channel)
            }
            
            // Create intent to open app (and restart service)
            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "CLEAR_HEALTH_NOTIFICATION"
            }
            val pendingIntent = android.app.PendingIntent.getActivity(
                context,
                0,
                openAppIntent,
                android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
            )
            
            // Random adhkar title, no body text
            val adhkar = listOf(
                "لا إله إلا الله",
                "الله أكبر",
                "سبحان الله",
                "الحمد لله",
                "لا حول ولا قوة إلا بالله",
                "أستغفر الله",
                "صلى على رسول الله"
            )
            
            val notification = androidx.core.app.NotificationCompat.Builder(context, "service_health")
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle(adhkar.random())
                .setPriority(androidx.core.app.NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()
            
            notificationManager.notify(9999, notification)
            prefs.edit().putBoolean("health_notification_showing", true).apply()
            Log.d(TAG, "Sent health content notification (service down and could not restart)")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending notification", e)
        }
    }
}
