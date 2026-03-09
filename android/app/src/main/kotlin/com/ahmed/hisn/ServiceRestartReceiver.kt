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
        private const val ACTION_HEARTBEAT_ALARM = "com.ahmed.hisn.ACTION_SERVICE_HEARTBEAT"
        private const val ACTION_IMMEDIATE_RESTART_ALARM = "com.ahmed.hisn.ACTION_SERVICE_IMMEDIATE_RESTART"
        private const val KEY_NEXT_HEARTBEAT_ALARM_AT = "service_health_next_heartbeat_alarm_at"
        private const val KEY_NEXT_IMMEDIATE_ALARM_AT = "service_health_next_immediate_alarm_at"
        private const val HEARTBEAT_DEDUPE_WINDOW_MS = 90_000L
        private const val IMMEDIATE_DEDUPE_WINDOW_MS = 4_000L
        private const val WAKE_LOCK_TIMEOUT_MS = 4_000L

        fun scheduleHeartbeatAlarm(context: Context, force: Boolean = false) {
            try {
                if (!HesnMonitorService.shouldKeepRunning(context)) {
                    cancelScheduledAlarms(context)
                    return
                }
                val now = System.currentTimeMillis()
                val triggerTime = now + HesnMonitorService.HEARTBEAT_INTERVAL_MS
                if (!force && isHeartbeatAlarmAlreadyScheduled(context, now, triggerTime)) {
                    return
                }
                val pendingIntent = buildReceiverPendingIntent(
                    context,
                    HEARTBEAT_REQUEST_CODE,
                    ACTION_HEARTBEAT_ALARM
                )
                scheduleAlarm(context, triggerTime, pendingIntent)
                persistScheduledAlarmAt(context, KEY_NEXT_HEARTBEAT_ALARM_AT, triggerTime)
                Log.d(TAG, "Scheduled heartbeat alarm for +${HesnMonitorService.HEARTBEAT_INTERVAL_MS / 60000} min")
            } catch (e: SecurityException) {
                Log.e(TAG, "Unable to schedule exact heartbeat alarm", e)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule heartbeat alarm", e)
            }
        }

        fun scheduleImmediateRestartAlarm(
            context: Context,
            delayMs: Long = DEFAULT_IMMEDIATE_RESTART_DELAY_MS,
            force: Boolean = false
        ) {
            try {
                if (!HesnMonitorService.shouldKeepRunning(context)) {
                    cancelScheduledAlarms(context)
                    return
                }
                val now = System.currentTimeMillis()
                val safeDelayMs = delayMs.coerceAtLeast(1_000L)
                val triggerTime = now + safeDelayMs
                if (!force && isImmediateRestartAlreadyScheduled(context, now, triggerTime)) {
                    return
                }
                val pendingIntent = buildReceiverPendingIntent(
                    context,
                    IMMEDIATE_RESTART_REQUEST_CODE,
                    ACTION_IMMEDIATE_RESTART_ALARM
                )
                scheduleAlarm(context, triggerTime, pendingIntent)
                persistScheduledAlarmAt(context, KEY_NEXT_IMMEDIATE_ALARM_AT, triggerTime)
                Log.d(TAG, "Scheduled immediate restart alarm in $safeDelayMs ms")
            } catch (e: SecurityException) {
                Log.e(TAG, "Unable to schedule immediate restart alarm", e)
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule immediate restart alarm", e)
            }
        }

        private fun buildReceiverPendingIntent(
            context: Context,
            requestCode: Int,
            action: String
        ): PendingIntent {
            val restartIntent = Intent(context, ServiceRestartReceiver::class.java).apply {
                this.action = action
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                restartIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun persistScheduledAlarmAt(context: Context, key: String, triggerTime: Long) {
            context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putLong(key, triggerTime)
                .apply()
        }

        fun clearScheduledAlarmAt(context: Context, key: String) {
            context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(key)
                .apply()
        }

        private fun isHeartbeatAlarmAlreadyScheduled(
            context: Context,
            now: Long,
            requestedTriggerTime: Long
        ): Boolean {
            val existing = context
                .getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                .getLong(KEY_NEXT_HEARTBEAT_ALARM_AT, 0L)
            return existing > now &&
                kotlin.math.abs(existing - requestedTriggerTime) <= HEARTBEAT_DEDUPE_WINDOW_MS
        }

        private fun isImmediateRestartAlreadyScheduled(
            context: Context,
            now: Long,
            requestedTriggerTime: Long
        ): Boolean {
            val existing = context
                .getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                .getLong(KEY_NEXT_IMMEDIATE_ALARM_AT, 0L)
            if (existing <= now) return false
            val existingRemaining = existing - now
            val requestedRemaining = requestedTriggerTime - now
            return existingRemaining <= requestedRemaining + IMMEDIATE_DEDUPE_WINDOW_MS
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

        fun cancelScheduledAlarms(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.cancel(
                buildReceiverPendingIntent(context, HEARTBEAT_REQUEST_CODE, ACTION_HEARTBEAT_ALARM)
            )
            alarmManager.cancel(
                buildReceiverPendingIntent(
                    context,
                    IMMEDIATE_RESTART_REQUEST_CODE,
                    ACTION_IMMEDIATE_RESTART_ALARM
                )
            )
            clearScheduledAlarmAt(context, KEY_NEXT_HEARTBEAT_ALARM_AT)
            clearScheduledAlarmAt(context, KEY_NEXT_IMMEDIATE_ALARM_AT)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_HEARTBEAT_ALARM -> clearScheduledAlarmAt(context, KEY_NEXT_HEARTBEAT_ALARM_AT)
            ACTION_IMMEDIATE_RESTART_ALARM -> clearScheduledAlarmAt(context, KEY_NEXT_IMMEDIATE_ALARM_AT)
            else -> {
                clearScheduledAlarmAt(context, KEY_NEXT_HEARTBEAT_ALARM_AT)
                clearScheduledAlarmAt(context, KEY_NEXT_IMMEDIATE_ALARM_AT)
            }
        }

        if (!HesnMonitorService.shouldKeepRunning(context)) {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean("service_needs_restart", false)
                .putBoolean("health_notification_showing", false)
                .apply()
            cancelScheduledAlarms(context)
            ServiceHealthWorker.cancelPeriodic(context)
            Log.d(TAG, "Heartbeat ignored because monitoring is not needed")
            return
        }

        Log.d(TAG, "Heartbeat received - checking service health")

        val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:HeartbeatWakeLock"
        )

        wakeLock.setReferenceCounted(false)
        wakeLock.acquire(WAKE_LOCK_TIMEOUT_MS)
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

            val title = ContentManager.getLocalizedContext(context)
                .getString(R.string.notification_restore_background_protection)
            val notification = NotificationCompat.Builder(context, "service_health")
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
            Log.e(TAG, "Failed to show service-down notification", e)
        }
    }
}

