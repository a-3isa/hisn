package com.ahmed.hisn

import android.content.Context
import android.content.Intent
import android.util.Log
import org.json.JSONObject
import java.time.Instant
import java.time.format.DateTimeFormatter
import java.util.Calendar
import java.util.UUID

/**
 * Centralized native stats writer to keep overlay + notification events consistent.
 */
object StatsRecorder {
    private const val TAG = "StatsRecorder"
    private const val STATS_UPDATED_ACTION = "com.ahmed.app.STATS_UPDATED"

    fun newNotificationSessionId(): String = UUID.randomUUID().toString()

    fun recordOverlayInteraction(
        context: Context,
        closedApp: Boolean,
        contentType: String?,
        surahId: Int?,
        ayahNum: Int?,
        endSurahId: Int?,
        endAyahNum: Int?,
        categoryName: String?,
        adhkarId: Int?
    ): Boolean {
        val contentId = buildContentId(
            contentType = contentType,
            surahId = surahId,
            ayahNum = ayahNum,
            endAyahNum = endAyahNum,
            categoryName = categoryName,
            adhkarId = adhkarId
        )
        return mutateStats(context) { stats, todayKey, nowIso ->
            incrementTotal(stats, todayKey)
            incrementDecision(stats, todayKey, closedApp)
            if (contentId != null) {
                incrementContentViewed(stats, contentId)
            }
            incrementQuranAyahsRead(
                stats = stats,
                todayKey = todayKey,
                contentType = contentType,
                surahId = surahId,
                ayahNum = ayahNum,
                endSurahId = endSurahId,
                endAyahNum = endAyahNum
            )
            stats.put("lastActivityDate", nowIso)
        }
    }

    fun recordNotificationShown(
        context: Context,
        sessionId: String,
        contentType: String?,
        surahId: Int?,
        ayahNum: Int?,
        endSurahId: Int?,
        endAyahNum: Int?,
        categoryName: String?,
        adhkarId: Int?
    ): Boolean {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(Constants.PrefKeys.CONTENT_NOTIFICATION_SESSION_ID, sessionId)
            .remove(Constants.PrefKeys.CONTENT_NOTIFICATION_DECISION_SESSION_ID)
            .apply()

        val contentId = buildContentId(
            contentType = contentType,
            surahId = surahId,
            ayahNum = ayahNum,
            endAyahNum = endAyahNum,
            categoryName = categoryName,
            adhkarId = adhkarId
        )
        return mutateStats(context) { stats, todayKey, nowIso ->
            incrementTotal(stats, todayKey)
            if (contentId != null) {
                incrementContentViewed(stats, contentId)
            }
            incrementQuranAyahsRead(
                stats = stats,
                todayKey = todayKey,
                contentType = contentType,
                surahId = surahId,
                ayahNum = ayahNum,
                endSurahId = endSurahId,
                endAyahNum = endAyahNum
            )
            stats.put("lastActivityDate", nowIso)
        }
    }

    fun recordNotificationDecision(
        context: Context,
        closedApp: Boolean,
        sessionId: String?,
        contentType: String?,
        surahId: Int?,
        ayahNum: Int?,
        categoryName: String?,
        adhkarId: Int?
    ): Boolean {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val resolvedSession = sessionId ?: prefs.getString(Constants.PrefKeys.CONTENT_NOTIFICATION_SESSION_ID, null)
        if (!resolvedSession.isNullOrEmpty()) {
            val alreadyRecorded = prefs.getString(Constants.PrefKeys.CONTENT_NOTIFICATION_DECISION_SESSION_ID, null)
            if (alreadyRecorded == resolvedSession) {
                Log.d(TAG, "Notification decision ignored (duplicate session=$resolvedSession)")
                return false
            }
            prefs.edit()
                .putString(Constants.PrefKeys.CONTENT_NOTIFICATION_DECISION_SESSION_ID, resolvedSession)
                .apply()
        }

        // Keep content arguments for future parity/analytics expansion, even if current
        // decision semantics only update close/continue counters.
        buildContentId(
            contentType = contentType,
            surahId = surahId,
            ayahNum = ayahNum,
            endAyahNum = null,
            categoryName = categoryName,
            adhkarId = adhkarId
        )

        return mutateStats(context) { stats, todayKey, nowIso ->
            incrementDecision(stats, todayKey, closedApp)
            stats.put("lastActivityDate", nowIso)
        }
    }

    fun buildContentId(
        contentType: String?,
        surahId: Int?,
        ayahNum: Int?,
        endAyahNum: Int?,
        categoryName: String?,
        adhkarId: Int?
    ): String? {
        val normalized = (contentType ?: "").lowercase()
        return if (normalized == "quran") {
            val s = surahId ?: return null
            val a = endAyahNum ?: ayahNum ?: return null
            if (s > 0 && a > 0) "q_${s}_${a}" else null
        } else {
            if ((adhkarId ?: 0) > 0) {
                "s_adhkar_${adhkarId}"
            } else {
                val safeCategory = (categoryName ?: "").replace(Regex("[^a-zA-Z0-9]"), "")
                if (safeCategory.isBlank()) null else "s_${safeCategory}"
            }
        }
    }

