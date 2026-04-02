package com.ahmed.hisn

import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import java.io.Serializable
import java.util.Random
import org.json.JSONObject
import java.util.Locale

/**
 * Data class to hold content with metadata for navigation.
 * Implements Serializable so it can be passed via Intent.
 */
data class ContentWithMetadata(
    val arabicText: String,
    val reference: String,
    val contentType: String, // "quran" or "hisn"
    val surahId: Int = 0,
    val ayahNum: Int = 0,
    val lastSurahId: Int = 0,  // For Quran chunks: last ayah in chunk (so overlay can advance index on display)
    val lastAyahNum: Int = 0,
    val categoryName: String = "",
    val categoryId: Int = 0, // [NEW] For time-based validation
    val adhkarId: Int = 0,  // Specific adhkar item ID for precise navigation
    val repeatCount: Int = 1,
    val currentCount: Int = 0
) : Serializable

object ContentManager {
    private const val TAG = "ContentManager"
    
    private data class QuranChunkWindow(
        val arabicText: String,
        val firstSura: Int,
        val firstAya: Int,
        val lastSura: Int,
        val lastAya: Int,
        val targetSura: Int,
        val targetAya: Int,
        val chunkValue: Int
    )
    
    /**
     * Helper to convert digits to Arabic numerals
     */
    fun toArabicDigits(num: Int): String {
        return num.toString().map { 
            when(it) {
                '0' -> '٠'; '1' -> '١'; '2' -> '٢'; '3' -> '٣'; '4' -> '٤';
                '5' -> '٥'; '6' -> '٦'; '7' -> '٧'; '8' -> '٨'; '9' -> '٩';
                else -> it
            }
        }.joinToString("")
    }

    private fun safeOffset(index: Int, total: Int): Int {
        if (total <= 0) return 0
        val mod = index % total
        return if (mod < 0) mod + total else mod
    }

    private data class ContentTypePreference(val quranEnabled: Boolean, val adhkarEnabled: Boolean)

    /**
     * Read the user's content type preference from SharedPreferences.
     * Flutter writes flutter.content_enabled_quran and flutter.content_enabled_adhkar
     * as booleans. Default is Quran only (quran=true, adhkar=false).
     */
    private fun getContentTypePreference(prefs: SharedPreferences): ContentTypePreference {
        val quranEnabled = try {
            prefs.getBoolean(Constants.PrefKeys.CONTENT_ENABLED_QURAN, true)
        } catch (_: Exception) { true }
        val adhkarEnabled = try {
            prefs.getBoolean(Constants.PrefKeys.CONTENT_ENABLED_ADHKAR, false)
        } catch (_: Exception) { false }
        return ContentTypePreference(quranEnabled, adhkarEnabled)
    }

    /**
     * Loads a contiguous Quran chunk around [index] where chunk value stays equal.
     * Chunk values are not globally unique in this DB, so querying by chunk value
     * alone can return unrelated verses.
     */
    private fun loadQuranChunkWindowByIndex(
        db: SQLiteDatabase,
        index: Int,
        totalVerses: Int
    ): QuranChunkWindow? {
        val offset = safeOffset(index, totalVerses)
        val tableName = "`ALL`"

        val anchorCursor = db.rawQuery(
            "SELECT id, SURA_num, AYA_num, chunks FROM $tableName ORDER BY id ASC LIMIT 1 OFFSET ?",
            arrayOf(offset.toString())
        )

        var anchorId = 0
        var targetSura = 1
        var targetAya = 1
        var chunkValue = 1
        if (anchorCursor.moveToFirst()) {
            anchorId = anchorCursor.getInt(0)
            targetSura = anchorCursor.getInt(1)
            targetAya = anchorCursor.getInt(2)
            chunkValue = anchorCursor.getInt(3)
        }
        anchorCursor.close()
        if (anchorId <= 0) return null

        val prevDifferentCursor = db.rawQuery(
            "SELECT MAX(id) FROM $tableName WHERE id < ? AND chunks != ?",
            arrayOf(anchorId.toString(), chunkValue.toString())
        )
        var prevDifferentId: Int? = null
        if (prevDifferentCursor.moveToFirst() && !prevDifferentCursor.isNull(0)) {
            prevDifferentId = prevDifferentCursor.getInt(0)
        }
        prevDifferentCursor.close()

        val nextDifferentCursor = db.rawQuery(
            "SELECT MIN(id) FROM $tableName WHERE id > ? AND chunks != ?",
            arrayOf(anchorId.toString(), chunkValue.toString())
        )
        var nextDifferentId: Int? = null
        if (nextDifferentCursor.moveToFirst() && !nextDifferentCursor.isNull(0)) {
            nextDifferentId = nextDifferentCursor.getInt(0)
        }
        nextDifferentCursor.close()

        val maxIdCursor = db.rawQuery("SELECT MAX(id) FROM $tableName", null)
        var maxId = anchorId
        if (maxIdCursor.moveToFirst() && !maxIdCursor.isNull(0)) {
            maxId = maxIdCursor.getInt(0)
        }
        maxIdCursor.close()

        val startId = (prevDifferentId ?: 0) + 1
        val endId = (nextDifferentId ?: (maxId + 1)) - 1
        if (startId > endId) return null

        val contentCursor = db.rawQuery(
            "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE id BETWEEN ? AND ? ORDER BY id ASC",
            arrayOf(startId.toString(), endId.toString())
        )

        val sb = StringBuilder()
        var firstSura = 0
        var firstAya = 0
        var lastSura = 0
        var lastAya = 0
        var hasContent = false

        while (contentCursor.moveToNext()) {
            val rowSura = contentCursor.getInt(0)
            val rowAya = contentCursor.getInt(1)
            if (!hasContent) {
                firstSura = rowSura
                firstAya = rowAya
            }
            lastSura = rowSura
            lastAya = rowAya

            val textRaw = contentCursor.getString(2)
            val text = textRaw.replace(Regex("[\\s\\uFD3F\\uFD3E0-9\\u0660-\\u0669\\(\\)\\[\\]]+$"), "")
            val numStr = toArabicDigits(rowAya)
            sb.append(text).append(" \uFD3F$numStr\uFD3E ")
            hasContent = true
        }
        contentCursor.close()

        if (!hasContent) return null

        return QuranChunkWindow(
            arabicText = sb.toString().trim(),
            firstSura = firstSura,
            firstAya = firstAya,
            lastSura = lastSura,
            lastAya = lastAya,
            targetSura = targetSura,
            targetAya = targetAya,
            chunkValue = chunkValue
        )
    }

