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
                val meta = ContentWithMetadata(
                    arabicText = arabicText.ifEmpty { "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ" },
                    reference = json.optString("reference", ""),
                    contentType = contentType,
                    surahId = json.optInt("surahId", 0),
                    ayahNum = json.optInt("ayahNum", 0),
                    categoryName = json.optString("category", "").ifEmpty { json.optString("categoryName", "") },
                    categoryId = json.optInt("categoryId", 0),
                    adhkarId = json.optInt("adhkarId", 0),
                    repeatCount = json.optInt("repeatCount", 1),
                    currentCount = json.optInt("currentCount", 0)
                )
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
     * Read-only snapshot at current indices for notifications (e.g. ServiceHealthWorker).
     * Uses same CONTENT_INDEX_QURAN as overlay and Flutter last-read (unified source of truth).
     * Does NOT advance or write any SharedPreferences indices.
     */
    fun getContentSnapshotForNotification(context: Context): ContentWithMetadata {
        return try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val useQuran = java.util.Random().nextBoolean()
            if (useQuran) {
                getQuranContentReadOnly(context, prefs)
                    ?: getHisnContentReadOnly(context, prefs)
            } else {
                getHisnContentReadOnly(context, prefs)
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
        } catch (e: ClassCastException) {
            prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0)
        }
        val quranDb = context.getDatabasePath("Quraan.sqlite") ?: return null
        if (!quranDb.exists()) return null
        val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
        var totalVerses = 0
        if (countCursor.moveToFirst()) totalVerses = countCursor.getInt(0)
        countCursor.close()
        val safeIndex = if (totalVerses > 0) quranIndex.rem(totalVerses).let { if (it < 0) it + totalVerses else it } else 0
        val cursor = db.rawQuery("SELECT SURA_num, AYA_num, AYA FROM `ALL` LIMIT 1 OFFSET $safeIndex", null)
        var result: ContentWithMetadata? = null
        if (cursor.moveToFirst()) {
            val surahNum = cursor.getInt(0)
            val ayahNum = cursor.getInt(1)
            val text = cursor.getString(2)
            result = ContentWithMetadata(
                arabicText = text ?: "",
                reference = "سورة $surahNum : آية $ayahNum",
                contentType = "quran",
                surahId = surahNum,
                ayahNum = ayahNum
            )
        }
        cursor.close()
        db.close()
        return result
    }

    private fun getHisnContentReadOnly(context: Context, prefs: SharedPreferences): ContentWithMetadata {
        val hisnIndex = prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_HISN, 0L).toInt()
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
    fun advanceQuranIndexAfterDisplay(context: Context) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val quranIndex = try {
            prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0L).toInt()
        } catch (e: ClassCastException) {
            prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0)
        }
        val quranDb = context.getDatabasePath("Quraan.sqlite") ?: return
        if (!quranDb.exists()) return
        val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM `ALL`", null)
        var totalVerses = 6236
        if (countCursor.moveToFirst()) totalVerses = countCursor.getInt(0)
        countCursor.close()
        db.close()
        val nextIndex = if (totalVerses > 0) (quranIndex + 1) % totalVerses else 0
        prefs.edit()
            .putLong(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, quranIndex.toLong()) // what we just showed
            .putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextIndex.toLong())
            .apply()
        Log.d(TAG, "Advanced Quran index after notification: displayed=$quranIndex -> next=$nextIndex")
    }

    /**
     * Advance the Hisn content index by one (with wrap).
     * Call after displaying Hisn in notification so overlay does not show the same adhkar.
     */
    fun advanceHisnIndexAfterDisplay(context: Context) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val hisnIndex = prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_HISN, 0L).toInt()
        val hisnDb = context.getDatabasePath("hisnul_muslim.sqlite") ?: return
        if (!hisnDb.exists()) return
        val db = SQLiteDatabase.openDatabase(hisnDb.path, null, SQLiteDatabase.OPEN_READONLY)
        val countCursor = db.rawQuery("SELECT COUNT(*) FROM adhkar", null)
        var total = 0
        if (countCursor.moveToFirst()) total = countCursor.getInt(0)
        countCursor.close()
        db.close()
        val nextIndex = if (total > 0) (hisnIndex + 1) % total else 0
        prefs.edit().putLong(Constants.PrefKeys.CONTENT_INDEX_HISN, nextIndex.toLong()).apply()
        Log.d(TAG, "Advanced Hisn index after notification: $hisnIndex -> $nextIndex")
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
                            ayahNum = ayahNum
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
         val hisnIndex = prefs.getLong(Constants.PrefKeys.CONTENT_INDEX_HISN, 0L).toInt()
         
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
                              val favIndex = prefs.getLong(Constants.PrefKeys.FAVORITES_CONTENT_INDEX, 0L).toInt()
                              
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
                                          prefs.edit().putLong(Constants.PrefKeys.FAVORITES_CONTENT_INDEX, (favIndex + 1).toLong()).apply()
                                          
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
                                  prefs.edit().putLong(Constants.PrefKeys.CONTENT_INDEX_HISN, (currentOffset + 1).toLong()).apply()
                                  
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
                              prefs.edit().putLong(Constants.PrefKeys.CONTENT_INDEX_HISN, (hisnIndex + 1).toLong()).apply()
                              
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
        } catch (e: ClassCastException) {
            prefs.getInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, 0)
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
                    val safeIndex = quranIndex % totalAyahs
                    
                    val tableName = "`ALL`"
                    
                    // First, get the current ayah's chunk info
                    val cursor = db.rawQuery(
                        "SELECT SURA_num, AYA_num, chunks FROM $tableName LIMIT 1 OFFSET $safeIndex",
                        null
                    )
                    
                    var currSura = 1
                    var currAya = 1
                    var currChunk = 1
                    
                    if (cursor.moveToFirst()) {
                        currSura = cursor.getInt(0)
                        currAya = cursor.getInt(1)
                        val chunkIdx = cursor.getColumnIndex("chunks")
                        if (chunkIdx != -1) {
                             currChunk = cursor.getInt(chunkIdx)
                        }
                    }
                    cursor.close()
                    
                    Log.d(TAG, "Quran fetch: savedIndex=$quranIndex safeIndex=$safeIndex → Surah $currSura:Ayah $currAya in chunk $currChunk")
                    
                    // 2. CRITICAL: Always show the chunk that contains the saved ayah (NEVER skip)
                    // Even if it's the last ayah of the chunk, we must show it to avoid skipping
                    val targetChunk = currChunk
                    
                    // 3. Fetch content for Target Chunk
                    val contentCursor = db.rawQuery(
                        "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE chunks = ? ORDER BY SURA_num ASC, AYA_num ASC",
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
                        val text = textRaw.replace(Regex("\\s*\\(\\d+\\)\\s*$"), "")
                        
                        val isArabicList = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") == "ar"
                        val ayahNum = contentCursor.getInt(1)
                        val numStr = if (isArabicList) toArabicDigits(ayahNum) else ayahNum.toString()
                        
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
                                "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE chunks = ? ORDER BY SURA_num ASC, AYA_num ASC",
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
                                val text = textRaw.replace(Regex("\\s*\\(\\d+\\)\\s*$"), "")
                                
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
                            "SELECT SURA_num, AYA_num, AYA FROM $tableName WHERE chunks = '1' ORDER BY SURA_num ASC, AYA_num ASC",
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
                            val text = textRaw.replace(Regex("\\s*\\(\\d+\\)\\s*$"), "")
                            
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
                         Log.d(TAG, "Displaying chunk: Surah $firstSura:Ayah $firstAya to Surah $lastSura:Ayah $lastAya")
                         
                         // 4. Update Index to the NEXT ayah (0-based index after the displayed chunk)
                         // So the same chunk is never shown twice; next overlay shows the next chunk. No verse skipped.
                         val checkDb = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
                         val countQuery = "SELECT COUNT(*) FROM $tableName WHERE (SURA_num < ?) OR (SURA_num = ? AND AYA_num <= ?)"
                         val idxCursor = checkDb.rawQuery(countQuery, arrayOf(lastSura.toString(), lastSura.toString(), lastAya.toString()))
                         var newIndex = quranIndex // Fallback
                         if (idxCursor.moveToFirst()) {
                             // COUNT(*) returns number of rows (ayahs) up to and including lastAya
                             // This equals the 0-based index of the NEXT ayah (since rows are 0-indexed)
                             // Example: If last ayah is at row 46, COUNT = 47, so next ayah is at index 47
                             val countUpToLast = idxCursor.getLong(0).toInt()
                             newIndex = countUpToLast // 0-based index of the NEXT ayah (so we don't repeat this chunk)
                             if (totalAyahs > 0 && newIndex >= totalAyahs) {
                                 newIndex = 0 // Wrap to start of Quran
                             }
                         }
                         idxCursor.close()
                         checkDb.close()
                         
                         Log.d(TAG, "Updating index: $quranIndex → $newIndex (after chunk ending $lastSura:$lastAya; next overlay shows next chunk)")
                         // Last displayed = 0-based index of last ayah we showed (so home "last read" matches overlay)
                         val lastDisplayedIndex = if (newIndex == 0) totalAyahs - 1 else newIndex - 1
                         prefs.edit()
                             .putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, newIndex.toLong())
                             .putLong(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, lastDisplayedIndex.toLong())
                             .apply()
                         
                         val isArabic = java.util.Locale.getDefault().language == "ar"
                         val surahName = SurahNames.getName(firstSura, isArabic)
                         
                         val isArabicList = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") == "ar"
                         
                         val refText = if (firstSura == lastSura) {
                             val firstAyaStr = toArabicDigits(firstAya)
                             val lastAyaStr = toArabicDigits(lastAya)
                             if (isArabicList) "سورة $surahName : $firstAyaStr-$lastAyaStr"
                             else "Surah $surahName : $firstAya-$lastAya"
                         } else {
                             // Multi-surah chunk (rare but possible)
                             val lastSurahName = SurahNames.getName(lastSura, isArabicList)
                             val firstAyaStr = toArabicDigits(firstAya)
                             val lastAyaStr = toArabicDigits(lastAya)
                             if (isArabicList) "سورة $surahName:$firstAyaStr - $lastSurahName:$lastAyaStr"
                             else "Surah $surahName:$firstAya - $lastSurahName:$lastAya"
                         }
                         
                         return ContentWithMetadata(
                             arabicText = sb.toString(),
                             reference = refText,
                             contentType = "quran",
                             surahId = firstSura,
                             ayahNum = firstAya // Navigate to start of chunk when clicked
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
