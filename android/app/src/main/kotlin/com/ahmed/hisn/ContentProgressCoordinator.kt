package com.ahmed.hisn

import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.util.Log
import java.util.UUID
import org.json.JSONObject

/**
 * Centralized coordinator for content consumption + progression updates.
 *
 * This enforces a single advancement pipeline for overlay and notification.
 */
object ContentProgressCoordinator {
    private const val TAG = "ContentProgressCoord"

    const val CHANNEL_OVERLAY_RENDERED = "overlay_rendered"
    const val CHANNEL_NOTIFICATION_POSTED = "notification_posted"
    const val ACTION_REQUEST_FLUTTER_REFILL = "com.ahmed.hisn.REQUEST_FLUTTER_REFILL"

    private const val KEY_EVENT_ID_PREFIX = "flutter.content_progress_last_event_id_"
    private const val KEY_LAST_CONTENT_PREFIX = "flutter.content_progress_last_content_"

    fun newEventId(channel: String): String = "$channel-${UUID.randomUUID()}"

    @Synchronized
    fun consumeNextContent(context: Context, channel: String, eventId: String): ContentWithMetadata {
        require(isSupportedChannel(channel)) { "Unsupported channel=$channel" }
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)

        if (isDuplicateEvent(prefs, channel, eventId)) {
            val cached = loadLastConsumedContent(prefs, channel)
            if (cached != null) {
                Log.d(TAG, "Duplicate event ignored: channel=$channel eventId=$eventId")
                return cached
            }
        }

