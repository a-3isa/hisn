package com.ahmed.hisn

import android.content.Context
import android.content.SharedPreferences
import java.text.SimpleDateFormat
import java.time.chrono.HijrahDate
import java.time.format.DateTimeFormatter
import java.util.Calendar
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
        val isha: Long,
        val sunrise: Long = 0L
    ) {
        fun getTime(prayer: Prayer): Long = when (prayer) {
            Prayer.FAJR -> fajr
            Prayer.DHUHR -> dhuhr
            Prayer.ASR -> asr
            Prayer.MAGHRIB -> maghrib
            Prayer.ISHA -> isha
        }
    }

    fun readPrayerTimesFromPrefs(prefs: SharedPreferences, nowMs: Long = System.currentTimeMillis()): PrayerTimesResult? =
        resolveTimes(
            today = PrayerTimes(
                fajr = readLong(prefs, Constants.PrayerKeys.TODAY_FAJR),
                dhuhr = readLong(prefs, Constants.PrayerKeys.TODAY_DHUHR),
                asr = readLong(prefs, Constants.PrayerKeys.TODAY_ASR),
                maghrib = readLong(prefs, Constants.PrayerKeys.TODAY_MAGHRIB),
                isha = readLong(prefs, Constants.PrayerKeys.TODAY_ISHA),
                sunrise = readLong(prefs, Constants.PrayerKeys.TODAY_SUNRISE)
            ),
            next = PrayerTimes(
                fajr = readLong(prefs, Constants.PrayerKeys.FAJR),
                dhuhr = readLong(prefs, Constants.PrayerKeys.DHUHR),
                asr = readLong(prefs, Constants.PrayerKeys.ASR),
                maghrib = readLong(prefs, Constants.PrayerKeys.MAGHRIB),
                isha = readLong(prefs, Constants.PrayerKeys.ISHA),
                sunrise = readLong(prefs, Constants.PrayerKeys.SUNRISE)
            ),
            nowMs = nowMs
        )

    /**
     * Returns one coherent day of times that always has an upcoming prayer.
     *
     * [next] can't be shown as is: each entry moves to the following day when its own
     * alarm fires, so it mixes days (after Fajr it holds tomorrow's Fajr but today's
     * Dhuhr) and the widget would stick on Fajr until the app is opened.
     */
    fun resolveTimes(today: PrayerTimes, next: PrayerTimes, nowMs: Long): PrayerTimesResult? {
        if (getNextPrayer(today, nowMs) != null) return PrayerTimesResult(today, isNextDay = false)

        fun latest(nextTime: Long, todayTime: Long) = if (nextTime > 0) nextTime else todayTime
        val source = PrayerTimes(
            fajr = latest(next.fajr, today.fajr),
            dhuhr = latest(next.dhuhr, today.dhuhr),
            asr = latest(next.asr, today.asr),
            maghrib = latest(next.maghrib, today.maghrib),
            isha = latest(next.isha, today.isha),
            sunrise = latest(next.sunrise, today.sunrise)
        )
        if (Prayer.values().all { source.getTime(it) <= 0 }) return null

        // shortcut: reuses saved clock times, so they drift 1-2 min/day until the app is
        // opened (as the adhan alarms do); sync several days from Flutter if that matters.
        val current = moveToDay(source, nowMs, 0)
        if (getNextPrayer(current, nowMs) != null) return PrayerTimesResult(current, isNextDay = false)
        return PrayerTimesResult(moveToDay(source, nowMs, 1), isNextDay = true)
    }

    /** Same clock times, on the local day [dayOffset] days after [nowMs]. */
    private fun moveToDay(times: PrayerTimes, nowMs: Long, dayOffset: Int): PrayerTimes {
        fun move(ms: Long, extraDays: Int = 0): Long {
            if (ms <= 0) return ms
            val clock = Calendar.getInstance().apply { timeInMillis = ms }
            return Calendar.getInstance().apply {
                timeInMillis = nowMs
                add(Calendar.DAY_OF_YEAR, dayOffset + extraDays)
                for (field in intArrayOf(Calendar.HOUR_OF_DAY, Calendar.MINUTE, Calendar.SECOND, Calendar.MILLISECOND)) {
                    set(field, clock.get(field))
                }
            }.timeInMillis
        }
        val maghrib = move(times.maghrib)
        val isha = move(times.isha)
        return PrayerTimes(
            fajr = move(times.fajr),
            dhuhr = move(times.dhuhr),
            asr = move(times.asr),
            maghrib = maghrib,
            // High-latitude Isha can fall after midnight.
            isha = if (isha < maghrib) move(times.isha, extraDays = 1) else isha,
            sunrise = move(times.sunrise)
        )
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

    fun getHijriDateString(language: String): String {
        return try {
            val hijriDate = HijrahDate.now()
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
