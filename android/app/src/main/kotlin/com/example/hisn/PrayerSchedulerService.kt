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
        startForeground(NOTIFICATION_ID, createNotification())
        
        // Schedule prayer alarms
        schedulePrayerAlarms()
        
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun schedulePrayerAlarms() {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        
        // Read prayer times from SharedPreferences (written by Flutter)
        val fajrTime = prefs.getInt("flutter.prayer_time_fajr", 0)
        val dhuhrTime = prefs.getInt("flutter.prayer_time_dhuhr", 0)
        val asrTime = prefs.getInt("flutter.prayer_time_asr", 0)
        val maghribTime = prefs.getInt("flutter.prayer_time_maghrib", 0)
        val ishaTime = prefs.getInt("flutter.prayer_time_isha", 0)
        
        if (fajrTime == 0) {
            Log.w(TAG, "No prayer times found in SharedPreferences")
            return
        }
        
        // Schedule alarms for each prayer
        scheduleAlarm("Fajr", fajrTime.toLong())
        scheduleAlarm("Dhuhr", dhuhrTime.toLong())
        scheduleAlarm("Asr", asrTime.toLong())
        scheduleAlarm("Maghrib", maghribTime.toLong())
        scheduleAlarm("Isha", ishaTime.toLong())
        
        Log.d(TAG, "Prayer alarms scheduled for today")
    }

    private fun scheduleAlarm(prayerName: String, timeMillis: Long) {
        if (timeMillis == 0L) return
        
        val now = System.currentTimeMillis()
        
        // Only schedule if time is in the future
        if (timeMillis <= now) {
            Log.d(TAG, "$prayerName time has already passed today")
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
        Log.d(TAG, "$prayerName alarm scheduled for ${timeFormat.format(java.util.Date(timeMillis))}")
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
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val today = java.time.LocalDate.now().toString()
        val completionKey = "flutter.prayer_completed_${today}_${prayerName.lowercase()}"
        val isCompleted = prefs.getBoolean(completionKey, false)
        
        if (!isCompleted) {
            // Show prayer overlay
            PrayerOverlayService.show(context, prayerName, prayerTime)
        } else {
            Log.d("PrayerAlarmReceiver", "$prayerName already completed, skipping overlay")
        }
    }
}


