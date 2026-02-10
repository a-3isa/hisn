// android/app/src/main/kotlin/com/ahmed/hisn/NotificationHelper.kt
// Shared notification builder utilities to reduce code duplication

package com.ahmed.hisn

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import com.ahmed.hisn.R

/**
 * NotificationHelper provides reusable notification building utilities.
 * 
 * This class centralizes common notification patterns to reduce code duplication
 * across services (HesnMonitorService, AdhanService, PrayerSchedulerService, etc.).
 */
object NotificationHelper {
    
    /**
     * Channel IDs used across the app
     */
    object Channels {
        const val MONITOR_SERVICE = "hesn_monitor_service"
        const val CONTENT_REMINDER = "hesn_content_reminder"
        const val ADHAN = "hesn_adhan"
        const val PRAYER_ALARM = "hesn_prayer_alarm"
        const val SERVICE_HEALTH = "service_health"
        const val PERIODIC_REMINDER = "periodic_reminder"
    }
    
    /**
     * Create a notification channel for Android O+.
     * Safe to call multiple times (idempotent).
     * 
     * @param context Application context
     * @param channelId Unique channel identifier
     * @param channelName User-visible channel name
     * @param importance Notification importance level
     * @param description Channel description (optional)
     * @param enableVibration Whether to enable vibration (default: false)
     * @param enableLights Whether to enable LED lights (default: false)
     */
    fun createNotificationChannel(
        context: Context,
        channelId: String,
        channelName: String,
        importance: Int = NotificationManager.IMPORTANCE_DEFAULT,
        description: String? = null,
        enableVibration: Boolean = false,
        enableLights: Boolean = false
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(channelId, channelName, importance).apply {
                this.description = description
                this.enableVibration(enableVibration)
                this.enableLights(enableLights)
            }
            val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.createNotificationChannel(channel)
        }
    }
    
    /**
     * Create a PendingIntent to open the main app activity.
     * 
     * @param context Application context
     * @param action Optional intent action (default: null)
     * @param flags PendingIntent flags (default: FLAG_UPDATE_CURRENT | FLAG_IMMUTABLE)
     */
    fun createAppPendingIntent(
        context: Context,
        action: String? = null,
        flags: Int = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (action != null) {
                this.action = action
            }
        }
        return PendingIntent.getActivity(context, 0, intent, flags)
    }
    
    /**
     * Create a basic notification builder with common defaults.
     * 
     * @param context Application context
     * @param channelId Notification channel ID
     * @param title Notification title
     * @param text Notification text
     * @param pendingIntent Intent to open when notification is tapped
     * @param smallIcon Icon resource ID (default: ic_notification_shield)
     * @param priority Notification priority (default: PRIORITY_DEFAULT)
     * @param autoCancel Whether to auto-cancel when tapped (default: true)
     * @param ongoing Whether notification is ongoing (default: false)
     */
    fun createBasicNotificationBuilder(
        context: Context,
        channelId: String,
        title: String,
        text: String,
        pendingIntent: PendingIntent,
        smallIcon: Int = R.drawable.ic_notification_shield,
        priority: Int = NotificationCompat.PRIORITY_DEFAULT,
        autoCancel: Boolean = true,
        ongoing: Boolean = false
    ): NotificationCompat.Builder {
        return NotificationCompat.Builder(context, channelId)
            .setSmallIcon(smallIcon)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(pendingIntent)
            .setPriority(priority)
            .setAutoCancel(autoCancel)
            .setOngoing(ongoing)
    }
    
    /**
     * Create a big text style notification builder.
     * Useful for long content like Quran verses or adhkar.
     * 
     * @param context Application context
     * @param channelId Notification channel ID
     * @param title Notification title
     * @param text Main notification text
     * @param bigText Full text to display in expanded view
     * @param summaryText Summary text shown below big text (optional)
     * @param pendingIntent Intent to open when notification is tapped
     * @param smallIcon Icon resource ID (default: ic_notification_shield)
     * @param priority Notification priority (default: PRIORITY_DEFAULT)
     * @param autoCancel Whether to auto-cancel when tapped (default: true)
     */
    fun createBigTextNotificationBuilder(
        context: Context,
        channelId: String,
        title: String,
        text: String,
        bigText: String,
        summaryText: String? = null,
        pendingIntent: PendingIntent,
        smallIcon: Int = R.drawable.ic_notification_shield,
        priority: Int = NotificationCompat.PRIORITY_DEFAULT,
        autoCancel: Boolean = true
    ): NotificationCompat.Builder {
        val style = NotificationCompat.BigTextStyle()
            .bigText(bigText)
            .setSummaryText(summaryText)
        
        return createBasicNotificationBuilder(
            context, channelId, title, text, pendingIntent,
            smallIcon, priority, autoCancel, ongoing = false
        ).setStyle(style)
    }
    
    /**
     * Create a notification with action buttons.
     * 
     * @param context Application context
     * @param channelId Notification channel ID
     * @param title Notification title
     * @param text Notification text
     * @param pendingIntent Intent to open when notification is tapped
     * @param actions List of action pairs: (icon resource, label, pending intent)
     * @param smallIcon Icon resource ID (default: ic_notification_shield)
     * @param priority Notification priority (default: PRIORITY_DEFAULT)
     * @param autoCancel Whether to auto-cancel when tapped (default: true)
     * @param ongoing Whether notification is ongoing (default: false)
     */
    fun createNotificationWithActions(
        context: Context,
        channelId: String,
        title: String,
        text: String,
        pendingIntent: PendingIntent,
        actions: List<Triple<Int, String, PendingIntent>>,
        smallIcon: Int = R.drawable.ic_notification_shield,
        priority: Int = NotificationCompat.PRIORITY_DEFAULT,
        autoCancel: Boolean = true,
        ongoing: Boolean = false
    ): NotificationCompat.Builder {
        val builder = createBasicNotificationBuilder(
            context, channelId, title, text, pendingIntent,
            smallIcon, priority, autoCancel, ongoing
        )
        
        actions.forEach { (icon, label, actionIntent) ->
            builder.addAction(icon, label, actionIntent)
        }
        
        return builder
    }
    
    /**
     * Initialize all notification channels used by the app.
     * Should be called during app initialization.
     * 
     * @param context Application context
     */
    fun initializeAllChannels(context: Context) {
        // Monitor service channel (foreground service)
        createNotificationChannel(
            context,
            Channels.MONITOR_SERVICE,
            context.getString(R.string.notification_channel_monitor),
            NotificationManager.IMPORTANCE_LOW,
            context.getString(R.string.notification_channel_monitor_description),
            enableVibration = false,
            enableLights = false
        )
        
        // Content reminder channel (high priority)
        createNotificationChannel(
            context,
            Channels.CONTENT_REMINDER,
            context.getString(R.string.notification_channel_content),
            NotificationManager.IMPORTANCE_HIGH,
            context.getString(R.string.notification_channel_content_description),
            enableVibration = true,
            enableLights = true
        )
        
        // Adhan channel
        createNotificationChannel(
            context,
            Channels.ADHAN,
            context.getString(R.string.notification_channel_adhan),
            NotificationManager.IMPORTANCE_HIGH,
            context.getString(R.string.notification_channel_adhan_description),
            enableVibration = true,
            enableLights = true
        )
        
        // Prayer alarm channel
        createNotificationChannel(
            context,
            Channels.PRAYER_ALARM,
            context.getString(R.string.notification_channel_prayer_alarm),
            NotificationManager.IMPORTANCE_HIGH,
            context.getString(R.string.notification_channel_prayer_alarm_description),
            enableVibration = true,
            enableLights = true
        )
        
        // Service health channel
        createNotificationChannel(
            context,
            Channels.SERVICE_HEALTH,
            "Service Health",
            NotificationManager.IMPORTANCE_DEFAULT,
            "Content notifications when monitoring is paused",
            enableVibration = false,
            enableLights = false
        )
        
        // Periodic reminder channel
        createNotificationChannel(
            context,
            Channels.PERIODIC_REMINDER,
            "Periodic Reminders",
            NotificationManager.IMPORTANCE_DEFAULT,
            "Reminders every 15 minutes",
            enableVibration = true,
            enableLights = false
        )
    }
}
