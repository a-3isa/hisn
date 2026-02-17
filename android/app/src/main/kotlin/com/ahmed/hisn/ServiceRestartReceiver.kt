package com.ahmed.hisn

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Heartbeat receiver that keeps the monitor service alive.
 */
class ServiceRestartReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "HesnRestartReceiver"
        private const val HEALTH_NOTIFICATION_COOLDOWN_MS = 6 * 60 * 60 * 1000L
        private const val HEARTBEAT_REQUEST_CODE = 999
        private const val IMMEDIATE_RESTART_REQUEST_CODE = 12345
        private const val DEFAULT_IMMEDIATE_RESTART_DELAY_MS = 5_000L

        fun scheduleHeartbeatAlarm(context: Context) {
            try {
                val triggerTime = System.currentTimeMillis() + HesnMonitorService.HEARTBEAT_INTERVAL_MS
                val pendingIntent = buildReceiverPendingIntent(context, HEARTBEAT_REQUEST_CODE)
                scheduleAlarm(context, triggerTime, pendingIntent)
                Log.d(TAG, "Scheduled heartbeat alarm for +${HesnMonitorService.HEARTBEAT_INTERVAL_MS / 60000} min")
            } catch (e: SecurityException) {
                Log.e(TAG, "Unable to schedule exact heartbeat alarm", e)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule heartbeat alarm", e)
            }
        }

        fun scheduleImmediateRestartAlarm(context: Context, delayMs: Long = DEFAULT_IMMEDIATE_RESTART_DELAY_MS) {
            try {
                val triggerTime = System.currentTimeMillis() + delayMs.coerceAtLeast(1_000L)
                val pendingIntent = buildReceiverPendingIntent(context, IMMEDIATE_RESTART_REQUEST_CODE)
                scheduleAlarm(context, triggerTime, pendingIntent)
                Log.d(TAG, "Scheduled immediate restart alarm in ${delayMs.coerceAtLeast(1_000L)} ms")
            } catch (e: SecurityException) {
                Log.e(TAG, "Unable to schedule immediate restart alarm", e)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule immediate restart alarm", e)
            }
        }

        private fun buildReceiverPendingIntent(context: Context, requestCode: Int): PendingIntent {
            val restartIntent = Intent(context, ServiceRestartReceiver::class.java)
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                restartIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun scheduleAlarm(context: Context, triggerTime: Long, pendingIntent: PendingIntent) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerTime,
                    pendingIntent
                )
                Log.w(TAG, "Exact alarm permission unavailable, scheduled inexact fallback")
                return
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerTime,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerTime,
                    pendingIntent
                )
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "Heartbeat received - checking service health")

        val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:HeartbeatWakeLock"
        )

        wakeLock.acquire(10_000L)
        try {
            scheduleHeartbeatAlarm(context)
            ServiceHealthWorker.schedulePeriodic(context)

            val restarted = HesnMonitorService.checkAndRestartIfNeeded(context)
            if (restarted) {
                clearRestartFlags(context)
                ServiceHealthAnalytics.record("heartbeat", context, success = true)
                Log.d(TAG, "Service healthy or restarted from heartbeat")
            } else {
                markRestartNeeded(context)
                ServiceHealthAnalytics.record("heartbeat", context, success = false)
                sendServiceDownNotification(context)
                Log.w(TAG, "Heartbeat could not restart service in background")
            }
        } catch (e: Exception) {
            ServiceHealthAnalytics.record("heartbeat", context, success = false)
            Log.e(TAG, "Heartbeat processing failed", e)
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }

    private fun clearRestartFlags(context: Context) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean("service_needs_restart", false)
            .putBoolean("health_notification_showing", false)
            .apply()
    }

    private fun markRestartNeeded(context: Context) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("service_needs_restart", true).apply()
    }

    private fun sendServiceDownNotification(context: Context) {
        try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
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

            val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE)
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

            val openAppIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "CLEAR_HEALTH_NOTIFICATION"
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                openAppIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val notification = NotificationCompat.Builder(context, "service_health")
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
            Log.e(TAG, "Failed to show service-down notification", e)
        }
    }
}

