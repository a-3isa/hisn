package com.ahmed.hisn

import android.content.Context
import android.content.SharedPreferences
import java.text.SimpleDateFormat
import java.time.chrono.HijrahDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.Date
import java.util.Locale

object PrayerTimesWidgetUtils {

    enum class Prayer { FAJR, DHUHR, ASR, MAGHRIB, ISHA }

    /** Converts Western digits to Arabic-Indic (٠١٢٣٤٥٦٧٨٩) when language is ar */
    fun localizeDigits(text: String, language: String): String {
        if (language != "ar") return text
        val arabicDigits = charArrayOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')
        return text.map { c ->
            if (c in '0'..'9') arabicDigits[c - '0'] else c
        }.joinToString("")
    }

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

    /**
     * Returns prayer times to display. When all of today's prayers have passed,
     * returns tomorrow's times (from next-occurrence keys) so the widget shows
     * the next day even before midnight.
     */
    fun readPrayerTimesFromPrefs(prefs: SharedPreferences, nowMs: Long = System.currentTimeMillis()): PrayerTimesResult? {
        val todayFajr = readLong(prefs, Constants.PrayerKeys.TODAY_FAJR)
        val todayDhuhr = readLong(prefs, Constants.PrayerKeys.TODAY_DHUHR)
        val todayAsr = readLong(prefs, Constants.PrayerKeys.TODAY_ASR)
        val todayMaghrib = readLong(prefs, Constants.PrayerKeys.TODAY_MAGHRIB)
        val todayIsha = readLong(prefs, Constants.PrayerKeys.TODAY_ISHA)
        val todayTimes = PrayerTimes(todayFajr, todayDhuhr, todayAsr, todayMaghrib, todayIsha)

        val hasValidToday = todayFajr > 0 || todayDhuhr > 0 || todayAsr > 0 || todayMaghrib > 0 || todayIsha > 0
        if (hasValidToday && getNextPrayer(todayTimes, nowMs) != null) {
            return PrayerTimesResult(todayTimes, isNextDay = false)
        }

        val nextFajr = readLong(prefs, Constants.PrayerKeys.FAJR)
        val nextDhuhr = readLong(prefs, Constants.PrayerKeys.DHUHR)
        val nextAsr = readLong(prefs, Constants.PrayerKeys.ASR)
        val nextMaghrib = readLong(prefs, Constants.PrayerKeys.MAGHRIB)
        val nextIsha = readLong(prefs, Constants.PrayerKeys.ISHA)
        val nextTimes = PrayerTimes(nextFajr, nextDhuhr, nextAsr, nextMaghrib, nextIsha)
        val hasValidNext = nextFajr > 0 || nextDhuhr > 0 || nextAsr > 0 || nextMaghrib > 0 || nextIsha > 0

        return when {
            hasValidNext -> PrayerTimesResult(nextTimes, isNextDay = true)
            hasValidToday -> PrayerTimesResult(todayTimes, isNextDay = false)
            else -> null
        }
    }

    data class PrayerTimesResult(val times: PrayerTimes, val isNextDay: Boolean)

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
        val formatted = sdf.format(Date(ms))
        return localizeDigits(formatted, language)
    }

    fun getHijriDateString(language: String, offsetDays: Int = 0): String {
        return try {
            val hijriDate = if (offsetDays == 0) HijrahDate.now() else HijrahDate.now().plus(offsetDays.toLong(), ChronoUnit.DAYS)
            val locale = if (language == "ar") Locale("ar") else Locale.ENGLISH
            val formatter = DateTimeFormatter.ofPattern("d MMMM yyyy", locale)
            val formatted = hijriDate.format(formatter)
            localizeDigits(formatted, language)
        } catch (e: Exception) {
            ""
        }
    }

    fun getCountdown(nextPrayerMs: Long, nowMs: Long = System.currentTimeMillis(), language: String = "ar"): String {
        val diff = nextPrayerMs - nowMs
        if (diff <= 0) return ""
        val totalMinutes = diff / 60_000
        val hours = totalMinutes / 60
        val minutes = totalMinutes % 60
        val raw = if (language == "ar") {
            when {
                hours > 0 && minutes > 0 -> "$hours \u0633 $minutes \u062F"
                hours > 0 -> "$hours \u0633"
                else -> "$minutes \u062F"
            }
        } else {
            when {
                hours > 0 && minutes > 0 -> "${hours}h ${minutes}m"
                hours > 0 -> "${hours}h"
                else -> "${minutes}m"
            }
        }
        return localizeDigits(raw, language)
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
