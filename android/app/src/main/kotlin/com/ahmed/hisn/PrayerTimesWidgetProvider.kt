package com.ahmed.hisn

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat

private const val TAG = "PrayerWidget"
private const val ACTION_WIDGET_TICK = "com.ahmed.hisn.PRAYER_WIDGET_TICK"
private const val ACTION_TOGGLE_THEME = "com.ahmed.hisn.PRAYER_WIDGET_TOGGLE_THEME"
private const val ALARM_REQUEST_CODE = 7001
private const val THEME_TOGGLE_REQUEST_CODE = 7002
private const val BOUNDARY_REQUEST_CODE = 7003

open class PrayerTimesWidgetProvider : AppWidgetProvider() {

    open val layoutId: Int = R.layout.widget_prayer_times_small
    open val isMedium: Boolean = false

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        for (widgetId in appWidgetIds) {
            try {
                val views = RemoteViews(context.packageName, layoutId)
                val enabled = PrayerTimesWidgetUtils.isPrayerEnabled(prefs)
                val result = PrayerTimesWidgetUtils.readPrayerTimesFromPrefs(prefs)
                val language = PrayerTimesWidgetUtils.getLanguage(prefs)

                if (!enabled || result == null) {
                    showUnconfigured(context, views)
                } else {
                    showPrayerTimes(context, views, result.times, language, result.isNextDay)
                }

                appWidgetManager.updateAppWidget(widgetId, views)
            } catch (e: Exception) {
                Log.e(TAG, "Error updating widget $widgetId", e)
                try {
                    val fallback = RemoteViews(context.packageName, layoutId)
                    showUnconfigured(context, fallback)
                    appWidgetManager.updateAppWidget(widgetId, fallback)
                } catch (e2: Exception) {
                    Log.e(TAG, "Fallback update failed", e2)
                }
            }
        }
        // Re-arm the minute alarm in case the chain was broken by Doze, battery
        // optimisation, or a revoked SCHEDULE_EXACT_ALARM permission.
        scheduleMinuteAlarm(context)
    }

    private fun showUnconfigured(context: Context, views: RemoteViews) {
        val (bgRes, textPrimary, textSecondary) = getThemeColors(context)
        views.setInt(R.id.widget_root, "setBackgroundResource", bgRes)
        views.setViewVisibility(R.id.unconfigured_message, View.VISIBLE)
        for (rowId in prayerRowIds) {
            views.setViewVisibility(rowId, View.GONE)
        }
        views.setViewVisibility(R.id.hijri_date, View.GONE)
        if (isMedium) {
            views.setViewVisibility(R.id.countdown, View.GONE)
        }
        views.setTextColor(R.id.unconfigured_message, textSecondary)
        setThemeToggleIntent(context, views)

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
        language: String,
        isNextDay: Boolean = false
    ) {
        val (bgRes, textPrimary, textSecondary) = getThemeColors(context)
        views.setInt(R.id.widget_root, "setBackgroundResource", bgRes)
        views.setViewVisibility(R.id.unconfigured_message, View.GONE)
        for (rowId in prayerRowIds) {
            views.setViewVisibility(rowId, View.VISIBLE)
        }
        setThemeToggleIntent(context, views)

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
            } else {
                views.setTextColor(labelId, textPrimary)
                views.setTextColor(timeId, textSecondary)
                views.setInt(rowId, "setBackgroundColor", Color.TRANSPARENT)
            }
        }

        // Informational row: never highlighted. Hidden until the app has synced a sunrise time.
        views.setViewVisibility(R.id.row_sunrise, if (times.sunrise > 0) View.VISIBLE else View.GONE)
        views.setTextViewText(R.id.label_sunrise, if (isRtl) "الشروق" else "Sunrise")
        views.setTextViewText(R.id.time_sunrise, PrayerTimesWidgetUtils.formatTime(times.sunrise, language))
        views.setTextColor(R.id.label_sunrise, textPrimary)
        views.setTextColor(R.id.time_sunrise, textSecondary)

        views.setTextColor(R.id.hijri_date, textSecondary)
        views.setViewVisibility(R.id.hijri_date, View.VISIBLE)
        views.setTextViewText(R.id.hijri_date, PrayerTimesWidgetUtils.getHijriDateString(language))

        if (isMedium) {
            views.setViewVisibility(R.id.countdown, View.VISIBLE)
            if (nextPrayer != null) {
                val prayerName = PrayerTimesWidgetUtils.getPrayerName(nextPrayer, language)
                val countdownTime = PrayerTimesWidgetUtils.getCountdown(times.getTime(nextPrayer), nowMs, language)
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

    private fun getThemeColors(context: Context): Triple<Int, Int, Int> {
        return try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val storedTheme = prefs.getString(Constants.PrefKeys.WIDGET_PRAYER_THEME, null)
            if (storedTheme == null) {
                prefs.edit().putString(Constants.PrefKeys.WIDGET_PRAYER_THEME, "dark").apply()
            }
            val isDark = (storedTheme ?: "dark") == "dark"
            if (isDark) {
                Triple(
                    R.drawable.widget_bg_dark,
                    ContextCompat.getColor(context, R.color.widget_text_primary_dark),
                    ContextCompat.getColor(context, R.color.widget_text_secondary_dark)
                )
            } else {
                Triple(
                    R.drawable.widget_bg_light,
                    ContextCompat.getColor(context, R.color.widget_text_primary_light),
                    ContextCompat.getColor(context, R.color.widget_text_secondary_light)
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "getThemeColors failed, using light", e)
            Triple(
                R.drawable.widget_bg_light,
                ContextCompat.getColor(context, R.color.widget_text_primary_light),
                ContextCompat.getColor(context, R.color.widget_text_secondary_light)
            )
        }
    }

    private fun setThemeToggleIntent(context: Context, views: RemoteViews) {
        val toggleIntent = Intent(context, javaClass).apply {
            action = ACTION_TOGGLE_THEME
        }
        val requestCode = if (isMedium) THEME_TOGGLE_REQUEST_CODE + 1 else THEME_TOGGLE_REQUEST_CODE
        val pi = PendingIntent.getBroadcast(
            context, requestCode, toggleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.theme_toggle, pi)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleMinuteAlarm(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        if (!hasAnyWidgets(context)) cancelMinuteAlarm(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_WIDGET_TICK -> {
                updateAllWidgets(context)
                scheduleMinuteAlarm(context)
            }
            ACTION_TOGGLE_THEME -> {
                toggleWidgetTheme(context)
                updateAllWidgets(context)
            }
        }
    }

    companion object {
        private val prayerRowIds = intArrayOf(
            R.id.row_fajr, R.id.row_sunrise, R.id.row_dhuhr, R.id.row_asr, R.id.row_maghrib, R.id.row_isha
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
            val now = System.currentTimeMillis()

            // 1) Near-term tick: keeps the countdown live and acts as a safety net.
            armAlarm(am, context, ALARM_REQUEST_CODE, now + 60_000L)

            // 2) Boundary alarm: fires exactly when the next prayer arrives so the
            //    highlight advances on time even if the minute chain is throttled or
            //    dropped under Doze (the freeze fix). Distinct request code so it does
            //    not overwrite the minute tick.
            val boundary = nextPrayerBoundaryMs(context, now)
            if (boundary > now) {
                armAlarm(am, context, BOUNDARY_REQUEST_CODE, boundary + 1_000L)
            }
        }

        private fun armAlarm(am: AlarmManager, context: Context, requestCode: Int, triggerAt: Long) {
            val intent = Intent(ACTION_WIDGET_TICK).setPackage(context.packageName)
            val pi = PendingIntent.getBroadcast(
                context, requestCode, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            } catch (e: SecurityException) {
                // SCHEDULE_EXACT_ALARM revoked on Android 12+ — fall back to an
                // allow-while-idle wakeup so Doze does not defer it until reopen.
                Log.w(TAG, "Exact alarm denied, using allow-while-idle wakeup", e)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } else {
                    am.set(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                }
            }
        }

        private fun nextPrayerBoundaryMs(context: Context, now: Long): Long {
            return try {
                val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                if (!PrayerTimesWidgetUtils.isPrayerEnabled(prefs)) return 0L
                val result = PrayerTimesWidgetUtils.readPrayerTimesFromPrefs(prefs, now) ?: return 0L
                val next = PrayerTimesWidgetUtils.getNextPrayer(result.times, now) ?: return 0L
                result.times.getTime(next)
            } catch (e: Exception) {
                Log.w(TAG, "nextPrayerBoundaryMs failed", e)
                0L
            }
        }

        fun cancelMinuteAlarm(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            for (code in intArrayOf(ALARM_REQUEST_CODE, BOUNDARY_REQUEST_CODE)) {
                val intent = Intent(ACTION_WIDGET_TICK).setPackage(context.packageName)
                val pi = PendingIntent.getBroadcast(
                    context, code, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                am.cancel(pi)
            }
        }

        fun hasAnyWidgets(context: Context): Boolean {
            val mgr = AppWidgetManager.getInstance(context)
            val smallIds = mgr.getAppWidgetIds(ComponentName(context, PrayerTimesWidgetSmall::class.java))
            val mediumIds = mgr.getAppWidgetIds(ComponentName(context, PrayerTimesWidgetMedium::class.java))
            return smallIds.isNotEmpty() || mediumIds.isNotEmpty()
        }

        fun scheduleMinuteAlarmIfWidgetsExist(context: Context) {
            if (hasAnyWidgets(context)) scheduleMinuteAlarm(context)
        }

        private fun toggleWidgetTheme(context: Context) {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val current = prefs.getString(Constants.PrefKeys.WIDGET_PRAYER_THEME, "dark") ?: "dark"
            val next = if (current == "dark") "light" else "dark"
            prefs.edit().putString(Constants.PrefKeys.WIDGET_PRAYER_THEME, next).apply()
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
