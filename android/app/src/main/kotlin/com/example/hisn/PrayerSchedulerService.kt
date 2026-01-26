package com.example.hisn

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
        
        private const val ACTION_PRAYER_TIME = "com.example.hisn.ACTION_PRAYER_TIME"
        private const val EXTRA_PRAYER_NAME = "prayer_name"
        private const val EXTRA_PRAYER_TIME = "prayer_time"
        
        fun start(context: Context) {
            val intent = Intent(context, PrayerSchedulerService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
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
        
        // Stop the service now that work is done, removing the notification
        stopSelf()
    }

    private fun scheduleAlarm(prayerName: String, timeMillis: Long) {
        if (timeMillis == 0L) {
             Log.d(TAG, "Skipping $prayerName: Time is 0")
             return
        }
        
        val now = System.currentTimeMillis()
        
        // Only schedule if time is in the future
        if (timeMillis <= now) {
            // Log details about why we are skipping
            val diff = (now - timeMillis) / 1000 / 60
            Log.d(TAG, "Skipping $prayerName: Time has passed ($diff mins ago)")
            return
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
                    timeMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    timeMillis,
                    pendingIntent
                )
            }
            
            val timeFormat = java.text.SimpleDateFormat("h:mm a", java.util.Locale.getDefault())
            Log.d(TAG, "SUCCESS: $prayerName alarm scheduled for ${timeFormat.format(java.util.Date(timeMillis))}")
        } catch (e: SecurityException) {
            Log.e(TAG, "FAILED to schedule $prayerName: Permission denied (SCHEDULE_EXACT_ALARM)", e)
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
            .setContentText("Monitoring prayer times")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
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
        
        // Check if prayer already completed
        // Check if prayer already completed
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val today = java.time.LocalDate.now().toString()
        val completionKey = Constants.PrayerKeys.getCompletedKey(today, prayerName)
        val isCompleted = prefs.getBoolean(completionKey, false)
        
        if (!isCompleted) {
            // Start Adhan Service
            Log.d("PrayerAlarmReceiver", "Prayer time reached ($prayerName), starting Adhan.")
            AdhanService.start(context, prayerName)
        } else {
            Log.d("PrayerAlarmReceiver", "$prayerName already completed, skipping overlay")
        }
    }
}