    /**
     * Helper to get localized context based on app settings
     */
    fun getLocalizedContext(context: Context): Context {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val langCode = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") ?: "ar"
        val locale = Locale(langCode)
        Locale.setDefault(locale)
        
        val config = android.content.res.Configuration(context.resources.configuration)
        config.setLocale(locale)
        config.setLayoutDirection(locale)
        return context.createConfigurationContext(config)
    }

    /**
     * Get content from storage (DB) with metadata.
     * Use this method to load content.
     * 
     * Priority: Flutter-scheduled content (if available) > Native scheduling
     * This ensures Flutter is the single source of truth for content scheduling.
     *
     * @param consumeScheduledJson If true (default), removes scheduled_content pref after parsing.
     *   Overlay uses false so the payload stays until the user marks the chunk read.
     */
    fun getContentWithMetadata(
        context: Context,
        consumeScheduledJson: Boolean = true
    ): ContentWithMetadata {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        
        // Try to read Flutter-scheduled content first (single source of truth)
        val scheduledContentJson = prefs.getString(Constants.PrefKeys.SCHEDULED_CONTENT, null)
        if (scheduledContentJson != null && scheduledContentJson.isNotEmpty()) {
            try {
                val json = org.json.JSONObject(scheduledContentJson)
                // Flutter ContentItem uses "arabic" and "type"; support both naming conventions
                val arabicText = json.optString("arabic", "").ifEmpty { json.optString("arabicText", "") }
                val contentType = json.optString("type", "").ifEmpty { json.optString("contentType", "hisn") }
                val surahId = json.optInt("surahId", 0)
                val ayahNum = json.optInt("ayahNum", 0)
                // Extract endAyahNum which Flutter sends for chunks
                val endAyahNum = json.optInt("endAyahNum", 0)
                
                // If endAyahNum is provided, use it. Otherwise default to single verse (ayahNum)
                // This ensures OverlayService receives valid metadata > 0 to trigger index updates
                val lastAyahNum = if (endAyahNum > 0) endAyahNum else ayahNum
                val lastSurahId = surahId // Assuming chunks don't cross surahs for now

                val meta = ContentWithMetadata(
                    arabicText = arabicText.ifEmpty { "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ" },
                    reference = json.optString("reference", ""),
                    contentType = contentType,
                    surahId = surahId,
                    ayahNum = ayahNum,
                    lastSurahId = lastSurahId,
                    lastAyahNum = lastAyahNum,
                    categoryName = json.optString("category", "").ifEmpty { json.optString("categoryName", "") },
                    categoryId = json.optInt("categoryId", 0),
                    adhkarId = json.optInt("adhkarId", 0),
                    repeatCount = json.optInt("repeatCount", 1),
                    currentCount = json.optInt("currentCount", 0)
                )
                
                if (consumeScheduledJson) {
                    prefs.edit().remove(Constants.PrefKeys.SCHEDULED_CONTENT).apply()
                }
                
                Log.d(TAG, "Using Flutter-scheduled content: type=$contentType surahId=${meta.surahId} ayahNum=${meta.ayahNum}")
                return meta
            } catch (e: Exception) {
                Log.w(TAG, "Failed to parse Flutter-scheduled content, falling back to native", e)
            }
        }
        
        // Fallback to native scheduling if Flutter content not available
        Log.d(TAG, "No Flutter scheduled content, using native getContentFromDatabaseWithMetadata")
        return try {
            getContentFromDatabaseWithMetadata(context)
        } catch (e: Exception) {
            Log.e(TAG, "Error loading content from DB", e)
            ContentWithMetadata(
                arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
                reference = "In the name of Allah",
                contentType = "hisn"
            )
        }
    }

