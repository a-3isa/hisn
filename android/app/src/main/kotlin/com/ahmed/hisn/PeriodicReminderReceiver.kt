package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.os.Build
import androidx.core.app.NotificationCompat
import android.media.RingtoneManager

class PeriodicReminderReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "periodic_reminders"
        const val NOTIFICATION_ID = 8888
        private const val TAG = "PeriodicReminder"

        fun schedule(context: Context) {
             try {
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
                val intent = Intent(context, PeriodicReminderReceiver::class.java)
                val pendingIntent = PendingIntent.getBroadcast(
                    context,
                    NOTIFICATION_ID, // Use fixed ID for update
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val interval = android.app.AlarmManager.INTERVAL_FIFTEEN_MINUTES
                val triggerTime = System.currentTimeMillis() + interval

                alarmManager.setInexactRepeating(
                    android.app.AlarmManager.RTC_WAKEUP,
                    triggerTime,
                    interval,
                    pendingIntent
                )
                android.util.Log.d(TAG, "Scheduled 15-minute periodic reminder")
            } catch (e: Exception) {
                android.util.Log.e(TAG, "Failed to schedule periodic reminder", e)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // Create channel
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Periodic Reminders",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Reminders every 15 minutes"
                enableVibration(true)
            }
            notificationManager.createNotificationChannel(channel)
        }

        val appIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val pendingIntent = PendingIntent.getActivity(
            context, 0, appIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setContentTitle("Hisn Reminder")
            .setContentText("Remember Allah")
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setSound(soundUri)

        notificationManager.notify(NOTIFICATION_ID, builder.build())
        
        // Reschedule implicitly handled by repeating alarm, but on some OEMs we might need explicit.
        // For now, let's trust setInexactRepeating.
    }
}
