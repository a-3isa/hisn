package com.ahmed.hisn

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat

class PrayerSchedulerService : Service() {

    companion object {
        private const val TAG = "PrayerSchedulerService"
        private const val CHANNEL_ID = "prayer_scheduler_channel"
        private const val NOTIFICATION_ID = 3002
        
        private const val ACTION_PRAYER_TIME = "com.ahmed.hisn.ACTION_PRAYER_TIME"
        private const val EXTRA_PRAYER_NAME = "prayer_name"
        private const val EXTRA_PRAYER_TIME = "prayer_time"
        
        fun start(context: Context) {
            val intent = Intent(context, PrayerSchedulerService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try {
                    context.startForegroundService(intent)
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to start foreground service", e)
                    // Fallback to normal service if foreground fails (rare but possible depending on OEM restrictions)
                    try {
                         context.startService(intent)
                    } catch (e2: Exception) {
                         Log.e(TAG, "Failed to start service (fallback)", e2)
                    }
                }
            } else {
                context.startService(intent)
            }
        }
        
        fun stop(context: Context) {
            context.stopService(Intent(context, PrayerSchedulerService::class.java))
        }
    }

    private lateinit var alarmManager: AlarmManager

    override fun onCreate() {
        super.onCreate()
        alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "onStartCommand called")
        startForeground(NOTIFICATION_ID, createNotification())
        
        // Schedule prayer alarms
        schedulePrayerAlarms()
        
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun schedulePrayerAlarms() {
        val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        
        // Read prayer times from SharedPreferences (written by Flutter)
        // Note: Flutter's shared_preferences stores ints as Long on Android
        val fajrTime = prefs.getLong(Constants.PrayerKeys.FAJR, 0L)
        val dhuhrTime = prefs.getLong(Constants.PrayerKeys.DHUHR, 0L)
        val asrTime = prefs.getLong(Constants.PrayerKeys.ASR, 0L)
        val maghribTime = prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L)
        val ishaTime = prefs.getLong(Constants.PrayerKeys.ISHA, 0L)
        
        if (fajrTime == 0L) {
            Log.w(TAG, "No prayer times found in SharedPreferences")
            return
        }
        
        // Schedule alarms for each prayer
        scheduleAlarm("Fajr", fajrTime)
        scheduleAlarm("Dhuhr", dhuhrTime)
        scheduleAlarm("Asr", asrTime)
        scheduleAlarm("Maghrib", maghribTime)
        scheduleAlarm("Isha", ishaTime)
        
