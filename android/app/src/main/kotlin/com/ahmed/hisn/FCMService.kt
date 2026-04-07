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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Handles high-priority FCM data messages used for service health revival.
 */
class FCMService : FirebaseMessagingService() {

    companion object {
        private const val TAG = "FCMService"
        private const val WAKE_LOCK_TIMEOUT_MS = 8_000L
        private const val TYPE_HEALTH_CHECK = "health_check"
        private const val HEALTH_NOTIFICATION_COOLDOWN_MS = 6 * 60 * 60 * 1000L
        private const val FCM_DIAGNOSTIC_CHANNEL_ID = "fcm_diagnostic"
        private const val FCM_DIAGNOSTIC_NOTIFICATION_ID = 9998
        @Volatile private var diagnosticChannelReady = false

        private val diagnosticTimeFormatter = object : ThreadLocal<SimpleDateFormat>() {
            override fun initialValue(): SimpleDateFormat {
                return SimpleDateFormat("HH:mm:ss", Locale.getDefault())
            }
        }
    }

    override fun onNewToken(token: String) {
        Log.i(TAG, "New FCM token received")
    }

    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        val type = remoteMessage.data["type"]
        val route = remoteMessage.data["revive_route"] ?: "unknown"
        val source = remoteMessage.data["revive_source"] ?: "unknown"
        Log.i(
            TAG,
            "FCM payload diagnostics: type=$type route=$route source=$source messageId=${remoteMessage.messageId}"
        )

        if (remoteMessage.data.isEmpty()) {
            Log.w(TAG, "FCM message has no data payload; skipping revive logic")
            return
        }

        if (type != TYPE_HEALTH_CHECK) {
            Log.w(TAG, "Ignoring unsupported message type: $type")
            return
        }

        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:FCMWakeLock"
        )
        wakeLock.setReferenceCounted(false)

        try {
            wakeLock.acquire(WAKE_LOCK_TIMEOUT_MS)
            Log.i(TAG, "Received health_check ping via FCM")
            handleHealthCheck(type, route, source, remoteMessage.messageId)
        } catch (e: Exception) {
            Log.e(TAG, "Error processing FCM health_check", e)
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }

    private fun sendFcmReceivedNotification(
        type: String?,
        route: String?,
        source: String?,
        messageId: String?
    ) {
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
            ensureDiagnosticChannel(notificationManager)
            val openHomeIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = Intent.ACTION_MAIN
                addCategory(Intent.CATEGORY_LAUNCHER)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openHomePendingIntent = PendingIntent.getActivity(
                applicationContext,
                0,
                openHomeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val receivedAt = diagnosticTimeFormatter.get()?.format(Date()) ?: ""
            val resolvedType = if (type.isNullOrBlank()) "unknown" else type
            val idSuffix = if (messageId.isNullOrBlank()) "n/a" else messageId.take(8)
            val resolvedRoute = if (route.isNullOrBlank()) "unknown" else route
            val resolvedSource = if (source.isNullOrBlank()) "unknown" else source
            val contentText =
                "type=$resolvedType route=$resolvedRoute source=$resolvedSource id=$idSuffix at=$receivedAt"

            val notification = NotificationCompat.Builder(applicationContext, FCM_DIAGNOSTIC_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle("صلي على النبي")
                // .setContentText(contentText)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .setContentIntent(openHomePendingIntent)
                .build()

            notificationManager.notify(FCM_DIAGNOSTIC_NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to show FCM diagnostic notification", e)
        }
    }

    private fun ensureDiagnosticChannel(notificationManager: NotificationManager) {
        if (diagnosticChannelReady) return
        synchronized(FCMService::class.java) {
            if (diagnosticChannelReady) return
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
            diagnosticChannelReady = true
        }
    }

    private fun handleHealthCheck(
        type: String?,
        route: String?,
        source: String?,
        messageId: String?
    ) {
        if (!HesnMonitorService.shouldKeepRunning(applicationContext)) {
            clearRestartFlags()
            ServiceRestartReceiver.cancelScheduledAlarms(applicationContext)
            ServiceHealthWorker.cancelPeriodic(applicationContext)
            ServiceHealthAnalytics.record("fcm", applicationContext, success = true)
            Log.i(TAG, "FCM health check skipped because monitoring is disabled")
            return
        }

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

        // Service is down and could not be restarted from background — notify user to open the app.
        markRestartNeeded()
        ServiceHealthAnalytics.record("fcm", applicationContext, success = false)
        sendFcmReceivedNotification(type, route, source, messageId)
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

            val title = ContentManager.getLocalizedContext(applicationContext)
                .getString(R.string.notification_restore_background_protection)
            val notification = NotificationCompat.Builder(applicationContext, "service_health")
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle(title)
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
