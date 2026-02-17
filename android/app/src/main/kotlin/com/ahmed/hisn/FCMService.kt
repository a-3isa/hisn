package com.ahmed.hisn

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * Handles high-priority FCM data messages used for service health revival.
 */
class FCMService : FirebaseMessagingService() {

    companion object {
        private const val TAG = "FCMService"
        private const val WAKE_LOCK_TIMEOUT_MS = 30_000L
        private const val TYPE_HEALTH_CHECK = "health_check"
        private const val HEALTH_NOTIFICATION_COOLDOWN_MS = 6 * 60 * 60 * 1000L
        private const val FCM_DIAGNOSTIC_CHANNEL_ID = "fcm_diagnostic"
        private const val FCM_DIAGNOSTIC_NOTIFICATION_ID = 9998
    }

    override fun onNewToken(token: String) {
        Log.i(TAG, "New FCM token received")
    }

    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:FCMWakeLock"
        )

        try {
            wakeLock.acquire(WAKE_LOCK_TIMEOUT_MS)

            val type = remoteMessage.data["type"]
            sendFcmReceivedNotification(type, remoteMessage.messageId)

            if (remoteMessage.data.isEmpty()) {
                Log.w(TAG, "FCM message has no data payload; skipping revive logic")
                return
            }

            if (type == TYPE_HEALTH_CHECK) {
                Log.i(TAG, "Received health_check ping via FCM")
                handleHealthCheck()
            } else {
                Log.w(TAG, "Ignoring unsupported message type: $type")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error processing FCM message", e)
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }

    private fun sendFcmReceivedNotification(type: String?, messageId: String?) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val permissionGranted = androidx.core.content.ContextCompat.checkSelfPermission(
                    applicationContext,
                    android.Manifest.permission.POST_NOTIFICATIONS
                ) == android.content.pm.PackageManager.PERMISSION_GRANTED
                if (!permissionGranted) {
                    Log.w(TAG, "POST_NOTIFICATIONS not granted; skipping FCM diagnostic notification")
                    return
                }
            }

            val notificationManager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    FCM_DIAGNOSTIC_CHANNEL_ID,
                    "FCM Diagnostics",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Shows every received FCM ping for health-check verification"
                }
                notificationManager.createNotificationChannel(channel)
            }

            val openAppIntent = Intent(applicationContext, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                applicationContext,
                FCM_DIAGNOSTIC_NOTIFICATION_ID,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val receivedAt = java.text.SimpleDateFormat(
                "HH:mm:ss",
                java.util.Locale.getDefault()
            ).format(java.util.Date())
            val resolvedType = if (type.isNullOrBlank()) "unknown" else type
            val idSuffix = if (messageId.isNullOrBlank()) "n/a" else messageId.take(8)
            val contentText = "type=$resolvedType, id=$idSuffix, at=$receivedAt"

            val notification = NotificationCompat.Builder(applicationContext, FCM_DIAGNOSTIC_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle("FCM ping received")
                .setContentText(contentText)
                .setStyle(NotificationCompat.BigTextStyle().bigText(contentText))
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            notificationManager.notify(FCM_DIAGNOSTIC_NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to show FCM diagnostic notification", e)
        }
    }

    private fun handleHealthCheck() {
        // Ensure alarm and periodic worker chain stay active.
        ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
        ServiceHealthWorker.schedulePeriodic(applicationContext)

        val restarted = HesnMonitorService.checkAndRestartIfNeeded(applicationContext)
        if (restarted) {
            clearRestartFlags()
            ServiceHealthAnalytics.record("fcm", applicationContext, success = true)
            Log.i(TAG, "HesnMonitorService is running after FCM health check")
            return
        }

        markRestartNeeded()
        ServiceHealthAnalytics.record("fcm", applicationContext, success = false)
        sendServiceDownNotification()
        Log.w(TAG, "HesnMonitorService restart deferred; user foreground launch required")
    }

    private fun clearRestartFlags() {
        val prefs = applicationContext.getSharedPreferences(
            HesnMonitorService.SHARED_PREFS_NAME,
            Context.MODE_PRIVATE
        )
        prefs.edit()
            .putBoolean("health_notification_showing", false)
            .putBoolean("service_needs_restart", false)
            .apply()
    }

    private fun markRestartNeeded() {
        val prefs = applicationContext.getSharedPreferences(
            HesnMonitorService.SHARED_PREFS_NAME,
            Context.MODE_PRIVATE
        )
        prefs.edit().putBoolean("service_needs_restart", true).apply()
    }

    private fun sendServiceDownNotification() {
        try {
            val prefs = applicationContext.getSharedPreferences(
                HesnMonitorService.SHARED_PREFS_NAME,
                Context.MODE_PRIVATE
            )
            if (prefs.getBoolean("health_notification_showing", false)) {
                return
            }
            if (!prefs.getBoolean("service_needs_restart", false)) {
                return
            }

            val now = System.currentTimeMillis()
            val lastSentAt = prefs.getLong("health_notification_last_sent_ms", 0L)
            if (lastSentAt > 0L && now - lastSentAt < HEALTH_NOTIFICATION_COOLDOWN_MS) {
                return
            }

            val notificationManager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    "service_health",
                    "Service Health",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Shown when monitoring service needs app foreground restart"
                }
                notificationManager.createNotificationChannel(channel)
            }

            val openAppIntent = Intent(applicationContext, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "CLEAR_HEALTH_NOTIFICATION"
            }
            val pendingIntent = PendingIntent.getActivity(
                applicationContext,
                0,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val notification = NotificationCompat.Builder(applicationContext, "service_health")
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle("Open Hisn to restore background protection")
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .build()

            notificationManager.notify(9999, notification)
            prefs.edit()
                .putBoolean("health_notification_showing", true)
                .putLong("health_notification_last_sent_ms", now)
                .apply()
        } catch (e: Exception) {
            Log.e(TAG, "Error sending service down notification", e)
        }
    }
}
