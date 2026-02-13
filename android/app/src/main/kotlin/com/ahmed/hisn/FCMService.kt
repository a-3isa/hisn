package com.ahmed.hisn

import android.content.Context
import android.os.Build
import android.os.PowerManager
import android.util.Log
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * Native Firebase Cloud Messaging Service to handle high-priority data messages.
 * This is the "Secret Weapon" against OEM battery killers.
 * 
 * When a data message with "type: health_check" arrives, Google Play Services
 * wakes up the app process even if it was force-stopped by battery optimization.
 * 
 * IMPORTANT: Messages must be sent as DATA-ONLY messages (not notification messages)
 * to ensure they are delivered even when the app is terminated.
 */
class FCMService : FirebaseMessagingService() {

    companion object {
        private const val TAG = "FCMService"
        private const val WAKE_LOCK_TIMEOUT_MS = 30_000L // 30 seconds
    }

    override fun onCreate() {
        super.onCreate()
        Log.e(TAG, "🚨🚨🚨 FCMService.onCreate() CALLED - Service is alive! 🚨🚨🚨")
    }

    override fun onNewToken(token: String) {
        Log.i(TAG, "🔄 New FCM Token received: $token")
        // In a real app, you would send this token to your server.
        // For this local-first app, we just log it for debugging/manual testing.
        // Token can be retrieved via: adb logcat | grep "FCM Token"
    }

    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        Log.e(TAG, "🚨🚨🚨 onMessageReceived() CALLED! 🚨🚨🚨")
        Log.i(TAG, "════════════════════════════════════════")
        Log.i(TAG, "📨 FCM MESSAGE RECEIVED!")
        Log.i(TAG, "   From: ${remoteMessage.from}")
        Log.i(TAG, "   MessageId: ${remoteMessage.messageId}")
        Log.i(TAG, "   Sent Time: ${remoteMessage.sentTime}")
        Log.i(TAG, "   Data keys: ${remoteMessage.data.keys.joinToString(", ")}")
        Log.i(TAG, "   Has notification: ${remoteMessage.notification != null}")
        Log.i(TAG, "   Priority: ${remoteMessage.priority}")
        Log.i(TAG, "════════════════════════════════════════")
        
