package com.ahmed.hisn

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import android.view.View
import android.widget.RemoteViews

private const val TAG = "PrayerWidget"
private const val ACTION_WIDGET_TICK = "com.ahmed.hisn.PRAYER_WIDGET_TICK"
private const val ALARM_REQUEST_CODE = 7001

open class PrayerTimesWidgetProvider : AppWidgetProvider() {

    open val layoutId: Int = R.layout.widget_prayer_times_small
    open val isMedium: Boolean = false

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val enabled = PrayerTimesWidgetUtils.isPrayerEnabled(prefs)
            val times = PrayerTimesWidgetUtils.readPrayerTimesFromPrefs(prefs)
            val language = PrayerTimesWidgetUtils.getLanguage(prefs)

            for (widgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, layoutId)

                if (!enabled || times == null) {
                    showUnconfigured(context, views)
                } else {
                    showPrayerTimes(context, views, times, language)
                }

                appWidgetManager.updateAppWidget(widgetId, views)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error updating widget", e)
        }
    }

    private fun showUnconfigured(context: Context, views: RemoteViews) {
        views.setViewVisibility(R.id.unconfigured_message, View.VISIBLE)
        for (rowId in prayerRowIds) {
            views.setViewVisibility(rowId, View.GONE)
        }
        views.setViewVisibility(R.id.hijri_date, View.GONE)
        if (isMedium) {
            views.setViewVisibility(R.id.countdown, View.GONE)
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val pendingIntent = PendingIntent.getActivity(
            context, 0, launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
    }

    private fun showPrayerTimes(
        context: Context,
        views: RemoteViews,
        times: PrayerTimesWidgetUtils.PrayerTimes,
        language: String
    ) {
        views.setViewVisibility(R.id.unconfigured_message, View.GONE)
        for (rowId in prayerRowIds) {
            views.setViewVisibility(rowId, View.VISIBLE)
        }

        val isRtl = language == "ar"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.JELLY_BEAN_MR1) {
            val dir = if (isRtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            views.setInt(R.id.widget_root, "setLayoutDirection", dir)
        }

        val nowMs = System.currentTimeMillis()
        val nextPrayer = PrayerTimesWidgetUtils.getNextPrayer(times, nowMs)
        val accentColor = 0xFF4CAF50.toInt()

        for (prayer in PrayerTimesWidgetUtils.Prayer.values()) {
            val (labelId, timeId, rowId) = getPrayerViewIds(prayer)
            views.setTextViewText(labelId, PrayerTimesWidgetUtils.getPrayerName(prayer, language))
            views.setTextViewText(timeId, PrayerTimesWidgetUtils.formatTime(times.getTime(prayer), language))

            if (prayer == nextPrayer) {
                views.setTextColor(labelId, accentColor)
                views.setTextColor(timeId, accentColor)
                views.setInt(rowId, "setBackgroundResource", R.drawable.widget_row_highlight)
            }
        }

        views.setViewVisibility(R.id.hijri_date, View.VISIBLE)
        views.setTextViewText(R.id.hijri_date, PrayerTimesWidgetUtils.getHijriDateString(language))

        if (isMedium) {
            views.setViewVisibility(R.id.countdown, View.VISIBLE)
            if (nextPrayer != null) {
                val prayerName = PrayerTimesWidgetUtils.getPrayerName(nextPrayer, language)
                val countdownTime = PrayerTimesWidgetUtils.getCountdown(times.getTime(nextPrayer), nowMs)
                views.setTextViewText(R.id.countdown, "$prayerName · $countdownTime")
            } else {
                views.setTextViewText(R.id.countdown, "")
            }
        }

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val pendingIntent = PendingIntent.getActivity(
            context, 0, launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleMinuteAlarm(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        cancelMinuteAlarm(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_WIDGET_TICK) {
            updateAllWidgets(context)
            scheduleMinuteAlarm(context)
        }
    }

    companion object {
        private val prayerRowIds = intArrayOf(
            R.id.row_fajr, R.id.row_dhuhr, R.id.row_asr, R.id.row_maghrib, R.id.row_isha
        )

        fun updateAllWidgets(context: Context) {
            val mgr = AppWidgetManager.getInstance(context)
            for (cls in arrayOf(PrayerTimesWidgetSmall::class.java, PrayerTimesWidgetMedium::class.java)) {
                val ids = mgr.getAppWidgetIds(ComponentName(context, cls))
                if (ids.isNotEmpty()) {
                    val intent = Intent(context, cls).apply {
                        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                    }
                    context.sendBroadcast(intent)
                }
            }
        }

        fun scheduleMinuteAlarm(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, PrayerTimesWidgetSmall::class.java).apply {
                action = ACTION_WIDGET_TICK
            }
            val pi = PendingIntent.getBroadcast(
                context, ALARM_REQUEST_CODE, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val triggerAt = System.currentTimeMillis() + 60_000L
            am.set(AlarmManager.RTC, triggerAt, pi)
        }

        fun cancelMinuteAlarm(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, PrayerTimesWidgetSmall::class.java).apply {
                action = ACTION_WIDGET_TICK
            }
            val pi = PendingIntent.getBroadcast(
                context, ALARM_REQUEST_CODE, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.cancel(pi)
        }

        private fun getPrayerViewIds(prayer: PrayerTimesWidgetUtils.Prayer): Triple<Int, Int, Int> {
            return when (prayer) {
                PrayerTimesWidgetUtils.Prayer.FAJR -> Triple(R.id.label_fajr, R.id.time_fajr, R.id.row_fajr)
                PrayerTimesWidgetUtils.Prayer.DHUHR -> Triple(R.id.label_dhuhr, R.id.time_dhuhr, R.id.row_dhuhr)
                PrayerTimesWidgetUtils.Prayer.ASR -> Triple(R.id.label_asr, R.id.time_asr, R.id.row_asr)
                PrayerTimesWidgetUtils.Prayer.MAGHRIB -> Triple(R.id.label_maghrib, R.id.time_maghrib, R.id.row_maghrib)
                PrayerTimesWidgetUtils.Prayer.ISHA -> Triple(R.id.label_isha, R.id.time_isha, R.id.row_isha)
            }
        }
    }
}

class PrayerTimesWidgetSmall : PrayerTimesWidgetProvider() {
    override val layoutId = R.layout.widget_prayer_times_small
    override val isMedium = false
}

class PrayerTimesWidgetMedium : PrayerTimesWidgetProvider() {
    override val layoutId = R.layout.widget_prayer_times_medium
    override val isMedium = true
}