    private inline fun mutateStats(
        context: Context,
        mutator: (stats: JSONObject, todayKey: String, nowIso: String) -> Unit
    ): Boolean {
        return try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val statsJson = loadStats(prefs)
            val todayKey = todayKey()
            val nowIso = DateTimeFormatter.ISO_INSTANT.format(Instant.now())

            mutator(statsJson, todayKey, nowIso)

            prefs.edit().putString(Constants.PrefKeys.USER_STATS, statsJson.toString()).apply()
            context.sendBroadcast(Intent(STATS_UPDATED_ACTION))
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to mutate stats", e)
            false
        }
    }

    private fun loadStats(
        prefs: android.content.SharedPreferences
    ): JSONObject {
        val raw = prefs.getString(Constants.PrefKeys.USER_STATS, null) ?: return JSONObject()
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    private fun incrementTotal(stats: JSONObject, todayKey: String) {
        val currentTotal = stats.optInt("totalInterruptions", 0)
        stats.put("totalInterruptions", currentTotal + 1)

        val weeklyData = stats.optJSONObject("weeklyData") ?: JSONObject()
        val todayTotal = weeklyData.optInt(todayKey, 0)
        weeklyData.put(todayKey, todayTotal + 1)
        stats.put("weeklyData", weeklyData)
    }

    private fun incrementDecision(stats: JSONObject, todayKey: String, closedApp: Boolean) {
        if (closedApp) {
            val currentClosed = stats.optInt("timesClosedApp", 0)
            stats.put("timesClosedApp", currentClosed + 1)

            val weeklyClosedData = stats.optJSONObject("weeklyClosedData") ?: JSONObject()
            val todayClosed = weeklyClosedData.optInt(todayKey, 0)
            weeklyClosedData.put(todayKey, todayClosed + 1)
            stats.put("weeklyClosedData", weeklyClosedData)

            val currentTimeSaved = stats.optInt("totalTimeSavedSeconds", 0)
            stats.put("totalTimeSavedSeconds", currentTimeSaved + 300)
        } else {
            val currentContinued = stats.optInt("timesContinued", 0)
            stats.put("timesContinued", currentContinued + 1)
        }
    }

    private fun incrementContentViewed(stats: JSONObject, contentId: String) {
        val contentViewed = stats.optJSONObject("contentViewed") ?: JSONObject()
        val currentViewCount = contentViewed.optInt(contentId, 0)
        contentViewed.put(contentId, currentViewCount + 1)
        stats.put("contentViewed", contentViewed)
    }

    private fun incrementQuranAyahsRead(
        stats: JSONObject,
        todayKey: String,
        contentType: String?,
        surahId: Int?,
        ayahNum: Int?,
        endSurahId: Int?,
        endAyahNum: Int?
    ) {
        val range = quranAyahRange(
            contentType = contentType,
            surahId = surahId,
            ayahNum = ayahNum,
            endSurahId = endSurahId,
            endAyahNum = endAyahNum
        )
        if (range == null) return

        val span = range.endAyah - range.startAyah + 1
        if (span <= 0) return

        val currentTotal = stats.optInt("quranAyahsReadTotal", 0)
        stats.put("quranAyahsReadTotal", currentTotal + span)

        val weekly = stats.optJSONObject("weeklyQuranAyahsReadData") ?: JSONObject()
        val todayTotal = weekly.optInt(todayKey, 0)
        weekly.put(todayKey, todayTotal + span)
        stats.put("weeklyQuranAyahsReadData", weekly)

        // v1 tracking stores one counter per ayah key ("surah:ayah") for accurate unique/repeated metrics.
        val trackingVersion = stats.optInt("quranAyahTrackingVersion", 0)
        val ayahViewed =
            if (trackingVersion >= 1) {
                stats.optJSONObject("quranAyahViewed") ?: JSONObject()
            } else {
                JSONObject()
            }

        for (ayah in range.startAyah..range.endAyah) {
            val ayahKey = "${range.surahId}:$ayah"
            val currentCount = ayahViewed.optInt(ayahKey, 0)
            ayahViewed.put(ayahKey, currentCount + 1)
        }
        stats.put("quranAyahViewed", ayahViewed)
        stats.put("quranAyahTrackingVersion", 1)
    }

    private data class QuranAyahRange(
        val surahId: Int,
        val startAyah: Int,
        val endAyah: Int
    )

    private fun quranAyahRange(
        contentType: String?,
        surahId: Int?,
        ayahNum: Int?,
        endSurahId: Int?,
        endAyahNum: Int?
    ): QuranAyahRange? {
        val normalized = (contentType ?: "").lowercase()
        if (normalized != "quran") return null

        val startSurah = surahId ?: return null
        val startAyah = ayahNum ?: (endAyahNum ?: return null)
        if (startSurah <= 0 || startAyah <= 0) return null

        val finalSurah = endSurahId ?: startSurah
        val finalAyah = endAyahNum ?: startAyah
        if (finalSurah <= 0 || finalAyah <= 0) {
            return QuranAyahRange(startSurah, startAyah, startAyah)
        }
        if (finalSurah != startSurah) {
            return QuranAyahRange(startSurah, startAyah, startAyah)
        }

        return if (finalAyah >= startAyah) {
            QuranAyahRange(startSurah, startAyah, finalAyah)
        } else {
            QuranAyahRange(startSurah, startAyah, startAyah)
        }
    }

    private fun todayKey(): String {
        val calendar = Calendar.getInstance()
        return String.format(
            "%04d-%02d-%02d",
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH)
        )
    }
}
