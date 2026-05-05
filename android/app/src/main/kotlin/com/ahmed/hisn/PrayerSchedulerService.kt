package com.ahmed.hisn

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import java.util.Calendar

class PrayerSchedulerService : Service() {

    companion object {
        private const val TAG = "PrayerSchedulerService"
        private const val ACTION_PRAYER_TIME = "com.ahmed.hisn.ACTION_PRAYER_TIME"
        private const val EXTRA_PRAYER_NAME = "prayer_name"
        private const val EXTRA_PRAYER_TIME = "prayer_time"

        fun start(context: Context) {
            Log.d(TAG, "start() invoked - scheduling prayer alarms directly")
            scheduleAlarms(context.applicationContext)
        }

        fun stop(context: Context) {
            Log.d(TAG, "stop() invoked - cancelling prayer alarms directly")
            cancelAlarms(context.applicationContext)
        }

        fun scheduleAlarms(context: Context) {
            Log.d(TAG, "Scheduling prayer alarms...")
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            try {
                cancelAlarms(context)
                val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                val prayerTimes = mapOf(
                    "Fajr" to prefs.getLong(Constants.PrayerKeys.FAJR, 0L),
                    "Dhuhr" to prefs.getLong(Constants.PrayerKeys.DHUHR, 0L),
                    "Asr" to prefs.getLong(Constants.PrayerKeys.ASR, 0L),
                    "Maghrib" to prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L),
                    "Isha" to prefs.getLong(Constants.PrayerKeys.ISHA, 0L)
                )

                val now = System.currentTimeMillis()
                var scheduledCount = 0

                for ((name, time) in prayerTimes) {
                    if (time > now) {
                        scheduleAlarm(context, alarmManager, name, time)
                        scheduledCount++
                    } else if (time > 0) {
                         Log.d(TAG, "Skipping past prayer: $name (Time: $time vs Now: $now)")
                    }
                }
                Log.d(TAG, "Scheduled $scheduledCount alarms.")

            } catch (e: Exception) {
                Log.e(TAG, "Error scheduling alarms", e)
            }
        }

        fun cancelAlarms(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            for (prayerName in listOf("fajr", "dhuhr", "asr", "maghrib", "isha")) {
                try {
                    val requestCode = requestCodeForPrayerName(prayerName)
                    val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                        action = ACTION_PRAYER_TIME
                    }
                    val pendingIntent = PendingIntent.getBroadcast(
                        context,
                        requestCode,
                        intent,
                        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                    )
                    if (pendingIntent != null) {
                        alarmManager.cancel(pendingIntent)
                        pendingIntent.cancel()
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to cancel alarm for $prayerName", e)
                }
            }
        }

        private fun scheduleAlarm(context: Context, alarmManager: AlarmManager, prayerName: String, time: Long) {
            try {
                val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                    action = ACTION_PRAYER_TIME
                    putExtra(EXTRA_PRAYER_NAME, prayerName)
                    putExtra(EXTRA_PRAYER_TIME, time)
                }

                val requestCode = requestCodeForPrayerName(prayerName)

                val pendingIntent = PendingIntent.getBroadcast(
                    context,
                    requestCode,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    if (!alarmManager.canScheduleExactAlarms()) {
                       Log.w(TAG, "Exact alarms permission missing. Using setAndAllowWhileIdle (inexact) as fallback.")
                       alarmManager.setAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            time,
                            pendingIntent
                       )
                       return
                    }
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        time,
                        pendingIntent
                    )
                } else {
                    alarmManager.setExact(
                        AlarmManager.RTC_WAKEUP,
                        time,
                        pendingIntent
                    )
                }
                Log.d(TAG, "Scheduled alarm for $prayerName at $time")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule alarm for $prayerName", e)
            }
        }

        private fun requestCodeForPrayerName(prayerName: String): Int {
            return when (prayerName.lowercase()) {
                "fajr" -> 1001
                "dhuhr" -> 1002
                "asr" -> 1003
                "maghrib" -> 1004
                "isha" -> 1005
                else -> 1000
            }
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.w(TAG, "PrayerSchedulerService started unexpectedly; scheduling alarms without foreground promotion")
        scheduleAlarms(applicationContext)
        stopSelf()
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? {
        return null
    }
}

/**
 * BroadcastReceiver that triggers when prayer time alarm fires
 */
class PrayerAlarmReceiver : BroadcastReceiver() {
    companion object {
        private const val TAG = "PrayerAlarmReceiver"
        private const val EARLY_TRIGGER_GUARD_MS = 30_000L
        private const val WAKE_LOCK_TIMEOUT_MS = 6_000L
    }

    override fun onReceive(context: Context, intent: Intent) {
        val prayerName = intent.getStringExtra("prayer_name") ?: return
        val prayerTime = intent.getLongExtra("prayer_time", 0)
        val now = System.currentTimeMillis()
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)

        Log.d(TAG, "Prayer alarm received: $prayerName, scheduledAt=$prayerTime, now=$now")

        // Guard against stale alarms that fire earlier than the latest synced prayer time.
        // This happens when an old pending alarm survives while Flutter has already synced
        // newer prayer times to SharedPreferences.
        val syncedPrayerTime = getSyncedPrayerTime(prefs, prayerName)
        val isStaleEarlyAlarm =
            prayerTime > 0 &&
            syncedPrayerTime > 0 &&
            prayerTime + EARLY_TRIGGER_GUARD_MS < syncedPrayerTime &&
            now + EARLY_TRIGGER_GUARD_MS < syncedPrayerTime

        if (isStaleEarlyAlarm) {
            Log.w(
                TAG,
                "Ignoring stale early alarm for $prayerName. " +
                    "scheduledAt=$prayerTime, syncedNext=$syncedPrayerTime, now=$now"
            )
            PrayerSchedulerService.scheduleAlarms(context)
            return
        }

