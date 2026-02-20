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
     */
    fun getContentWithMetadata(context: Context): ContentWithMetadata {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        
        // Try to read Flutter-scheduled content first (single source of truth)
        val scheduledContentJson = prefs.getString("flutter.scheduled_content", null)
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
                
                // [FIX] Consumption: Remove the content so it's not read again (single use)
                prefs.edit().remove("flutter.scheduled_content").apply()
                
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
            val useQuran = java.util.Random().nextBoolean()
            Log.d(TAG, "🔍 getContentSnapshotForNotification: useQuran=$useQuran")
            if (useQuran) {
                val quran = getQuranContentReadOnly(context, prefs)
                if (quran != null) {
                    Log.d(TAG, "   -> Result: quran (surah=${quran.surahId} ayah=${quran.ayahNum})")
                    quran
                } else {
                    val hisn = getHisnContentReadOnly(context, prefs)
                    Log.d(TAG, "   -> Result: hisn (fallback from Quran) (category=${hisn.categoryName})")
                    hisn
                }
            } else {
                val hisn = getHisnContentReadOnly(context, prefs)
                Log.d(TAG, "   -> Result: hisn (category=${hisn.categoryName})")
                hisn
            }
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
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
        var totalVerses = 0
        if (countCursor.moveToFirst()) totalVerses = countCursor.getInt(0)
        countCursor.close()
        if (totalVerses == 0) { db.close(); return null }

        // quranIndex points to the NEXT verse to be displayed (Prefetch Pointer)
        val nextOffset = quranIndex % totalVerses
        Log.d(TAG, "🔍 getQuranContentReadOnly: Using prefetch index $quranIndex as database offset $nextOffset")

        // 1. Find the chunk number for the current verse
        val chunkCursor = db.rawQuery(
            "SELECT SURA_num, AYA_num, chunks FROM `ALL` ORDER BY id ASC LIMIT 1 OFFSET $nextOffset", null
        )
        var targetChunk = 1
        var currSura = 1
        var currAya = 1
        if (chunkCursor.moveToFirst()) {
            currSura = chunkCursor.getInt(0)
            currAya = chunkCursor.getInt(1)
            val chunkIdx = chunkCursor.getColumnIndex("chunks")
            if (chunkIdx != -1) targetChunk = chunkCursor.getInt(chunkIdx)
        }
        chunkCursor.close()

        // 2. Fetch ALL verses in the same chunk
        val contentCursor = db.rawQuery(
            "SELECT SURA_num, AYA_num, AYA FROM `ALL` WHERE chunks = ? ORDER BY id ASC",
            arrayOf(targetChunk.toString())
        )
        val sb = StringBuilder()
        var firstSura = 0; var firstAya = 0
        var lastSura = 0; var lastAya = 0
        var hasContent = false

        while (contentCursor.moveToNext()) {
            val rowSura = contentCursor.getInt(0)
            val rowAya = contentCursor.getInt(1)
            if (!hasContent) { firstSura = rowSura; firstAya = rowAya }
            lastSura = rowSura; lastAya = rowAya

            val textRaw = contentCursor.getString(2)
            // Strip existing trailing numbers/brackets (same regex as fetchQuranContent)
            val text = textRaw.replace(Regex("[\\s\\uFD3F\\uFD3E0-9\\u0660-\\u0669\\(\\)\\[\\]]+$"), "")
            val numStr = toArabicDigits(rowAya)
            sb.append(text).append(" \uFD3F$numStr\uFD3E ")
            hasContent = true
        }
        contentCursor.close()
        db.close()

        if (!hasContent) return null

        // 3. Build reference with range
        val surahName = SurahNames.getName(firstSura, true)
        val reference = if (firstSura == lastSura && firstAya == lastAya) {
            "سورة $surahName : آية ${toArabicDigits(firstAya)}"
        } else if (firstSura == lastSura) {
            "سورة $surahName : ${toArabicDigits(firstAya)} - ${toArabicDigits(lastAya)}"
        } else {
            "سورة $surahName : ${toArabicDigits(firstAya)} - سورة ${SurahNames.getName(lastSura, true)} : ${toArabicDigits(lastAya)}"
        }

        return ContentWithMetadata(
            arabicText = sb.toString().trim(),
            reference = reference,
            contentType = "quran",
            surahId = firstSura,
            ayahNum = firstAya,
            lastSurahId = lastSura,
            lastAyahNum = lastAya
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
        // Prefer Flutter-scheduled content when available (single source of truth)
        val scheduledJson = prefs.getString(Constants.PrefKeys.SCHEDULED_CONTENT, null)
        if (!scheduledJson.isNullOrEmpty()) {
            try {
                val obj = org.json.JSONObject(scheduledJson)
                val type = obj.optString("type", "hisn")
                val arabic = obj.optString("arabic", "")
                val reference = obj.optString("reference", "")
                if (arabic.isNotEmpty()) {
                    prefs.edit().remove(Constants.PrefKeys.SCHEDULED_CONTENT).apply()
                    val id = obj.optString("id", "")
                    var surahId = 0
                    var ayahNum = 0
                    var adhkarId = 0
                    val categoryName = obj.optString("category", "")
                    if (type.equals("quran", ignoreCase = true)) {
                        val page = obj.optInt("page", 1)
                        val ayahUQ = obj.optInt("ayahUQnumber", 0)
                        if (id.startsWith("quran_")) {
                            val parts = id.removePrefix("quran_").split("_")
                            if (parts.size >= 2) {
                                surahId = parts[0].toIntOrNull() ?: 1
                                ayahNum = parts[1].toIntOrNull() ?: 1
                            }
                        }
                        return ContentWithMetadata(
                            arabicText = arabic,
                            reference = reference,
                            contentType = "quran",
                            surahId = surahId,
                            ayahNum = ayahNum,
                            lastSurahId = surahId, // For single verse, last = first
                            lastAyahNum = obj.optInt("endAyahNum", ayahNum)
                        )
                    } else {
                        if (id.startsWith("adhkar_")) adhkarId = id.removePrefix("adhkar_").toIntOrNull() ?: 0
                        return ContentWithMetadata(
                            arabicText = arabic,
                            reference = reference,
                            contentType = "hisn",
                            categoryName = categoryName,
                            adhkarId = adhkarId
                        )
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing scheduled content", e)
            }
        }
        val random = Random()
        val useQuran = random.nextBoolean()
        
        if (useQuran) {
            val quranContent = fetchQuranContent(context, prefs)
            if (quranContent != null) return quranContent
        } 
        
        // If not using Quran or Quran fetch failed, try Hisn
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
                                  // Save the NEXT index (currentOffset + 1)
                                  prefs.edit().putInt(Constants.PrefKeys.CONTENT_INDEX_HISN, (currentOffset + 1)).apply()
                                  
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
                              prefs.edit().putInt(Constants.PrefKeys.CONTENT_INDEX_HISN, (hisnIndex + 1)).apply()
                              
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
        if (quranDb.exists()) {
            try {
                val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
                
                // Get Total Ayahs
                var totalAyahs = 6236 // Default
                val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
                if (countCursor.moveToFirst()) {
                    totalAyahs = countCursor.getInt(0)
                }
                countCursor.close()
                
                if (totalAyahs > 0) {
                    // quranIndex points to the NEXT verse to be displayed (Prefetch Pointer)
                    val nextAyahOffset = if (totalAyahs > 0) quranIndex % totalAyahs else 0
                    val tableName = "`ALL`"
                    
                    // Sort by id (id is 1-based: 1,2,3,...). OFFSET 0 = first row (id=1), so 0-based index i = OFFSET i
                    val cursor = db.rawQuery(
                        "SELECT id, SURA_num, AYA_num, chunks FROM $tableName ORDER BY id ASC LIMIT 1 OFFSET $nextAyahOffset",
                        null
                    )
                    
                    var currSura = 1
                    var currAya = 1
                    var currChunk = 1
                    
                    if (cursor.moveToFirst()) {
                        currSura = cursor.getInt(cursor.getColumnIndex("SURA_num"))
                        currAya = cursor.getInt(cursor.getColumnIndex("AYA_num"))
                        val chunkIdx = cursor.getColumnIndex("chunks")
                        if (chunkIdx != -1) currChunk = cursor.getInt(chunkIdx)
                    }
                    cursor.close()
                    
                    Log.d(TAG, "Quran fetch: lastShownIndex=$quranIndex nextAyahOffset=$nextAyahOffset → Surah $currSura:Ayah $currAya in chunk $currChunk")
                    
                    // 2. CRITICAL: Always show the chunk that contains the saved ayah (NEVER skip)
                    // Even if it's the last ayah of the chunk, we must show it to avoid skipping
                    val targetChunk = currChunk
                    
                    // 3. Fetch content for Target Chunk (ORDER BY id for consistency with 1-based id)
                    val contentCursor = db.rawQuery(
                        "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE chunks = ? ORDER BY id ASC",
                        arrayOf(targetChunk.toString())
                    )
                    
                    val sb = StringBuilder()
                    var firstSura = 0
                    var firstAya = 0
                    var lastSura = 0
                    var lastAya = 0
                    var hasContent = false
                    var foundSavedAyah = false
                    var savedAyahPosition = -1 // Track position of saved ayah in chunk
                    var currentPosition = 0
                    
                    while (contentCursor.moveToNext()) {
                        val rowSura = contentCursor.getInt(0)
                        val rowAya = contentCursor.getInt(1)
                        if (!hasContent) {
                            firstSura = rowSura
                            firstAya = rowAya
                        }
                        lastSura = rowSura
                        lastAya = rowAya
                        
                        // Track if this is the saved ayah (CRITICAL: must be included)
                        if (rowSura == currSura && rowAya == currAya) {
                            foundSavedAyah = true
                            savedAyahPosition = currentPosition
                            Log.d(TAG, "✓ Found saved ayah $currSura:$currAya at position $currentPosition in chunk $targetChunk")
                        }
                        
                        val textRaw = contentCursor.getString(2)
                        // Strip existing numbers like "(1)" or "( ١ )" if present at the end
                        val text = textRaw.replace(Regex("[\\s\\uFD3F\\uFD3E0-9\\u0660-\\u0669\\(\\)\\[\\]]+$"), "")
                        
                        // Use Arabic digits for verse ending
                        // val isArabicList = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") == "ar" // Always use Arabic for Quran
                        val numStr = toArabicDigits(rowAya)
                        
                        // Append code-generated number: Text {Number}
                        sb.append(text).append(" \uFD3F$numStr\uFD3E ")
                        
                        hasContent = true
                        currentPosition++
                    }
                    contentCursor.close()
                    
                    // 4. CRITICAL CHECK: If saved ayah not found, something is wrong - find correct chunk
                    if (!foundSavedAyah && hasContent) {
                        Log.e(TAG, "ERROR: Saved ayah $currSura:$currAya NOT in chunk $targetChunk! Searching for correct chunk...")
                        // Find which chunk actually contains this ayah
                        val findChunkCursor = db.rawQuery(
                            "SELECT chunks FROM $tableName WHERE SURA_num = ? AND AYA_num = ? LIMIT 1",
                            arrayOf(currSura.toString(), currAya.toString())
                        )
                        if (findChunkCursor.moveToFirst()) {
                            val correctChunk = findChunkCursor.getInt(0)
                            findChunkCursor.close()
                            Log.e(TAG, "Found correct chunk: $correctChunk (was using $targetChunk). Re-fetching...")
                            
                            // Re-fetch with correct chunk
                            val correctChunkCursor = db.rawQuery(
                                "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE chunks = ? ORDER BY id ASC",
                                arrayOf(correctChunk.toString())
                            )
                            
                            sb.clear()
                            hasContent = false
                            foundSavedAyah = false
                            currentPosition = 0
                            
                            while (correctChunkCursor.moveToNext()) {
                                val rowSura = correctChunkCursor.getInt(0)
                                val rowAya = correctChunkCursor.getInt(1)
                                if (!hasContent) {
                                    firstSura = rowSura
                                    firstAya = rowAya
                                }
                                lastSura = rowSura
                                lastAya = rowAya
                                
                                if (rowSura == currSura && rowAya == currAya) {
                                    foundSavedAyah = true
                                    savedAyahPosition = currentPosition
                                    Log.d(TAG, "✓ Found saved ayah $currSura:$currAya in CORRECT chunk $correctChunk")
                                }
                                
                                val textRaw = correctChunkCursor.getString(2)
                                val text = textRaw.replace(Regex("[\\s\\uFD3F\\uFD3E0-9\\u0660-\\u0669\\(\\)\\[\\]]+$"), "")
                                
                                val isArabicList = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") == "ar"
                                val ayahNum = correctChunkCursor.getInt(1)
                                val numStr = if (isArabicList) toArabicDigits(ayahNum) else ayahNum.toString()
                                
                                sb.append(text).append(" \uFD3F$numStr\uFD3E ")
                                
                                hasContent = true
                                currentPosition++
                            }
                            correctChunkCursor.close()
                        } else {
                            findChunkCursor.close()
                            Log.e(TAG, "CRITICAL: Could not find ayah $currSura:$currAya in database!")
                        }
                    }
                    
                    // Handle wrap-around or empty result (end of Quran)
                    if (!hasContent && targetChunk > 1) {
                        // Wrap to chunk 1
                        val retryCursor = db.rawQuery(
                            "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE chunks = '1' ORDER BY id ASC",
                            null
                        )
                         while (retryCursor.moveToNext()) {
                            if (!hasContent) {
                                firstSura = retryCursor.getInt(0)
                                firstAya = retryCursor.getInt(1)
                            }
                            lastSura = retryCursor.getInt(0)
                            lastAya = retryCursor.getInt(1)
                            val textRaw = retryCursor.getString(2)
                            val text = textRaw.replace(Regex("[\\s\\uFD3F\\uFD3E0-9\\u0660-\\u0669\\(\\)\\[\\]]+$"), "")
                            
                            val isArabicList = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") == "ar"
                            val ayahNum = retryCursor.getInt(1)
                            val numStr = if (isArabicList) toArabicDigits(ayahNum) else ayahNum.toString()
                            
                            sb.append(text).append(" \uFD3F$numStr\uFD3E ")
                            
                            hasContent = true
                        }
                        retryCursor.close()
                    }
                    
                    db.close()
                    
                    if (hasContent) {
                         if (!foundSavedAyah) {
                             Log.e(TAG, "⚠ CRITICAL ERROR: Saved ayah $currSura:$currAya NOT found! This should never happen - ayah will be skipped!")
                         } else {
                             Log.d(TAG, "✓ Saved ayah $currSura:$currAya is included in displayed content")
                         }
                         Log.d(TAG, "Chunk for overlay: Surah $firstSura:Ayah $firstAya to Surah $lastSura:Ayah $lastAya (index NOT advanced here; advanced when overlay DISPLAYS)")
                         
                         val appLang = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") ?: "ar"
                         val isArabic = appLang == "ar"
                         val surahName = SurahNames.getName(firstSura, isArabic)
                         

                         
                         // Construct reference: "Name Start-End" or "Name Ayah" (no 'Surah' prefix)
                         val refText = if (firstSura == lastSura) {
                             val firstAyaStr = toArabicDigits(firstAya)
                             val lastAyaStr = toArabicDigits(lastAya)
                             
                             if (firstAya == lastAya) {
                                 // Single ayah: "Al-Baqarah 5"
                                 "$surahName $firstAyaStr"
                             } else {
                                 // Chunk: "Al-Baqarah 4-5"
                                 "$surahName $firstAyaStr-$lastAyaStr"
                             }
                         } else {
                             // Multi-surah chunk
                             val lastSurahName = SurahNames.getName(lastSura, isArabic)
                             val firstAyaStr = toArabicDigits(firstAya)
                             val lastAyaStr = toArabicDigits(lastAya)
                             
                             "$surahName $firstAyaStr - $lastSurahName $lastAyaStr"
                         }
                         
                         return ContentWithMetadata(
                             arabicText = sb.toString(),
                             reference = refText,
                             contentType = "quran",
                             surahId = firstSura,
                             ayahNum = firstAya,
                             lastSurahId = lastSura,
                             lastAyahNum = lastAya
                         )
                    }
                }
                db.close()
            } catch (e: Exception) {
                Log.e(TAG, "Error querying Quran DB", e)
            }
        }
        return null
    }

}
