package com.ahmed.hisn

import android.content.Context
import android.content.SharedPreferences
import java.text.SimpleDateFormat
import java.time.chrono.HijrahDate
import java.time.format.DateTimeFormatter
import java.util.Date
import java.util.Locale

object PrayerTimesWidgetUtils {

    enum class Prayer { FAJR, DHUHR, ASR, MAGHRIB, ISHA }

    data class PrayerTimes(
        val fajr: Long,
        val dhuhr: Long,
        val asr: Long,
        val maghrib: Long,
        val isha: Long
    ) {
        fun getTime(prayer: Prayer): Long = when (prayer) {
            Prayer.FAJR -> fajr
            Prayer.DHUHR -> dhuhr
            Prayer.ASR -> asr
            Prayer.MAGHRIB -> maghrib
            Prayer.ISHA -> isha
        }
    }

    fun readPrayerTimesFromPrefs(prefs: SharedPreferences): PrayerTimes? {
        val fajr = readLong(prefs, Constants.PrayerKeys.TODAY_FAJR)
        val dhuhr = readLong(prefs, Constants.PrayerKeys.TODAY_DHUHR)
        val asr = readLong(prefs, Constants.PrayerKeys.TODAY_ASR)
        val maghrib = readLong(prefs, Constants.PrayerKeys.TODAY_MAGHRIB)
        val isha = readLong(prefs, Constants.PrayerKeys.TODAY_ISHA)
        if (fajr <= 0 && dhuhr <= 0 && asr <= 0 && maghrib <= 0 && isha <= 0) return null
        return PrayerTimes(fajr, dhuhr, asr, maghrib, isha)
    }

    fun isPrayerEnabled(prefs: SharedPreferences): Boolean {
        return prefs.getBoolean(Constants.PrefKeys.PRAYER_ENABLED, false)
    }

    fun getNextPrayer(times: PrayerTimes, nowMs: Long = System.currentTimeMillis()): Prayer? {
        for (p in Prayer.values()) {
            if (times.getTime(p) > nowMs) return p
        }
        return null
    }

    fun formatTime(ms: Long, language: String): String {
        if (ms <= 0) return "--:--"
        val locale = if (language == "ar") Locale("ar") else Locale.ENGLISH
        val sdf = SimpleDateFormat("h:mm a", locale)
        return sdf.format(Date(ms))
    }

    fun getHijriDateString(language: String): String {
        return try {
            val hijriDate = HijrahDate.now()
            val locale = if (language == "ar") Locale("ar") else Locale.ENGLISH
            val formatter = DateTimeFormatter.ofPattern("d MMMM yyyy", locale)
            hijriDate.format(formatter)
        } catch (e: Exception) {
            ""
        }
    }

    fun getCountdown(nextPrayerMs: Long, nowMs: Long = System.currentTimeMillis()): String {
        val diff = nextPrayerMs - nowMs
        if (diff <= 0) return ""
        val totalMinutes = diff / 60_000
        val hours = totalMinutes / 60
        val minutes = totalMinutes % 60
        return if (hours > 0) "${hours}h ${minutes}m" else "${minutes}m"
    }

    fun getPrayerName(prayer: Prayer, language: String): String {
        return if (language == "ar") {
            when (prayer) {
                Prayer.FAJR -> "الفجر"
                Prayer.DHUHR -> "الظهر"
                Prayer.ASR -> "العصر"
                Prayer.MAGHRIB -> "المغرب"
                Prayer.ISHA -> "العشاء"
            }
        } else {
            when (prayer) {
                Prayer.FAJR -> "Fajr"
                Prayer.DHUHR -> "Dhuhr"
                Prayer.ASR -> "Asr"
                Prayer.MAGHRIB -> "Maghrib"
                Prayer.ISHA -> "Isha"
            }
        }
    }

    fun getLanguage(prefs: SharedPreferences): String {
        return prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") ?: "ar"
    }

    private fun readLong(prefs: SharedPreferences, key: String): Long {
        return try {
            prefs.getLong(key, 0L)
        } catch (e: ClassCastException) {
            try {
                prefs.getInt(key, 0).toLong()
            } catch (e2: Exception) {
                0L
            }
        }
    }
}
