package com.ahmed.hisn

object Constants {
    const val PREFS_NAME = "FlutterSharedPreferences"

    object PrefKeys {
        const val BLOCKED_APPS_LIST = "flutter.blocked_apps_list"
        const val LAST_OVERLAY_SHOWN_TIME = "flutter.last_overlay_shown_time"
        const val INTERRUPTION_INTERVAL_MINUTES = "flutter.interruption_interval_minutes"
        const val CONTENT_NOTIFICATION_INTERVAL_MINUTES = "flutter.content_notification_interval_minutes"
        const val LAST_CONTENT_NOTIFICATION_DISMISS_TIME = "flutter.last_content_notification_dismiss_time"
        const val CONTENT_NOTIFICATION_SHOWING = "flutter.content_notification_showing"
        const val CONTENT_NOTIFICATION_SHOWN_AT = "flutter.content_notification_shown_at"
        const val LAST_CONTENT_NOTIFICATION_SHOW_TIME = "flutter.last_content_notification_show_time"
        const val CONTENT_NOTIFICATION_SESSION_ID = "flutter.content_notification_session_id"
        const val CONTENT_NOTIFICATION_DECISION_SESSION_ID = "flutter.content_notification_decision_session_id"
        const val ONBOARDING_COMPLETE = "flutter.onboarding_complete"
        const val LAST_BLOCKED_APP_OPEN_TIME = "flutter.last_blocked_app_open_time"
        const val USER_STATS = "flutter.user_stats"
        const val CONTENT_INDEX_QURAN = "flutter.quran_content_index"
        /** Last ayah actually displayed (overlay/notification). Home "last read" reads this so all systems show same position. */
        const val QURAN_LAST_DISPLAYED_INDEX = "flutter.quran_last_displayed_index"
        const val CONTENT_INDEX_HISN = "flutter.hisn_content_index"
        const val FAVORITES_CONTENT_INDEX = "flutter.favorites_content_index"
        const val ADHKAR_COUNTERS_JSON = "flutter.adhkar_counters_json"
        const val APP_LANGUAGE = "flutter.app_language"
        /** Flutter-scheduled content JSON for overlay (single source of truth when set). */
        const val SCHEDULED_CONTENT = "flutter.scheduled_content"
        const val CONTENT_ENABLED_QURAN = "flutter.content_enabled_quran"
        const val CONTENT_ENABLED_ADHKAR = "flutter.content_enabled_adhkar"
        const val ADHAN_MUTED = "flutter.adhan_muted"
        const val ADHAN_VIBRATE = "flutter.adhan_vibrate"
        /** Master switch for the reminder overlay. False = never show the overlay, stand the monitor down. */
        const val OVERLAY_ENABLED = "flutter.overlay_enabled"
        /** Seconds the overlay stays up before closing itself. 0 = stay until the user dismisses it. */
        const val OVERLAY_DISPLAY_DURATION_SECONDS = "flutter.overlay_display_duration_seconds"
        const val SHOW_OVERLAY_DURING_USAGE = "flutter.show_overlay_during_usage"
        const val PRAYER_ENABLED = "flutter.prayer_enabled"
        const val WIDGET_PRAYER_THEME = "flutter.widget_prayer_theme"
    }

    object PrayerKeys {
        const val FAJR = "flutter.prayer_time_fajr"
        const val SUNRISE = "flutter.prayer_time_sunrise" // widget display only
        const val DHUHR = "flutter.prayer_time_dhuhr"
        const val ASR = "flutter.prayer_time_asr"
        const val MAGHRIB = "flutter.prayer_time_maghrib"
        const val ISHA = "flutter.prayer_time_isha"

        // Today's actual prayer times (used by overlay windows / missed checks).
        // Falls back to the keys above when not available.
        const val TODAY_FAJR = "flutter.prayer_time_today_fajr"
        const val TODAY_SUNRISE = "flutter.prayer_time_today_sunrise"
        const val TODAY_DHUHR = "flutter.prayer_time_today_dhuhr"
        const val TODAY_ASR = "flutter.prayer_time_today_asr"
        const val TODAY_MAGHRIB = "flutter.prayer_time_today_maghrib"
        const val TODAY_ISHA = "flutter.prayer_time_today_isha"
        
        // Helper to get key by name
        fun getCompletedKey(date: String, prayerName: String): String {
            return "flutter.prayer_completed_${date}_${prayerName.lowercase()}"
        }
    }

    object DailyCheckKeys {
        const val MORNING_ADHKAR = "morning_adhkar"
        const val EVENING_ADHKAR = "evening_adhkar"

        fun getCompletedKey(date: String, checkName: String): String {
            return "flutter.daily_check_completed_${date}_${checkName.lowercase()}"
        }
    }
}