        Log.d(TAG, "Prayer alarms scheduled for today")
    }

    private fun scheduleAlarm(prayerName: String, timeMillis: Long) {
        if (timeMillis == 0L) {
             Log.d(TAG, "Skipping $prayerName: Time is 0")
             return
        }
        
        val now = System.currentTimeMillis()
        
        // Fix for Double-Trigger:
        // Strictly check if time is in the past.
        var targetTime = timeMillis
        
        if (targetTime <= now) {
            val diff = (now - targetTime) / 1000 / 60
            Log.d(TAG, "Skipping $prayerName: Time has passed ($diff mins ago)")
            
                // NEW MODIFICATION: Stale Data Fallback (Robust Multi-Day)
                // If the app hasn't been opened to update the times, we might have "Yesterday's" or even older times.
                // Loop to add days until we find a time in the future.
                // Limit to 30 days to prevent infinite loops if something is wrong.
                
                val calendar = java.util.Calendar.getInstance()
                calendar.timeInMillis = targetTime
                
                var daysAdded = 0
                while (calendar.timeInMillis <= now && daysAdded < 30) {
                    calendar.add(java.util.Calendar.DAY_OF_YEAR, 1)
                    daysAdded++
                }
                
                val futureTime = calendar.timeInMillis
                
                if (futureTime > now) {
                    Log.d(TAG, "Fallback: Scheduling $prayerName for future (+$daysAdded days)")
                    targetTime = futureTime
                } else {
                     Log.d(TAG, "Fallback failed: Could not find future time for $prayerName after 30 days")
                     return
                }
            }
        
        val intent = Intent(this, PrayerAlarmReceiver::class.java).apply {
            action = ACTION_PRAYER_TIME
            putExtra(EXTRA_PRAYER_NAME, prayerName)
            putExtra(EXTRA_PRAYER_TIME, timeMillis)
        }
        
        val requestCode = getPrayerRequestCode(prayerName)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        
        // Schedule exact alarm
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    targetTime,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    targetTime,
                    pendingIntent
                )
            }
            
            val timeFormat = java.text.SimpleDateFormat("h:mm a", java.util.Locale.getDefault())
            Log.d(TAG, "SUCCESS: $prayerName alarm scheduled for ${timeFormat.format(java.util.Date(targetTime))}")
        } catch (e: SecurityException) {
            Log.e(TAG, "FAILED to schedule $prayerName: Permission denied (SCHEDULE_EXACT_ALARM)", e)
            // Fallback: If exact alarm is denied, try normal inexact alarm (better than nothing)
            try {
                alarmManager.set(
                    AlarmManager.RTC_WAKEUP,
                    targetTime,
                    pendingIntent
                )
                Log.d(TAG, "Fallback: Scheduled inexact alarm for $prayerName")
            } catch (e2: Exception) {
                Log.e(TAG, "Fallback failed for $prayerName", e2)
            }
        } catch (e: Exception) {
            Log.e(TAG, "FAILED to schedule $prayerName: ${e.message}", e)
        }
    }

    private fun getPrayerRequestCode(prayerName: String): Int {
        return when (prayerName.lowercase()) {
            "fajr" -> 1001
            "dhuhr" -> 1002
            "asr" -> 1003
            "maghrib" -> 1004
            "isha" -> 1005
            else -> 1000
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Prayer Scheduler",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps prayer time notifications active"
            }
            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Prayer Tracking Active")
            // .setContentText("Monitoring prayer times")
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
}

/**
 * BroadcastReceiver that triggers when prayer time alarm fires
 */
class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prayerName = intent.getStringExtra("prayer_name") ?: return
        val prayerTime = intent.getLongExtra("prayer_time", 0)
        
        Log.d("PrayerAlarmReceiver", "Prayer time reached: $prayerName")

        // Acquire a WakeLock to ensure we can start the service before CPU sleeps
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        val wakeLock = powerManager.newWakeLock(
            android.os.PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:PrayerAlarmWakeLock"
        )
        wakeLock.acquire(10 * 1000L) // 10 seconds timeout

        try {
            // Check if prayer already completed
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val today = java.time.LocalDate.now().toString()
            val completionKey = Constants.PrayerKeys.getCompletedKey(today, prayerName)
            val isCompleted = prefs.getBoolean(completionKey, false)
            
            if (!isCompleted) {
                // Start Adhan Service
                Log.d("PrayerAlarmReceiver", "Prayer time reached ($prayerName), starting Adhan.")
                try {
                    AdhanService.start(context, prayerName)
                } catch (e: Exception) {
                    Log.e("PrayerAlarmReceiver", "Failed to start AdhanService", e)
                    // Fallback: Post a high-priority notification if Service start fails
                    showFallbackNotification(context, prayerName)
                }
            } else {
                Log.d("PrayerAlarmReceiver", "$prayerName already completed, skipping overlay")
            }
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }

    private fun showFallbackNotification(context: Context, prayerName: String) {
        val channelId = "adhan_fallback_channel"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "Adhan Alerts",
                NotificationManager.IMPORTANCE_HIGH
            )
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }

        // Open App on click
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val pendingIntent = PendingIntent.getActivity(
            context, 0,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val notification = NotificationCompat.Builder(context, channelId)
            .setContentTitle("Time for $prayerName")
            .setContentText("Tap to open app")
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()
        
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(prayerName.hashCode(), notification)
    }
}