        // Acquire wake lock to ensure processing completes even if device goes to sleep
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:FCMWakeLock"
        )
        
        try {
            wakeLock.acquire(WAKE_LOCK_TIMEOUT_MS)
            
            // Check if message contains a data payload
            // Note: Even if notification is present, we still process data payload for service revival
            if (remoteMessage.data.isNotEmpty()) {
                Log.d(TAG, "📦 Message data payload: ${remoteMessage.data}")
                
                // Log if notification is also present (for debugging)
                if (remoteMessage.notification != null) {
                    Log.d(TAG, "ℹ️ Message also contains notification (will be handled by system)")
                }

                val type = remoteMessage.data["type"]
                if (type == "health_check") {
                    Log.i(TAG, "⚠️ RECEIVED HEALTH CHECK PING! Waking up services...")
                    handleHealthCheck()
                } else {
                    // Helpful error message for common typos
                    val receivedKeys = remoteMessage.data.keys.joinToString(", ")
                    if (remoteMessage.data.containsKey("typr")) {
                        Log.e(TAG, "❌ TYPO DETECTED: Found 'typr' instead of 'type'. " +
                                "Please fix the data key in Firebase Console. Received keys: [$receivedKeys]")
                    } else {
                        Log.w(TAG, "Unknown message type: $type. Available keys: [$receivedKeys]")
                    }
                }
            } else if (remoteMessage.notification != null) {
                // Pure notification message (no data payload) - cannot trigger service revival
                Log.w(TAG, "⚠️ Received notification-only message. " +
                        "For service revival, include data payload with type='health_check'")
            } else {
                Log.w(TAG, "Message has no data payload and no notification")
            }
        } catch (e: Exception) {
            Log.e(TAG, "❌ Error processing FCM message", e)
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }

    /**
     * Handle health check ping: restart services and re-establish heartbeat alarms
     * 
     * This is the critical service revival mechanism triggered by FCM.
     * When a service is killed by battery optimization or OEM kill mechanisms,
     * FCM can wake the app process and this method restores the service.
     */
    private fun handleHealthCheck() {
        Log.i(TAG, "🔧 Starting service health check and revival process...")
        
        try {
            // 1. Re-establish the heartbeat alarm chain (belt-and-suspenders)
            // This ensures the service restart mechanism continues even if FCM was the trigger
            // CRITICAL: This must happen first so heartbeat continues even if service restart fails
            try {
                ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
                Log.i(TAG, "✅ Step 1/3: Heartbeat alarm re-scheduled (15min interval)")
            } catch (e: Exception) {
                Log.e(TAG, "❌ Step 1/3 FAILED: Could not schedule heartbeat alarm", e)
                // Continue anyway - service restart might still work
            }
            
            // 2. Check and restart the monitor service if it's dead
            // This is the core service revival logic
            var serviceWasRestarted = false
            try {
                val manager = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                @Suppress("DEPRECATION")
                val isCurrentlyRunning = manager.getRunningServices(Int.MAX_VALUE).any { 
                    it.service.className == HesnMonitorService::class.java.name 
                }
                
                if (isCurrentlyRunning) {
                    Log.i(TAG, "✅ Step 2/3: Service is already running - no restart needed")
                    // Clear any stale flags since service is healthy
                    val prefs = applicationContext.getSharedPreferences(
                        HesnMonitorService.SHARED_PREFS_NAME, 
                        Context.MODE_PRIVATE
                    )
                    prefs.edit()
                        .putBoolean("health_notification_showing", false)
                        .putBoolean("service_needs_restart", false)
                        .apply()
                } else {
                    Log.w(TAG, "⚠️ Step 2/3: Service is NOT running - attempting restart...")
                    val restarted = HesnMonitorService.checkAndRestartIfNeeded(applicationContext)
                    if (restarted) {
                        serviceWasRestarted = true
                        Log.i(TAG, "✅ Step 2/3: Service successfully restarted via FCM ping")
                        // Clear any stale health notification flag since service is back
                        val prefs = applicationContext.getSharedPreferences(
                            HesnMonitorService.SHARED_PREFS_NAME, 
                            Context.MODE_PRIVATE
                        )
                        prefs.edit()
                            .putBoolean("health_notification_showing", false)
                            .putBoolean("service_needs_restart", false)
                            .apply()
                    } else {
                        Log.e(TAG, "❌ Step 2/3: Service restart FAILED - sending notification")
                        // Set flag so MainActivity can restart when app comes to foreground
                        val prefs = applicationContext.getSharedPreferences(
                            HesnMonitorService.SHARED_PREFS_NAME, 
                            Context.MODE_PRIVATE
                        )
                        prefs.edit().putBoolean("service_needs_restart", true).apply()
                        // Send notification to alert user (same as ServiceRestartReceiver)
                        sendServiceDownNotification()
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "❌ Step 2/3 FAILED: Exception during service restart", e)
                // Don't throw - we've logged the error, continue to verification
            }
            
            // 3. Verify service is actually running (sanity check with retry)
            // Wait a moment for service to start if it was just restarted
            if (serviceWasRestarted) {
                try {
                    Thread.sleep(500) // Give service time to start
                } catch (e: InterruptedException) {
                    Thread.currentThread().interrupt()
                }
            }
            
            try {
                val manager = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                @Suppress("DEPRECATION")
                val isRunning = manager.getRunningServices(Int.MAX_VALUE).any { 
                    it.service.className == HesnMonitorService::class.java.name 
                }
                if (isRunning) {
                    Log.i(TAG, "✅ Step 3/3: Verification PASSED - Service is confirmed running")
                    Log.i(TAG, "🎉 FCM Health Check Complete: Service is alive and monitoring!")
                    // Clear notification flag as belt-and-suspenders (in case it was set earlier)
                    val prefs = applicationContext.getSharedPreferences(
                        HesnMonitorService.SHARED_PREFS_NAME, 
                        Context.MODE_PRIVATE
                    )
                    prefs.edit().putBoolean("health_notification_showing", false).apply()
                } else {
                    Log.w(TAG, "⚠️ Step 3/3: Verification FAILED - Service is NOT running")
                    Log.w(TAG, "   This may be due to:")
                    Log.w(TAG, "   - Background restrictions (Android 12+)")
                    Log.w(TAG, "   - Battery optimization killing the service")
                    Log.w(TAG, "   - Service needs app to be in foreground to start")
                    Log.w(TAG, "   → User may need to open the app to fully restore service")
                }
            } catch (e: Exception) {
                Log.e(TAG, "❌ Step 3/3 FAILED: Error verifying service status", e)
            }
            
        } catch (e: Exception) {
            Log.e(TAG, "❌ CRITICAL ERROR in handleHealthCheck", e)
            Log.e(TAG, "   Stack trace:", e)
        }
        
        Log.i(TAG, "════════════════════════════════════════")
    }
    
    /**
     * Send a content notification only when the service is dead and could not be restarted.
     * Matches the behavior of ServiceRestartReceiver for consistency.
     */
    private fun sendServiceDownNotification() {
        try {
            val prefs = applicationContext.getSharedPreferences(
                HesnMonitorService.SHARED_PREFS_NAME, 
                Context.MODE_PRIVATE
            )
            
            // Don't spam: check if a health notification is already showing
            val alreadyShowing = prefs.getBoolean("health_notification_showing", false)
            if (alreadyShowing) {
                Log.d(TAG, "Health notification already showing, skipping")
                return
            }
            
            val notificationManager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) 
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
            val openAppIntent = android.content.Intent(applicationContext, MainActivity::class.java).apply {
                flags = android.content.Intent.FLAG_ACTIVITY_NEW_TASK or android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "CLEAR_HEALTH_NOTIFICATION"
            }
            val pendingIntent = android.app.PendingIntent.getActivity(
                applicationContext,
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
            
            val notification = androidx.core.app.NotificationCompat.Builder(applicationContext, "service_health")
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