        // 1. Reschedule for tomorrow (Fallback safety)
        // This ensures the chain continues even if app isn't opened.
        if (prayerTime > 0) {
            scheduleNextDayAlarm(context, prayerName, prayerTime)
        }

        // Acquire a WakeLock to ensure we can start the service before CPU sleeps
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        val wakeLock = powerManager.newWakeLock(
            android.os.PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:PrayerAlarmWakeLock"
        )
        wakeLock.setReferenceCounted(false)
        wakeLock.acquire(WAKE_LOCK_TIMEOUT_MS)

        try {
            // Check if prayer already completed ...
            // (Existing logic) ...
            val today = java.time.LocalDate.now().toString()
            val completionKey = Constants.PrayerKeys.getCompletedKey(today, prayerName)
            val isCompleted = prefs.getBoolean(completionKey, false)
            
            if (!isCompleted) {
                // Health check: Ensure HesnMonitorService is running (critical for overlay)
                HesnMonitorService.checkAndRestartIfNeeded(context)
                
                // Start Adhan Service
                Log.d(TAG, "Prayer time reached ($prayerName), starting Adhan.")
                try {
                    AdhanService.start(context, prayerName)
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to start AdhanService", e)
                    // Fallback: Post a high-priority notification if Service start fails
                    showFallbackNotification(context, prayerName)
                }
            } else {
                Log.d(TAG, "$prayerName already completed, skipping overlay")
            }
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }

    private fun scheduleNextDayAlarm(context: Context, prayerName: String, lastTime: Long) {
        try {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            // Add one calendar day in local timezone (safer than fixed +24h across DST).
            val nextTime = Calendar.getInstance().apply {
                timeInMillis = lastTime
                add(Calendar.DAY_OF_YEAR, 1)
            }.timeInMillis

            val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                action = "com.ahmed.hisn.ACTION_PRAYER_TIME"
                putExtra("prayer_name", prayerName)
                putExtra("prayer_time", nextTime)
            }
            
            val requestCode = when (prayerName.lowercase()) {
                "fajr" -> 1001
                "dhuhr" -> 1002
                "asr" -> 1003
                "maghrib" -> 1004
                "isha" -> 1005
                else -> 1000
            }

            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            // Use setExactAndAllowWhileIdle for reliability
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    nextTime,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    nextTime,
                    pendingIntent
                )
            }
            // Keep native prayer key aligned with fallback chain in case app is not opened.
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            getPrayerTimePrefKey(prayerName)?.let { key ->
                prefs.edit().putLong(key, nextTime).apply()
            }

            Log.d(TAG, "Rescheduled $prayerName backup alarm for next local day: $nextTime")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to reschedule backup alarm", e)
        }
    }

    private fun getSyncedPrayerTime(prefs: android.content.SharedPreferences, prayerName: String): Long {
        return when (prayerName.lowercase()) {
            "fajr" -> prefs.getLong(Constants.PrayerKeys.FAJR, 0L)
            "dhuhr" -> prefs.getLong(Constants.PrayerKeys.DHUHR, 0L)
            "asr" -> prefs.getLong(Constants.PrayerKeys.ASR, 0L)
            "maghrib" -> prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L)
            "isha" -> prefs.getLong(Constants.PrayerKeys.ISHA, 0L)
            else -> 0L
        }
    }

    private fun getPrayerTimePrefKey(prayerName: String): String? {
        return when (prayerName.lowercase()) {
            "fajr" -> Constants.PrayerKeys.FAJR
            "dhuhr" -> Constants.PrayerKeys.DHUHR
            "asr" -> Constants.PrayerKeys.ASR
            "maghrib" -> Constants.PrayerKeys.MAGHRIB
            "isha" -> Constants.PrayerKeys.ISHA
            else -> null
        }
    }

    private fun showFallbackNotification(context: Context, prayerName: String) {
        // ... (Existing fallback logic) ...
        val channelId = AdhanService.CHANNEL_ID
        // ...
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Adhan Notifications",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Plays Adhan sound at prayer times"
                setSound(null, null)
                enableVibration(true)
            }
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
        
        val dismissIntent = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_DISMISS 
        }
        val dismissPendingIntent = PendingIntent.getService(
            context, 0, dismissIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val deleteIntent = Intent(context, AdhanNotificationDismissReceiver::class.java).apply {
            action = AdhanService.ACTION_DISMISS
        }
        val deletePendingIntent = PendingIntent.getBroadcast(
            context, 1, deleteIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val localizedContext = ContentManager.getLocalizedContext(context)

        val prayerNameResId = when (prayerName.lowercase()) {
            "fajr" -> R.string.prayer_fajr
            "dhuhr" -> R.string.prayer_dhuhr
            "asr" -> R.string.prayer_asr
            "maghrib" -> R.string.prayer_maghrib
            "isha" -> R.string.prayer_isha
            else -> R.string.prayer_generic
        }
        val localizedPrayerName = localizedContext.getString(prayerNameResId)
        val title = localizedContext.getString(R.string.notification_adhan_title, localizedPrayerName)

        val notification = NotificationCompat.Builder(context, channelId)
            .setContentTitle(title)
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setContentIntent(dismissPendingIntent)
            .setDeleteIntent(deletePendingIntent)
            .setOngoing(false) 
            .setAutoCancel(false)
            .addAction(
                R.drawable.ic_notification_shield,
                localizedContext.getString(R.string.notification_action_stop),
                dismissPendingIntent
            )
            .build()
        
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(AdhanService.NOTIFICATION_ID, notification)
    }
}