    /**
     * Read-only snapshot at current indices for notifications.
     * Uses same CONTENT_INDEX_QURAN as overlay and Flutter last-read (unified source of truth).
     * Does NOT advance or write any SharedPreferences indices.
     */
    fun getContentSnapshotForNotification(context: Context): ContentWithMetadata {
        return try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val pref = getContentTypePreference(prefs)
            Log.d(TAG, "🔍 getContentSnapshotForNotification: quranEnabled=${pref.quranEnabled} adhkarEnabled=${pref.adhkarEnabled}")

            if (pref.quranEnabled && pref.adhkarEnabled) {
                val useQuran = java.util.Random().nextBoolean()
                if (useQuran) {
                    val quran = getQuranContentReadOnly(context, prefs)
                    if (quran != null) {
                        Log.d(TAG, "   -> Result: quran (surah=${quran.surahId} ayah=${quran.ayahNum})")
                        return quran
                    }
                }
                val hisn = getHisnContentReadOnly(context, prefs)
                Log.d(TAG, "   -> Result: hisn (category=${hisn.categoryName})")
                return hisn
            }

            if (pref.quranEnabled) {
                val quran = getQuranContentReadOnly(context, prefs)
                if (quran != null) {
                    Log.d(TAG, "   -> Result: quran (preference) (surah=${quran.surahId} ayah=${quran.ayahNum})")
                    return quran
                }
                Log.d(TAG, "   -> Quran only but unavailable; falling back to hisn")
                val hisn = getHisnContentReadOnly(context, prefs)
                Log.d(TAG, "   -> Result: hisn (fallback) (category=${hisn.categoryName})")
                return hisn
            }

            if (pref.adhkarEnabled) {
                val hisn = getHisnContentReadOnly(context, prefs)
                Log.d(TAG, "   -> Result: hisn (preference) (category=${hisn.categoryName})")
                return hisn
            }

            // Neither enabled (shouldn't happen); fall back to coin flip
            val useQuran = java.util.Random().nextBoolean()
            if (useQuran) {
                val quran = getQuranContentReadOnly(context, prefs)
                if (quran != null) return quran
            }
            getHisnContentReadOnly(context, prefs)
        } catch (e: Exception) {
            Log.e(TAG, "Error getting content snapshot", e)
            ContentWithMetadata(
                arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
                reference = "In the name of Allah",
                contentType = "hisn"
            )
        }
    }

    private fun getQuranContentReadOnly(context: Context, prefs: SharedPreferences): ContentWithMetadata? {
        val quranIndex = try {
            prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0L).toInt()
        } catch (e: Exception) {
            try { prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0) } catch (_: Exception) { 0 }
        }

        val quranDb = context.getDatabasePath("Quraan.sqlite") ?: return null
        if (!quranDb.exists()) return null

        val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
        try {
            val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
            var totalVerses = 0
            if (countCursor.moveToFirst()) totalVerses = countCursor.getInt(0)
            countCursor.close()
            if (totalVerses == 0) return null

            val chunk = loadQuranChunkWindowByIndex(db, quranIndex, totalVerses) ?: return null
            val nextOffset = safeOffset(quranIndex, totalVerses)
            Log.d(
                TAG,
                "getQuranContentReadOnly: prefetch=$quranIndex offset=$nextOffset anchor=${chunk.targetSura}:${chunk.targetAya} chunk=${chunk.chunkValue} range=${chunk.firstSura}:${chunk.firstAya}-${chunk.lastSura}:${chunk.lastAya}"
            )

            val ctx = getLocalizedContext(context)
            val surahName = SurahNames.getName(chunk.firstSura, true)
            val firstAyaStr = toArabicDigits(chunk.firstAya)
            val lastAyaStr = toArabicDigits(chunk.lastAya)
            val reference = if (chunk.firstSura == chunk.lastSura && chunk.firstAya == chunk.lastAya) {
                ctx.getString(R.string.quran_ref_surah_ayah, surahName, firstAyaStr)
            } else if (chunk.firstSura == chunk.lastSura) {
                ctx.getString(R.string.quran_ref_surah_range, surahName, firstAyaStr, lastAyaStr)
            } else {
                ctx.getString(R.string.quran_ref_surah_to_surah, surahName, firstAyaStr, SurahNames.getName(chunk.lastSura, true), lastAyaStr)
            }

            return ContentWithMetadata(
                arabicText = chunk.arabicText,
                reference = reference,
                contentType = "quran",
                surahId = chunk.firstSura,
                ayahNum = chunk.firstAya,
                lastSurahId = chunk.lastSura,
                lastAyahNum = chunk.lastAya
            )
        } finally {
            db.close()
        }
    }
    private fun getHisnContentReadOnly(context: Context, prefs: SharedPreferences): ContentWithMetadata {
        val hisnIndex = try {
            val loaded = prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_HISN, -1)
            if (loaded != -1) loaded else prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_HISN, 0L).toInt()
        } catch (e: Exception) {
            0
        }
        val hisnDb = context.getDatabasePath("hisnul_muslim.sqlite") ?: return fallbackHisn()
        if (!hisnDb.exists()) return fallbackHisn()
        val db = SQLiteDatabase.openDatabase(hisnDb.path, null, SQLiteDatabase.OPEN_READONLY)
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM adhkar", null)
        var total = 0
        if (countCursor.moveToFirst()) total = countCursor.getInt(0)
        countCursor.close()
        val safeIndex = if (total > 0) hisnIndex.rem(total).let { if (it < 0) it + total else it } else 0
        val cursor = db.rawQuery("SELECT arabic_text FROM adhkar LIMIT 1 OFFSET $safeIndex", null)
        var result = fallbackHisn()
        if (cursor.moveToFirst()) {
            val text = cursor.getString(0)
            if (!text.isNullOrEmpty()) {
                result = ContentWithMetadata(
                    arabicText = text,
                    reference = getLocalizedContext(context).getString(R.string.hisn_ul_muslim),
                    contentType = "hisn"
                )
            }
        }
        cursor.close()
        db.close()
        return result
    }

    private fun fallbackHisn(): ContentWithMetadata = ContentWithMetadata(
        arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
        reference = "حصن المسلم",
        contentType = "hisn"
    )

    /**
     * Advance the Quran content index by one verse (with wrap).
     * Call after displaying Quran in notification so overlay does not show the same ayah.
     */
    /**
     * Advance the Quran content index by one verse (with wrap).
     * Call after displaying Quran in notification so overlay does not show the same ayah.
     * Optionally accepts lastSura/lastAya to advance past a specific chunk.
     */
    fun advanceQuranIndexAfterDisplay(context: Context, lastSura: Int? = null, lastAya: Int? = null) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val quranIndex = try {
            prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0L).toInt()
        } catch (e: Exception) {
            try { prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0) } catch (_: Exception) { 0 }
        }
        val quranDb = context.getDatabasePath("Quraan.sqlite") ?: return
        if (!quranDb.exists()) return
        val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
        var totalVerses = 6236
        if (countCursor.moveToFirst()) totalVerses = countCursor.getInt(0)
        countCursor.close()
        
        var nextPrefetchIndex = 0
        var justShownIndex = quranIndex

        // If specific Last Sura/Ayah provided (from Notification), use that to resolve exact index
        if (lastSura != null && lastAya != null && lastSura > 0 && lastAya > 0) {
            try {
                // Find the row ID for this specific verse
                val rowCheckCursor = db.rawQuery(
                    "SELECT id FROM `ALL` WHERE SURA_num = ? AND AYA_num = ? LIMIT 1",
                    arrayOf(lastSura.toString(), lastAya.toString())
                )
                var rowId: Int? = null
                if (rowCheckCursor.moveToFirst()) {
                    rowId = rowCheckCursor.getInt(0)
                }
                rowCheckCursor.close()

                if (rowId != null) {
                    // Calculate index based on row count before this ID
                    val linearCursor = db.rawQuery(
                        "SELECT COUNT(*) FROM `ALL` WHERE id < ?",
                        arrayOf(rowId.toString())
                    )
                    if (linearCursor.moveToFirst()) {
                        justShownIndex = linearCursor.getLong(0).toInt()
                        nextPrefetchIndex = if (totalVerses > 0) (justShownIndex + 1) % totalVerses else 0
                        Log.d(TAG, "advanceQuranIndexAfterDisplay: Smart Advance from $lastSura:$lastAya -> Index $justShownIndex -> Next $nextPrefetchIndex")
                    }
                    linearCursor.close()
                } else {
                    Log.w(TAG, "advanceQuranIndexAfterDisplay: Could not find row for $lastSura:$lastAya, falling back")
                    nextPrefetchIndex = if (totalVerses > 0) (quranIndex + 1) % totalVerses else 0
                }
            } catch (e: Exception) {
                Log.e(TAG, "advanceQuranIndexAfterDisplay: Error during smart advance", e)
                nextPrefetchIndex = if (totalVerses > 0) (quranIndex + 1) % totalVerses else 0
            }
        } else {
            // Default fallback: just increment current index
            val current = quranIndex
            justShownIndex = current
            nextPrefetchIndex = if (totalVerses > 0) (current + 1) % totalVerses else 0
            Log.d(TAG, "advanceQuranIndexAfterDisplay: Standard Advance $current -> $nextPrefetchIndex")
        }
        
        db.close()
        
        prefs.edit()
            .putLong(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, justShownIndex.toLong())
            .putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextPrefetchIndex.toLong())
            .commit()  // Use commit() for synchronous write so Flutter can read immediately
            
         try {
            context.sendBroadcast(android.content.Intent("com.ahmed.app.LAST_READ_UPDATED"))
         } catch (e: Exception) {
            Log.e(TAG, "Failed to send LAST_READ_UPDATED after notification", e)
         }
    }

    /**
     * Advance the Hisn content index by one (with wrap).
     * Call after displaying Hisn in notification so overlay does not show the same adhkar.
     */
    fun advanceHisnIndexAfterDisplay(context: Context) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val hisnIndex = try {
            val loaded = prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_HISN, -1)
            if (loaded != -1) loaded else prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_HISN, 0L).toInt()
        } catch (e: Exception) {
            0
        }
        val hisnDb = context.getDatabasePath("hisnul_muslim.sqlite") ?: return
        if (!hisnDb.exists()) return
        val db = SQLiteDatabase.openDatabase(hisnDb.path, null, SQLiteDatabase.OPEN_READONLY)
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM adhkar", null)
        var total = 0
        if (countCursor.moveToFirst()) total = countCursor.getInt(0)
        countCursor.close()
        db.close()
        val nextIndex = if (total > 0) (hisnIndex + 1) % total else 0
        prefs.edit().putInt(Constants.PrefKeys.CONTENT_INDEX_HISN, nextIndex).apply()
        Log.d(TAG, "Advanced Hisn index after notification: $hisnIndex -> $nextIndex")
    }

    /**
     * Call when the overlay has actually DISPLAYED a Quran chunk.
     * Sets both CONTENT_INDEX_QURAN and QURAN_LAST_DISPLAYED_INDEX to the last ayah in the chunk (0-based position).
     * 0-based position = number of rows before this one when ordered by id (matches OFFSET n in Flutter).
     */
    fun onQuranChunkDisplayed(context: Context, lastSura: Int, lastAya: Int) {
        if (lastSura <= 0 || lastAya <= 0) return
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val quranDb = context.getDatabasePath("Quraan.sqlite") ?: return
        if (!quranDb.exists()) return
        val tableName = "`ALL`"
        try {
            val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
            // First verify the row exists
            val rowCheckCursor = db.rawQuery(
                "SELECT id FROM $tableName WHERE SURA_num = ? AND AYA_num = ? LIMIT 1",
                arrayOf(lastSura.toString(), lastAya.toString())
            )
            var rowId: Int? = null
            if (rowCheckCursor.moveToFirst()) {
                rowId = rowCheckCursor.getInt(0)
            }
            rowCheckCursor.close()
            
            if (rowId == null) {
                Log.e(TAG, "onQuranChunkDisplayed: Row Surah $lastSura:Ayah $lastAya NOT FOUND in database!")
                db.close()
                return
            }
            
            // 0-based index = count of rows before (lastSura, lastAya) in ORDER BY id = OFFSET that gives this row
            val countCursor = db.rawQuery(
                "SELECT COUNT(*) FROM $tableName WHERE id < ?",
                arrayOf(rowId.toString())
            )
            var lastDisplayedIndex = 0
            if (countCursor.moveToFirst()) {
                lastDisplayedIndex = countCursor.getLong(0).toInt()
            }
            countCursor.close()

            // Fetch total verses for wrap-around calculation
            val totalCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
            var totalVerses = 6236
            if (totalCursor.moveToFirst()) totalVerses = totalCursor.getInt(0)
            totalCursor.close()
            
            // VERIFY: Query the row at this index to ensure it matches (lastSura, lastAya)
            val verifyCursor = db.rawQuery(
                "SELECT SURA_num, AYA_num FROM $tableName ORDER BY id ASC LIMIT 1 OFFSET ?",
                arrayOf(lastDisplayedIndex.toString())
            )
            var verifiedSura = 0
            var verifiedAya = 0
            if (verifyCursor.moveToFirst()) {
                verifiedSura = verifyCursor.getInt(0)
                verifiedAya = verifyCursor.getInt(1)
            }
            verifyCursor.close()
            db.close()
            
            if (verifiedSura != lastSura || verifiedAya != lastAya) {
                Log.e(TAG, "MISMATCH: Stored index=$lastDisplayedIndex gives Surah $verifiedSura:Ayah $verifiedAya, but expected $lastSura:$lastAya!")
            }
            
            // The verse we just rendered is lastDisplayedIndex.
            // The NEXT prefetch should be lastDisplayedIndex + 1.
            val nextPrefetchIndex = if (totalVerses > 0) (lastDisplayedIndex + 1) % totalVerses else 0
            
            val editSuccess = prefs.edit()
                .putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextPrefetchIndex.toLong())
                .putLong(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, lastDisplayedIndex.toLong())
                .commit()
            Log.d(TAG, "📝 onQuranChunkDisplayed: JustShown=$lastDisplayedIndex -> NextPrefetch=$nextPrefetchIndex (verified: $verifiedSura:$verifiedAya, commit=$editSuccess)")
            Log.d(TAG, "   [DEBUG] Keys Updated: ${Constants.PrefKeys.CONTENT_INDEX_QURAN} and ${Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX}")
            try {
                context.sendBroadcast(android.content.Intent("com.ahmed.app.LAST_READ_UPDATED"))
            } catch (e: Exception) {
                Log.e(TAG, "Failed to send LAST_READ_UPDATED broadcast", e)
            }
        } catch (e: Exception) {
            Log.e(TAG, "onQuranChunkDisplayed failed", e)
        }
    }

    private fun getContentFromDatabaseWithMetadata(context: Context): ContentWithMetadata {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val pref = getContentTypePreference(prefs)
        val random = Random()

        if (pref.quranEnabled && pref.adhkarEnabled) {
            val useQuran = random.nextBoolean()
            if (useQuran) {
                val quranContent = fetchQuranContent(context, prefs)
                if (quranContent != null) return quranContent
                return fetchHisnContent(context, prefs)
            }
            val hisnContent = fetchHisnContent(context, prefs)
            return hisnContent
        }

        if (pref.quranEnabled) {
            val quranContent = fetchQuranContent(context, prefs)
            if (quranContent != null) return quranContent
            Log.d(TAG, "Quran only but no Quran available; falling back to Hisn")
            return fetchHisnContent(context, prefs)
        }

        if (pref.adhkarEnabled) {
            return try {
                fetchHisnContent(context, prefs)
            } catch (e: Exception) {
                Log.d(TAG, "Adhkar only but Hisn failed; falling back to Quran")
                fetchQuranContent(context, prefs)
                    ?: ContentWithMetadata(
                        arabicText = "\u0628\u0650\u0633\u0652\u0645\u0650 \u0627\u0644\u0644\u0651\u064E\u0647\u0650 \u0627\u0644\u0631\u0651\u064E\u062D\u0652\u0645\u064E\u0670\u0646\u0650 \u0627\u0644\u0631\u0651\u064E\u062D\u0650\u064A\u0645\u0650",
                        reference = "In the name of Allah",
                        contentType = "hisn"
                    )
            }
        }

        // Neither enabled (shouldn't happen); fall back to coin flip
        val useQuran = random.nextBoolean()
        if (useQuran) {
            val quranContent = fetchQuranContent(context, prefs)
            if (quranContent != null) return quranContent
        }
        return fetchHisnContent(context, prefs)
    }

    private fun fetchHisnContent(context: Context, prefs: SharedPreferences): ContentWithMetadata {
         val hisnIndex = try {
            val loaded = prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_HISN, -1)
            if (loaded != -1) loaded else prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_HISN, 0L).toInt()
        } catch (e: Exception) {
            0
        }
         
         val hisnDb = context.getDatabasePath("hisnul_muslim.sqlite")
         if (hisnDb.exists()) {
             try {
                 val db = SQLiteDatabase.openDatabase(hisnDb.path, null, SQLiteDatabase.OPEN_READONLY)
                 val tableName = "adhkar"

                 val countCursor = db.rawQuery("SELECT COUNT(*) FROM $tableName", null)
                 var totalSupplications = 0
                 if (countCursor.moveToFirst()) {
                     totalSupplications = countCursor.getInt(0)
                 }
                 countCursor.close()

                 if (totalSupplications > 0) {
                  // Get Prayer Times
                  val pFajr = prefs.getLong(Constants.PrayerKeys.FAJR, 0L)
                  val pDhuhr = prefs.getLong(Constants.PrayerKeys.DHUHR, 0L)
                  val pAsr = prefs.getLong(Constants.PrayerKeys.ASR, 0L)
                  val pMaghrib = prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L)
                  val now = System.currentTimeMillis()
                  
                  val isMorning = pFajr > 0 && pDhuhr > 0 && now >= pFajr && now < pDhuhr
                  val isEvening = pAsr > 0 && pMaghrib > 0 && now >= pAsr && now < pMaghrib
                  val isOffSeason = !isMorning && !isEvening

                  // [NEW] Off-Season Priority: Try Favorites First
                  if (isOffSeason) {
                      try {
                          // Check if favorites table exists
                          val tableCheck = db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name='user_favorites'", null)
                          val hasFavoritesTable = tableCheck.count > 0
                          tableCheck.close()
                          
                          if (hasFavoritesTable) {
                              // Get Favorites Index
                              val favIndex = try {
                                  val loaded = prefs.getInt(Constants.PrefKeys.FAVORITES_CONTENT_INDEX, -1)
                                  if (loaded != -1) loaded else prefs.getLong(Constants.PrefKeys.FAVORITES_CONTENT_INDEX, 0L).toInt()
                              } catch (e: Exception) {
                                  0
                              }
                              
                              // Count Favorites
                              val countCursor = db.rawQuery("SELECT COUNT(*) FROM user_favorites", null)
                              var totalFavs = 0
                              if (countCursor.moveToFirst()) totalFavs = countCursor.getInt(0)
                              countCursor.close()
                              
                              if (totalFavs > 0) {
                                  val safeFavIndex = favIndex % totalFavs
                                  
                                  val favQuery = """
                                      SELECT a.id, a.arabic_text, a.category_id, c.name_ar 
                                      FROM adhkar a 
                                      JOIN user_favorites f ON a.id = f.adhkar_id
                                      LEFT JOIN categories c ON a.category_id = c.id 
                                      ORDER BY f.added_date DESC 
                                      LIMIT 1 OFFSET $safeFavIndex
                                  """
                                  val cursor = db.rawQuery(favQuery, null)
                                  
                                  if (cursor.moveToFirst()) {
                                      // Found a Favorite!
                                      val idIdx = cursor.getColumnIndex("id")
                                      val textIdx = cursor.getColumnIndex("arabic_text")
                                      val catIdIdx = cursor.getColumnIndex("category_id")
                                      val categoryIdx = cursor.getColumnIndex("name_ar")
                                      
                                      val adhkarId = if (idIdx != -1) cursor.getInt(idIdx) else 0
                                      val text = if (textIdx != -1) cursor.getString(textIdx) else ""
                                      val categoryId = if (catIdIdx != -1) cursor.getInt(catIdIdx) else 0 
                                      
                                      val category = if (categoryIdx != -1) cursor.getString(categoryIdx) ?: "أذكار" else "أذكار"
                                      cursor.close()
                                      
                                      if (text.isNotEmpty()) {
                                          prefs.edit().putInt(Constants.PrefKeys.FAVORITES_CONTENT_INDEX, (favIndex + 1)).apply()
                                          
                                          // Load current count...
                                          var currentCount = 0
                                          try {
                                              val countersJson = prefs.getString(Constants.PrefKeys.ADHKAR_COUNTERS_JSON, "{}") ?: "{}"
                                              val countersMap = JSONObject(countersJson)
                                              val key = "adhkar_${adhkarId}"
                                              currentCount = countersMap.optInt(key, 0)
                                          } catch (e: Exception) {
                                              Log.e(TAG, "Error loading adhkar counters", e)
                                          }
                                          
                                          db.close()
                                          return ContentWithMetadata(
                                              arabicText = text,
                                              reference = getLocalizedContext(context).getString(R.string.hisn_ul_muslim),
                                              contentType = "hisn",
                                              categoryName = category,
                                              categoryId = categoryId,
                                              adhkarId = adhkarId,
                                              repeatCount = 1, // Default for favorites if not fetched
                                              currentCount = currentCount
                                          )
                                      }
                                  }
                                  if (!cursor.isClosed) cursor.close()
                              }
                          }
                      } catch (e: Exception) {
                          Log.e(TAG, "Error fetching favorites", e)
                      }
                  }

                  // Smart Sequential Loop: Try up to 50 times to find valid content
                  val maxAttempts = 50
                  var attempts = 0
                  var foundValid = false
                  var currentOffset = hisnIndex
                  
                  while (attempts < maxAttempts && !foundValid) {
                      val safeIndex = currentOffset % totalSupplications
                      
                      // Fetch candidate
                      val query = """
                         SELECT a.id, a.arabic_text, a.category_id, c.name_ar, a.repetitions 
                         FROM adhkar a 
                         LEFT JOIN categories c ON a.category_id = c.id 
                         LIMIT 1 OFFSET $safeIndex
                     """
                      val cursor = db.rawQuery(query, null)
                      
                      if (cursor.moveToFirst()) {
                          val catIdIdx = cursor.getColumnIndex("category_id")
                          val categoryId = if (catIdIdx != -1) cursor.getInt(catIdIdx) else 0
                          
                          // CHECK VALIDITY
                          var isValid = true
                          
                          // Morning (1): Fajr - Dhuhr
                          if (categoryId == 1) {
                              if (pFajr == 0L || pDhuhr == 0L || now < pFajr || now >= pDhuhr) {
                                  isValid = false
                              }
                          }
                          // Evening (2): Asr - Maghrib
                          else if (categoryId == 2) {
                              if (pAsr == 0L || pMaghrib == 0L || now < pAsr || now >= pMaghrib) {
                                  isValid = false
                              }
                          }
                          
                          if (isValid) {
                              foundValid = true
                              val idIdx = cursor.getColumnIndex("id")
                              val textIdx = cursor.getColumnIndex("arabic_text")
                              val categoryIdx = cursor.getColumnIndex("name_ar")
                              
                              val adhkarId = if (idIdx != -1) cursor.getInt(idIdx) else 0
                              val text = if (textIdx != -1) cursor.getString(textIdx) else ""
                              
                              val repeatIdx = cursor.getColumnIndex("repetitions")
                              var repeatCount = if (repeatIdx != -1) cursor.getInt(repeatIdx) else 1
                              if (repeatCount < 1) repeatCount = 1

                              val category = if (categoryIdx != -1) cursor.getString(categoryIdx) ?: "أذكار" else "أذكار"
                              
                              cursor.close()
                              
                              if (text.isNotEmpty()) {
                                  // Do not mutate hisn cursor here.
                                  // Progression is advanced once by ContentProgressCoordinator after display.
                                  var currentCount = 0
                                  try {
                                      val countersJson = prefs.getString(Constants.PrefKeys.ADHKAR_COUNTERS_JSON, "{}") ?: "{}"
                                      val countersMap = JSONObject(countersJson)
                                      val key = "adhkar_${adhkarId}"
                                      currentCount = countersMap.optInt(key, 0)
                                  } catch (e: Exception) {
                                      Log.e(TAG, "Error loading adhkar counters", e)
                                  }

                                  db.close()
                                  return ContentWithMetadata(
                                      arabicText = text,
                                      reference = getLocalizedContext(context).getString(R.string.hisn_ul_muslim),
                                      contentType = "hisn",
                                      categoryName = category,
                                      categoryId = categoryId,
                                      adhkarId = adhkarId,
                                      repeatCount = repeatCount,
                                      currentCount = currentCount
                                  )
                              }
                          } else {
                             Log.d(TAG, "Skipping invalid adhkar: CatId=$categoryId at offset $safeIndex")
                          }
                      }
                      if (!cursor.isClosed) cursor.close()
                      
                      if (!foundValid) {
                         attempts++
                         currentOffset++
                      }
                  }
                  
                  // Fallback: If loop failed, switch to Quran!
                  // This ensures we don't show invalid Adhkar, but show valid Quran instead.
                  if (!foundValid) {
                      Log.w(TAG, "Could not find valid adhkar in $maxAttempts attempts. Switching to Quran.")
                      val quranContent = fetchQuranContent(context, prefs)
                      if (quranContent != null) {
                          db.close()
                          return quranContent
                      }
                      
                      // If even Quran fails (e.g. DB missing), LAST RESORT: Unsafe Adhkar Fallback
                      Log.e(TAG, "Quran fallback failed too. Using last resort Adhkar.")
                      
                      val safeIndex = hisnIndex % totalSupplications
                      val query = """
                         SELECT a.id, a.arabic_text, a.category_id, c.name_ar, a.repetitions 
                         FROM adhkar a 
                         LEFT JOIN categories c ON a.category_id = c.id 
                         LIMIT 1 OFFSET $safeIndex
                     """
                     val cursor = db.rawQuery(query, null)
                     if (cursor.moveToFirst()) {
                          val idIdx = cursor.getColumnIndex("id")
                          val textIdx = cursor.getColumnIndex("arabic_text")
                          val catIdIdx = cursor.getColumnIndex("category_id")
                          val categoryIdx = cursor.getColumnIndex("name_ar")
                          
                          val adhkarId = if (idIdx != -1) cursor.getInt(idIdx) else 0
                          val text = if (textIdx != -1) cursor.getString(textIdx) else ""
                          val categoryId = if (catIdIdx != -1) cursor.getInt(catIdIdx) else 0
                          
                          val repeatIdx = cursor.getColumnIndex("repetitions")
                          var repeatCount = if (repeatIdx != -1) cursor.getInt(repeatIdx) else 1
                          if (repeatCount < 1) repeatCount = 1

                          val category = if (categoryIdx != -1) cursor.getString(categoryIdx) ?: "أذكار" else "أذكار"
                          cursor.close()
                          
                          if (text.isNotEmpty()) {
                              // Do not mutate hisn cursor here.
                              // Progression is advanced once by ContentProgressCoordinator after display.
                              var currentCount = 0
                              try {
                                  val countersJson = prefs.getString(Constants.PrefKeys.ADHKAR_COUNTERS_JSON, "{}") ?: "{}"
                                  val countersMap = JSONObject(countersJson)
                                  val key = "adhkar_${adhkarId}"
                                  currentCount = countersMap.optInt(key, 0)
                              } catch (e: Exception) {
                                  Log.e(TAG, "Error loading adhkar counters", e)
                              }
                              
                              db.close()
                              return ContentWithMetadata(
                                  arabicText = text,
                                  reference = getLocalizedContext(context).getString(R.string.hisn_ul_muslim),
                                  contentType = "hisn",
                                  categoryName = category,
                                  categoryId = categoryId,
                                  adhkarId = adhkarId,
                                  repeatCount = repeatCount,
                                  currentCount = currentCount
                              )
                          }
                     }
                     if (!cursor.isClosed) cursor.close()
                  }
                  
                  db.close()
                 }
                 db.close()
             } catch (e: Exception) {
                 Log.e(TAG, "Error reading hisnul_muslim.sqlite", e)
             }
         }
         
         return ContentWithMetadata(
             arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
             reference = "In the name of Allah",
             contentType = "hisn"
         )
    }

    private fun fetchQuranContent(context: Context, prefs: SharedPreferences): ContentWithMetadata? {
        val quranIndex = try {
            prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0L).toInt()
        } catch (e: Exception) {
            try { prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0) } catch (_: Exception) { 0 }
        }

        val quranDb = context.getDatabasePath("Quraan.sqlite")
        if (!quranDb.exists()) return null

        try {
            val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
            try {
                var totalAyahs = 6236
                val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
                if (countCursor.moveToFirst()) {
                    totalAyahs = countCursor.getInt(0)
                }
                countCursor.close()

                if (totalAyahs <= 0) return null

                val chunk = loadQuranChunkWindowByIndex(db, quranIndex, totalAyahs) ?: return null
                val nextAyahOffset = safeOffset(quranIndex, totalAyahs)
                Log.d(
                    TAG,
                    "Quran fetch: prefetch=$quranIndex offset=$nextAyahOffset anchor=${chunk.targetSura}:${chunk.targetAya} chunk=${chunk.chunkValue} range=${chunk.firstSura}:${chunk.firstAya}-${chunk.lastSura}:${chunk.lastAya}"
                )

                val appLang = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") ?: "ar"
                val isArabic = appLang == "ar"
                val surahName = SurahNames.getName(chunk.firstSura, isArabic)

                val refText = if (chunk.firstSura == chunk.lastSura) {
                    val firstAyaStr = toArabicDigits(chunk.firstAya)
                    val lastAyaStr = toArabicDigits(chunk.lastAya)
                    if (chunk.firstAya == chunk.lastAya) {
                        "$surahName $firstAyaStr"
                    } else {
                        "$surahName $firstAyaStr-$lastAyaStr"
                    }
                } else {
                    val lastSurahName = SurahNames.getName(chunk.lastSura, isArabic)
                    val firstAyaStr = toArabicDigits(chunk.firstAya)
                    val lastAyaStr = toArabicDigits(chunk.lastAya)
                    "$surahName $firstAyaStr - $lastSurahName $lastAyaStr"
                }

                return ContentWithMetadata(
                    arabicText = chunk.arabicText,
                    reference = refText,
                    contentType = "quran",
                    surahId = chunk.firstSura,
                    ayahNum = chunk.firstAya,
                    lastSurahId = chunk.lastSura,
                    lastAyahNum = chunk.lastAya
                )
            } finally {
                db.close()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error querying Quran DB", e)
        }
        return null
    }

}
