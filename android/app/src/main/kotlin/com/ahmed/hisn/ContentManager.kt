package com.ahmed.hisn

import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import java.io.Serializable
import java.util.Random
import org.json.JSONArray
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
    private data class QuranChunkData(
        val s1: Int, val a1: Int,
        val s2: Int, val a2: Int,
        val i1: Int, val i2: Int,
        val text: String
    )

    // Lazy-loaded in-memory Quran index (replaces runtime Quraan.sqlite access).
    // Loaded once from flutter_assets/assets/content/quran_content_index.json.
    private object QuranIndex {
        private const val ASSET_PATH = "flutter_assets/assets/content/quran_content_index.json"
        private const val FALLBACK_TOTAL = 6236

        // [surah, ayah, page, chunkIdx] per verse; index = linearIndex (= DB id - 1)
        @Volatile private var verses: Array<IntArray>? = null
        @Volatile private var chunks: Array<QuranChunkData>? = null
        // (surah * 10000 + ayah) -> linearIndex
        @Volatile private var verseKeyToIndex: HashMap<Int, Int>? = null

        @Synchronized
        fun ensureLoaded(context: Context) {
            if (verses != null) return
            try {
                val json = context.assets.open(ASSET_PATH).bufferedReader().use { it.readText() }
                val root = JSONObject(json)
                val vArr = root.getJSONArray("verses")
                val cArr = root.getJSONArray("chunks")

                val vs = Array(vArr.length()) { i ->
                    val v = vArr.getJSONArray(i)
                    intArrayOf(v.getInt(0), v.getInt(1), v.getInt(2), v.getInt(3))
                }
                val cs = Array(cArr.length()) { i ->
                    val c = cArr.getJSONObject(i)
                    QuranChunkData(
                        s1 = c.getInt("s1"), a1 = c.getInt("a1"),
                        s2 = c.getInt("s2"), a2 = c.getInt("a2"),
                        i1 = c.getInt("i1"), i2 = c.getInt("i2"),
                        text = c.getString("t")
                    )
                }
                val keyMap = HashMap<Int, Int>(vs.size * 2)
                for (i in vs.indices) keyMap[vs[i][0] * 10000 + vs[i][1]] = i

                chunks = cs
                verseKeyToIndex = keyMap
                verses = vs // set last so other threads see consistent state
                Log.d("QuranIndex", "Loaded ${vs.size} verses, ${cs.size} chunks")
            } catch (e: Exception) {
                Log.e("QuranIndex", "Failed to load index", e)
            }
        }

        fun totalVerses(): Int = verses?.size ?: FALLBACK_TOTAL

        fun getChunkByLinearIndex(linearIndex: Int): QuranChunkData? {
            val vs = verses ?: return null
            val cs = chunks ?: return null
            val safe = if (vs.isEmpty()) return null
                       else ((linearIndex % vs.size) + vs.size) % vs.size
            val chunkIdx = vs[safe][3]
            return if (chunkIdx in cs.indices) cs[chunkIdx] else null
        }

        fun getLinearIndex(surah: Int, ayah: Int): Int =
            verseKeyToIndex?.get(surah * 10000 + ayah) ?: -1
    }

    /** Public: resolve (surah, ayah) → 0-based linear index, or null if not found. */
    fun resolveQuranLinearIndex(context: Context, surah: Int, ayah: Int): Int? {
        if (surah <= 0 || ayah <= 0) return null
        QuranIndex.ensureLoaded(context)
        val idx = QuranIndex.getLinearIndex(surah, ayah)
        return if (idx >= 0) idx else null
    }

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

        QuranIndex.ensureLoaded(context)
        val chunk = QuranIndex.getChunkByLinearIndex(quranIndex) ?: return null
        Log.d(TAG, "getQuranContentReadOnly: prefetch=$quranIndex ${chunk.s1}:${chunk.a1}-${chunk.s2}:${chunk.a2}")

        val ctx = getLocalizedContext(context)
        val surahName = SurahNames.getName(chunk.s1, true)
        val firstAyaStr = toArabicDigits(chunk.a1)
        val lastAyaStr = toArabicDigits(chunk.a2)
        val reference = if (chunk.s1 == chunk.s2 && chunk.a1 == chunk.a2) {
            ctx.getString(R.string.quran_ref_surah_ayah, surahName, firstAyaStr)
        } else if (chunk.s1 == chunk.s2) {
            ctx.getString(R.string.quran_ref_surah_range, surahName, firstAyaStr, lastAyaStr)
        } else {
            ctx.getString(R.string.quran_ref_surah_to_surah, surahName, firstAyaStr, SurahNames.getName(chunk.s2, true), lastAyaStr)
        }

        return ContentWithMetadata(
            arabicText = chunk.text,
            reference = reference,
            contentType = "quran",
            surahId = chunk.s1,
            ayahNum = chunk.a1,
            lastSurahId = chunk.s2,
            lastAyahNum = chunk.a2
        )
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

        QuranIndex.ensureLoaded(context)
        val totalVerses = QuranIndex.totalVerses()

        var justShownIndex = quranIndex
        var nextPrefetchIndex: Int

        if (lastSura != null && lastAya != null && lastSura > 0 && lastAya > 0) {
            val idx = QuranIndex.getLinearIndex(lastSura, lastAya)
            if (idx >= 0) {
                justShownIndex = idx
                nextPrefetchIndex = if (totalVerses > 0) (idx + 1) % totalVerses else 0
                Log.d(TAG, "advanceQuranIndexAfterDisplay: Smart Advance $lastSura:$lastAya -> idx=$idx -> next=$nextPrefetchIndex")
            } else {
                Log.w(TAG, "advanceQuranIndexAfterDisplay: $lastSura:$lastAya not found, incrementing")
                nextPrefetchIndex = if (totalVerses > 0) (quranIndex + 1) % totalVerses else 0
            }
        } else {
            nextPrefetchIndex = if (totalVerses > 0) (quranIndex + 1) % totalVerses else 0
            Log.d(TAG, "advanceQuranIndexAfterDisplay: Standard Advance $quranIndex -> $nextPrefetchIndex")
        }

        prefs.edit()
            .putInt(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, justShownIndex)
            .putInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextPrefetchIndex)
            .commit()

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
        try {
            QuranIndex.ensureLoaded(context)
            val totalVerses = QuranIndex.totalVerses()
            val lastDisplayedIndex = QuranIndex.getLinearIndex(lastSura, lastAya)
            if (lastDisplayedIndex < 0) {
                Log.e(TAG, "onQuranChunkDisplayed: $lastSura:$lastAya not found in index!")
                return
            }
            val nextPrefetchIndex = if (totalVerses > 0) (lastDisplayedIndex + 1) % totalVerses else 0
            val editSuccess = prefs.edit()
                .putInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextPrefetchIndex)
                .putInt(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, lastDisplayedIndex)
                .commit()
            Log.d(TAG, "📝 onQuranChunkDisplayed: JustShown=$lastDisplayedIndex -> NextPrefetch=$nextPrefetchIndex (commit=$editSuccess)")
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

        return try {
            QuranIndex.ensureLoaded(context)
            val chunk = QuranIndex.getChunkByLinearIndex(quranIndex) ?: return null
            Log.d(TAG, "Quran fetch: prefetch=$quranIndex ${chunk.s1}:${chunk.a1}-${chunk.s2}:${chunk.a2}")

            val appLang = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") ?: "ar"
            val isArabic = appLang == "ar"
            val surahName = SurahNames.getName(chunk.s1, isArabic)
            val firstAyaStr = toArabicDigits(chunk.a1)
            val lastAyaStr = toArabicDigits(chunk.a2)
            val refText = if (chunk.s1 == chunk.s2) {
                if (chunk.a1 == chunk.a2) "$surahName $firstAyaStr"
                else "$surahName $firstAyaStr-$lastAyaStr"
            } else {
                "$surahName $firstAyaStr - ${SurahNames.getName(chunk.s2, isArabic)} $lastAyaStr"
            }

            ContentWithMetadata(
                arabicText = chunk.text,
                reference = refText,
                contentType = "quran",
                surahId = chunk.s1,
                ayahNum = chunk.a1,
                lastSurahId = chunk.s2,
                lastAyahNum = chunk.a2
            )
        } catch (e: Exception) {
            Log.e(TAG, "Error fetching Quran content from index", e)
            null
        }
    }

}