        val content = ContentManager.getContentWithMetadata(context)
        applyProgressAdvance(context, content)
        persistConsumption(prefs, channel, eventId, content)
        requestFlutterRefill(context, channel, eventId)
        return content
    }

    @Synchronized
    fun consumeProvidedContent(
        context: Context,
        channel: String,
        eventId: String,
        content: ContentWithMetadata
    ): ContentWithMetadata {
        require(isSupportedChannel(channel)) { "Unsupported channel=$channel" }
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)

        if (isDuplicateEvent(prefs, channel, eventId)) {
            val cached = loadLastConsumedContent(prefs, channel)
            if (cached != null) {
                Log.d(TAG, "Duplicate provided-content event ignored: channel=$channel eventId=$eventId")
                return cached
            }
        }

        // Single-consumer ownership for scheduled payload.
        prefs.edit().remove(Constants.PrefKeys.SCHEDULED_CONTENT).apply()

        applyProgressAdvance(context, content)
        persistConsumption(prefs, channel, eventId, content)
        requestFlutterRefill(context, channel, eventId)
        return content
    }

    @Synchronized
    fun resetManualLastRead(
        context: Context,
        lastDisplayedIndex: Int,
        nextPrefetchIndex: Int
    ): Boolean {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val currentLastDisplayed = readLongCompat(
            prefs,
            Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX,
            -1L
        )
        val currentPrefetch = readLongCompat(
            prefs,
            Constants.PrefKeys.CONTENT_INDEX_QURAN,
            -1L
        )
        if (currentLastDisplayed == lastDisplayedIndex.toLong() &&
            currentPrefetch == nextPrefetchIndex.toLong()
        ) {
            Log.d(
                TAG,
                "Manual last-read reset skipped (no cursor change): last=$lastDisplayedIndex next=$nextPrefetchIndex"
            )
            return true
        }

        val success = prefs.edit()
            .putLong(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, lastDisplayedIndex.toLong())
            .putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextPrefetchIndex.toLong())
            .remove(Constants.PrefKeys.SCHEDULED_CONTENT)
            .remove(eventKey(CHANNEL_OVERLAY_RENDERED))
            .remove(eventKey(CHANNEL_NOTIFICATION_POSTED))
            .remove(contentKey(CHANNEL_OVERLAY_RENDERED))
            .remove(contentKey(CHANNEL_NOTIFICATION_POSTED))
            .commit()

        if (!success) {
            Log.w(TAG, "Manual last-read reset failed to commit")
            return false
        }

        try {
            context.sendBroadcast(
                Intent("com.ahmed.app.LAST_READ_UPDATED").setPackage(context.packageName)
            )
        } catch (e: Exception) {
            Log.w(TAG, "Failed to broadcast LAST_READ_UPDATED after manual reset", e)
        }

        try {
            context.sendBroadcast(
                Intent(HesnMonitorService.ACTION_QURAN_POSITION_MANUALLY_SET).apply {
                    setPackage(context.packageName)
                    putExtra("last_displayed_index", lastDisplayedIndex)
                    putExtra("prefetch_index", nextPrefetchIndex)
                }
            )
        } catch (e: Exception) {
            Log.w(TAG, "Failed to broadcast manual Quran position update", e)
        }

        requestFlutterRefill(
            context = context,
            channel = "manual_last_read",
            eventId = newEventId("manual_last_read")
        )
        return true
    }

    private fun readLongCompat(prefs: SharedPreferences, key: String, defaultValue: Long): Long {
        return try {
            prefs.getLong(key, defaultValue)
        } catch (_: ClassCastException) {
            try {
                prefs.getInt(key, defaultValue.toInt()).toLong()
            } catch (_: ClassCastException) {
                defaultValue
            }
        }
    }

    private fun isSupportedChannel(channel: String): Boolean {
        return channel == CHANNEL_OVERLAY_RENDERED || channel == CHANNEL_NOTIFICATION_POSTED
    }

    private fun isDuplicateEvent(
        prefs: SharedPreferences,
        channel: String,
        eventId: String
    ): Boolean {
        if (eventId.isBlank()) return false
        val lastEventId = prefs.getString(eventKey(channel), null)
        return lastEventId == eventId
    }

    private fun applyProgressAdvance(context: Context, content: ContentWithMetadata) {
        when (content.contentType.lowercase()) {
            "quran" -> {
                if (content.lastSurahId > 0 && content.lastAyahNum > 0) {
                    ContentManager.advanceQuranIndexAfterDisplay(
                        context,
                        content.lastSurahId,
                        content.lastAyahNum
                    )
                } else {
                    ContentManager.advanceQuranIndexAfterDisplay(context)
                }
            }
            "hisn", "supplication", "adhkar" -> {
                ContentManager.advanceHisnIndexAfterDisplay(context)
            }
            else -> {
                Log.w(TAG, "Unknown content type for advance: ${content.contentType}")
            }
        }
    }

    private fun persistConsumption(
        prefs: SharedPreferences,
        channel: String,
        eventId: String,
        content: ContentWithMetadata
    ) {
        prefs.edit()
            .putString(eventKey(channel), eventId)
            .putString(contentKey(channel), contentToJson(content).toString())
            .apply()
    }

    private fun loadLastConsumedContent(
        prefs: SharedPreferences,
        channel: String
    ): ContentWithMetadata? {
        val raw = prefs.getString(contentKey(channel), null) ?: return null
        return try {
            val json = JSONObject(raw)
            ContentWithMetadata(
                arabicText = json.optString("arabicText", ""),
                reference = json.optString("reference", ""),
                contentType = json.optString("contentType", "hisn"),
                surahId = json.optInt("surahId", 0),
                ayahNum = json.optInt("ayahNum", 0),
                lastSurahId = json.optInt("lastSurahId", 0),
                lastAyahNum = json.optInt("lastAyahNum", 0),
                categoryName = json.optString("categoryName", ""),
                categoryId = json.optInt("categoryId", 0),
                adhkarId = json.optInt("adhkarId", 0),
                repeatCount = json.optInt("repeatCount", 1),
                currentCount = json.optInt("currentCount", 0)
            )
        } catch (e: Exception) {
            Log.w(TAG, "Failed to decode cached content for channel=$channel", e)
            null
        }
    }

    private fun contentToJson(content: ContentWithMetadata): JSONObject {
        return JSONObject()
            .put("arabicText", content.arabicText)
            .put("reference", content.reference)
            .put("contentType", content.contentType)
            .put("surahId", content.surahId)
            .put("ayahNum", content.ayahNum)
            .put("lastSurahId", content.lastSurahId)
            .put("lastAyahNum", content.lastAyahNum)
            .put("categoryName", content.categoryName)
            .put("categoryId", content.categoryId)
            .put("adhkarId", content.adhkarId)
            .put("repeatCount", content.repeatCount)
            .put("currentCount", content.currentCount)
    }

    private fun requestFlutterRefill(context: Context, channel: String, eventId: String) {
        try {
            context.sendBroadcast(
                Intent(ACTION_REQUEST_FLUTTER_REFILL).apply {
                    setPackage(context.packageName)
                    putExtra("channel", channel)
                    putExtra("eventId", eventId)
                }
            )
        } catch (e: Exception) {
            Log.w(TAG, "Failed to request Flutter refill", e)
        }
    }

    private fun eventKey(channel: String): String = "$KEY_EVENT_ID_PREFIX$channel"
    private fun contentKey(channel: String): String = "$KEY_LAST_CONTENT_PREFIX$channel"
}
