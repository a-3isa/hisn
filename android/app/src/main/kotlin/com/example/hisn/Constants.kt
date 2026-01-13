package com.example.hisn

object Constants {
    const val PREFS_NAME = "FlutterSharedPreferences"

    object PrefKeys {
        const val BLOCKED_APPS_LIST = "flutter.blocked_apps_list"
        const val LAST_OVERLAY_SHOWN_TIME = "flutter.last_overlay_shown_time"
        const val INTERRUPTION_INTERVAL_MINUTES = "flutter.interruption_interval_minutes"
        const val USER_STATS = "flutter.user_stats"
    }

    object PrayerKeys {
        const val FAJR = "flutter.prayer_time_fajr"
        const val DHUHR = "flutter.prayer_time_dhuhr"
        const val ASR = "flutter.prayer_time_asr"
        const val MAGHRIB = "flutter.prayer_time_maghrib"
        const val ISHA = "flutter.prayer_time_isha"
        
        // Helper to get key by name
        fun getCompletedKey(date: String, prayerName: String): String {
            return "flutter.prayer_completed_${date}_${prayerName.lowercase()}"
        }
    }
}
