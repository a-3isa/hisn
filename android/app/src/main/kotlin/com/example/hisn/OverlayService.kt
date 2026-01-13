package com.example.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.util.Log
import android.view.Gravity
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject
import org.json.JSONArray
import java.io.File
import java.util.Random

class OverlayService : Service() {

    companion object {
        private const val TAG = "OverlayService"
        private const val CHANNEL_ID = "overlay_channel"
        private const val NOTIFICATION_ID = 2001
                
        fun show(context: Context, packageName: String) {
            val intent = Intent(context, OverlayService::class.java).apply {
                putExtra("package_name", packageName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
        
        fun dismiss(context: Context) {
            context.stopService(Intent(context, OverlayService::class.java))
        }
    }

    private var windowManager: WindowManager? = null
    private var overlayView: android.view.View? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "OverlayService onCreate")
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }
    
    /**
     * Record user interaction with overlay and update statistics.
     * @param closedApp true if user chose to close the app, false if they continued
     */
    /**
     * Record user interaction with overlay and update statistics.
     * @param closedApp true if user chose to close the app, false if they continued
     */
    private fun recordInteraction(closedApp: Boolean) {
        try {
            val contentId = if (currentContentType == "quran") {
                "q_${currentSurahId}_${currentAyahNum}"
            } else {
                // Sanitize category name for ID
                "s_${currentCategoryName.replace(Regex("[^a-zA-Z0-9]"), "")}"
            }

            val prefs = applicationContext.getSharedPreferences(
                Constants.PREFS_NAME, Context.MODE_PRIVATE
            )
            
            // Load current stats from JSON stored in SharedPreferences
            val statsJsonStr = prefs.getString(Constants.PrefKeys.USER_STATS, null)
            val statsJson = if (statsJsonStr != null) {
                try {
                    JSONObject(statsJsonStr)
                } catch (e: Exception) {
                    JSONObject()
                }
            } else {
                JSONObject()
            }
            
            // 1. Update Basic Metrics
            val currentTotal = statsJson.optInt("totalInterruptions", 0)
            statsJson.put("totalInterruptions", currentTotal + 1)
            
            if (closedApp) {
                val currentClosed = statsJson.optInt("timesClosedApp", 0)
                statsJson.put("timesClosedApp", currentClosed + 1)
                
                // Add estimated time saved (default 300s = 5m)
                val currentTimeSaved = statsJson.optInt("totalTimeSavedSeconds", 0)
                statsJson.put("totalTimeSavedSeconds", currentTimeSaved + 300)
            } else {
                val currentContinued = statsJson.optInt("timesContinued", 0)
                statsJson.put("timesContinued", currentContinued + 1)
            }
            
            // 2. Update Weekly Data
            val todayKey = getTodayKey()
            
            val weeklyData = statsJson.optJSONObject("weeklyData") ?: JSONObject()
            val todayTotal = weeklyData.optInt(todayKey, 0)
            weeklyData.put(todayKey, todayTotal + 1)
            statsJson.put("weeklyData", weeklyData)
            
            val weeklyClosedData = statsJson.optJSONObject("weeklyClosedData") ?: JSONObject()
            if (closedApp) {
                val todayClosed = weeklyClosedData.optInt(todayKey, 0)
                weeklyClosedData.put(todayKey, todayClosed + 1)
            }
            statsJson.put("weeklyClosedData", weeklyClosedData)
            
            // 3. Update Content Viewed (Fixing the missing feature)
            val contentViewed = statsJson.optJSONObject("contentViewed") ?: JSONObject()
            val currentViewCount = contentViewed.optInt(contentId, 0)
            contentViewed.put(contentId, currentViewCount + 1)
            statsJson.put("contentViewed", contentViewed)
            
            // 4. Update Activity Date
            val now = System.currentTimeMillis()
            // Store as ISO 8601 string for Flutter compatibility
            // But Flutter side expects String that DateTime.parse() can handle
            // Simple approach: Use standard ISO format
            statsJson.put("lastActivityDate", java.time.format.DateTimeFormatter.ISO_INSTANT.format(java.time.Instant.ofEpochMilli(now)))
            
            // 5. Update Streak (Simple logic, complex logic lives in Flutter usually, 
            // but we can do basic increments here if needed. 
            // For now, let's rely on Flutter to recalculate complex streak logic on next load,
            // or we could implement it if critical. 
            // Let's just update lastActivityDate which is the most critical part for streak calc.)
            
            // Save updated stats back to SharedPreferences
            // Note: "flutter." prefix is automatically handled when using FlutterSharedPreferences file? 
            // No, the file name is FlutterSharedPreferences, keys usually have "flutter." prefix.
            prefs.edit().putString(Constants.PrefKeys.USER_STATS, statsJson.toString()).apply()
            
            Log.d(TAG, "Stats updated: closedApp=$closedApp, total=${currentTotal + 1}, content=$contentId")
            
            // Notify Flutter to refresh UI (via method channel invocation)
            notifyFlutterStatsUpdated()
        } catch (e: Exception) {
            Log.e(TAG, "Error recording interaction", e)
        }
    }
    
    /**
     * Get today's date key in format YYYY-MM-DD
     */
    private fun getTodayKey(): String {
        val calendar = java.util.Calendar.getInstance()
        return String.format(
            "%04d-%02d-%02d",
            calendar.get(java.util.Calendar.YEAR),
            calendar.get(java.util.Calendar.MONTH) + 1,
            calendar.get(java.util.Calendar.DAY_OF_MONTH)
        )
    }

    /**
     * Notify Flutter that stats have been updated (sends message via MethodChannel)
     * Note: This sends a broadcast intent that MainActivity can forward to Flutter
     */
    private fun notifyFlutterStatsUpdated() {
        try {
            val intent = Intent("com.hesn.app.STATS_UPDATED")
            applicationContext.sendBroadcast(intent)
            Log.d(TAG, "Sent stats update broadcast")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending stats update notification", e)
        }
    }

    // Store missed prayer info
    private var missedPrayersList: ArrayList<Pair<String, Long>> = ArrayList()

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, createNotification())
        
        val packageName = intent?.getStringExtra("package_name")
        
        // Capture missed prayer info if present
        if (intent?.hasExtra("missed_prayers_json") == true) {
            val jsonStr = intent.getStringExtra("missed_prayers_json")
            try {
                val jsonArray = JSONArray(jsonStr)
                missedPrayersList.clear()
                for (i in 0 until jsonArray.length()) {
                    val obj = jsonArray.getJSONObject(i)
                    missedPrayersList.add(Pair(obj.getString("name"), obj.getLong("time")))
                }
                Log.d(TAG, "Received ${missedPrayersList.size} missed prayers")
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing missed prayers json", e)
            }
        } else if (intent?.hasExtra("missed_prayer_name") == true) {
             // Backward compatibility or fallback
             val name = intent.getStringExtra("missed_prayer_name")
             val time = intent.getLongExtra("missed_prayer_time", 0L)
             if (name != null) {
                 missedPrayersList.clear()
                 missedPrayersList.add(Pair(name, time))
             }
        } else {
             if (packageName != null) {
                // reset if new show request, but no missed prayers passed (means all completed or none passed)
                // However, be careful not to clear if this is just an update.
                // Assuming if HesnMonitor checks every time, it sends the current state.
                // So if "missed_prayers_json" is missing, likely no missed prayers?
                // Or HesnMonitor sends it ONLY if not empty? 
                // HesnMonitor code: if (missedPrayers.isNotEmpty()) putExtra...
                // So if not present, it means empty.
                if (!intent.hasExtra("missed_prayers_json")) {
                    missedPrayersList.clear()
                }
             }
        }

        Log.d(TAG, "OverlayService onStartCommand: package=$packageName")
        if (packageName != null) {
            // Dismiss current overlay if any (to refresh with new data/prayer status)
            if (overlayView != null) {
                dismiss()
            }
            showOverlay()
        }
        
        return START_NOT_STICKY
    }

    // Store current content metadata for navigation
    private var currentContentType: String = ""
    private var currentSurahId: Int = 0
    private var currentAyahNum: Int = 0
    private var currentCategoryName: String = ""

    private fun showOverlay() {
        if (overlayView != null) return
        
        // Container with back button handling
        val container = object : android.widget.FrameLayout(applicationContext) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
                    Log.d(TAG, "Back button pressed - dismissing")
                    dismiss()
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            isFocusable = true
            isFocusableInTouchMode = true
        }
        
        // Window parameters
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            0,
            PixelFormat.TRANSLUCENT
        )
        
        // Show container immediately but invisible first
        overlayView = container
        container.alpha = 0f
        windowManager?.addView(container, params)
        
        // Animate fade in
        container.animate()
            .alpha(1f)
            .setDuration(500)
            .start()
        
        // 2. Load Data in Background Thread
        Thread {
            try {
                // Get content from storage with metadata (Heavy I/O)
                val contentData = getContentFromStorageWithMetadata()
                
                // 3. Update UI on Main Thread
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    if (overlayView == null) return@post // Service might have been stopped
                    
                    // Render the actual content using our helper
                    renderOverlayContent(container, contentData)
                    
                    container.post {
                        container.requestFocus()
                    }
                    Log.d(TAG, "Enhanced overlay shown - contentType=${contentData.contentType}")
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error loading overlay data", e)
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    dismiss()
                }
            }
        }.start()
        
        // Return immediately as the rest is handled async
        return
    }
        

    
    /**
     * Data class to hold content with metadata for navigation
     */
    private data class ContentWithMetadata(
        val arabicText: String,
        val reference: String,
        val contentType: String, // "quran" or "hisn"
        val surahId: Int = 0,
        val ayahNum: Int = 0,
        val categoryName: String = ""
    )
    
    /**
     * Navigate to the content detail screen in the main app
     */
    private fun navigateToContent() {
        try {
            val intent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "navigateToContent"
                addCategory(Intent.CATEGORY_LAUNCHER)
                // Use singleTop to reuse activity, but ensure we trigger onNewIntent
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                
                // Add unique data to prevent Android from coalescing intents
                data = android.net.Uri.parse("hisn://navigation/${System.currentTimeMillis()}")
                
                putExtra("contentType", currentContentType)
                if (currentContentType == "quran") {
                    putExtra("surahId", currentSurahId)
                    putExtra("ayahNum", currentAyahNum)
                } else {
                    putExtra("categoryName", currentCategoryName)
                }
            }
            
            Log.d(TAG, "Navigating with: type=$currentContentType, cat=$currentCategoryName, surah=$currentSurahId")
            
            startActivity(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Error navigating to content", e)
        }
    }
    
    /**
     * Get content from storage with metadata for navigation
     */
    private fun getContentFromStorageWithMetadata(): ContentWithMetadata {
        return try {
            getContentFromDatabaseWithMetadata(applicationContext)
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
     * Get content from SQLite databases with metadata.
     */
    private fun getContentFromDatabaseWithMetadata(context: Context): ContentWithMetadata {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val random = Random()
        
        val useQuran = random.nextBoolean()
        
        if (useQuran) {
            val quranIndex = prefs.getLong("flutter.quran_content_index", 0L).toInt()
            
            val quranDb = context.getDatabasePath("Quraan.sqlite")
            if (quranDb.exists()) {
                try {
                    val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
                    val tableName = "`ALL`"

                    val countCursor = db.rawQuery("SELECT COUNT(*) FROM $tableName", null)
                    var totalVerses = 0
                    if (countCursor.moveToFirst()) {
                        totalVerses = countCursor.getInt(0)
                    }
                    countCursor.close()

                    if (totalVerses > 0) {
                        val safeIndex = quranIndex % totalVerses
                        val cursor = db.rawQuery("SELECT * FROM $tableName LIMIT 1 OFFSET $safeIndex", null)
                        
                        if (cursor.moveToFirst()) {
                            val textCol = cursor.getColumnIndex("AYA")
                            val suraCol = cursor.getColumnIndex("SURA_num")
                            val ayahCol = cursor.getColumnIndex("AYA_num")
                            
                            if (textCol != -1) {
                                val text = cursor.getString(textCol)
                                val surahId = if (suraCol != -1) cursor.getInt(suraCol) else 0
                                val verseId = if (ayahCol != -1) cursor.getInt(ayahCol) else 0
                                
                                cursor.close()
                                db.close()
                                
                                prefs.edit().putLong("flutter.quran_content_index", (quranIndex + 1).toLong()).apply()
                                
                                return ContentWithMetadata(
                                    arabicText = text,
                                    reference = "Surah $surahId : Ayah $verseId",
                                    contentType = "quran",
                                    surahId = surahId,
                                    ayahNum = verseId
                                )
                            }
                        }
                        cursor.close()
                    }
                    db.close()
                } catch (e: Exception) {
                    Log.e(TAG, "Error reading Quraan.sqlite", e)
                }
            }
        } else {
            val hisnIndex = prefs.getLong("flutter.hisn_content_index", 0L).toInt()
            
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
                        val safeIndex = hisnIndex % totalSupplications
                        // JOIN with categories to get the correct category name (name_ar)
                        // Assuming categories table has id and name_ar
                        val query = """
                            SELECT a.arabic_text, c.name_ar 
                            FROM adhkar a 
                            LEFT JOIN categories c ON a.category_id = c.id 
                            LIMIT 1 OFFSET $safeIndex
                        """
                        val cursor = db.rawQuery(query, null)
                        
                        if (cursor.moveToFirst()) {
                            val textIdx = cursor.getColumnIndex("arabic_text")
                            val categoryIdx = cursor.getColumnIndex("name_ar")
                            val text = if (textIdx != -1) cursor.getString(textIdx) else ""
                            val category = if (categoryIdx != -1) cursor.getString(categoryIdx) ?: "أذكار" else "أذكار"

                            cursor.close()
                            db.close()
                            
                            if (text.isNotEmpty()) {
                                prefs.edit().putLong("flutter.hisn_content_index", (hisnIndex + 1).toLong()).apply()
                                
                                return ContentWithMetadata(
                                    arabicText = text,
                                    reference = "Hisn ul-Muslim",
                                    contentType = "hisn",
                                    categoryName = category
                                )
                            }
                        }
                        cursor.close()
                    }
                    db.close()
                } catch (e: Exception) {
                    Log.e(TAG, "Error reading hisnul_muslim.sqlite", e)
                }
            }
        }
        
        return ContentWithMetadata(
            arabicText = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
            reference = "In the name of Allah",
            contentType = "hisn"
        )
    }

    /**
     * Load content directly from SQLite databases using stored index.
     * Returns Pair(arabicText, reference)
     */
    private fun getContentFromStorage(): Pair<String, String> {
        return try {
            getContentFromDatabase(applicationContext)
        } catch (e: Exception) {
            Log.e(TAG, "Error loading content from DB", e)
            Pair("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", "In the name of Allah")
        }
    }

    /**
     * Get content from SQLite databases.
     * Randomly chooses between Quran and Hisn, but fetches content sequentially within each.
     */
    private fun getContentFromDatabase(context: Context): Pair<String, String> {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val random = Random()
        
        // Randomly choose between Quran (true) and Hisn (false)
        val useQuran = random.nextBoolean()
        
        if (useQuran) {
            // Get Quran-specific index
            val quranIndex = try {
                 prefs.getLong("flutter.quran_content_index", 0L).toInt()
            } catch (e: ClassCastException) {
                 prefs.getInt("flutter.quran_content_index", 0)
            }
            
            val quranDb = context.getDatabasePath("Quraan.sqlite")
            if (quranDb.exists()) {
                try {
                    val db = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
                    
                    // Table is 'ALL', columns are SURA_num, AYA_num, AYA
                    // Note: ALL is a reserved SQL keyword, so we escape it with backticks
                    val tableName = "`ALL`"

                    // Get total count
                    val countCursor = db.rawQuery("SELECT COUNT(*) FROM $tableName", null)
                    var totalVerses = 0
                    if (countCursor.moveToFirst()) {
                        totalVerses = countCursor.getInt(0)
                    }
                    countCursor.close()

                    if (totalVerses > 0) {
                        // Get verse at current index (using modulo to wrap around)
                        val safeIndex = quranIndex % totalVerses
                        val cursor = db.rawQuery("SELECT * FROM $tableName LIMIT 1 OFFSET $safeIndex", null)
                        
                        if (cursor.moveToFirst()) {
                            val textCol = cursor.getColumnIndex("AYA")
                            val suraCol = cursor.getColumnIndex("SURA_num")
                            val ayahCol = cursor.getColumnIndex("AYA_num")
                            
                            if (textCol != -1) {
                                val text = cursor.getString(textCol)
                                val surahId = if (suraCol != -1) cursor.getInt(suraCol) else 0
                                val verseId = if (ayahCol != -1) cursor.getInt(ayahCol) else 0
                                
                                val ref = "Surah $surahId:$verseId"
                                
                                cursor.close()
                                db.close()
                                
                                // Increment Quran index for next time
                                prefs.edit().putLong("flutter.quran_content_index", (quranIndex + 1).toLong()).apply()
                                
                                return Pair(text, "$ref (Quran)")
                            }
                        }
                        cursor.close()
                    }
                    db.close()
                } catch (e: Exception) {
                    Log.e(TAG, "Error reading Quraan.sqlite", e)
                }
            } else {
                 Log.w(TAG, "Quraan.sqlite not found at ${quranDb.path}")
            }
        } else {
            // Get Hisn-specific index
            val hisnIndex = prefs.getLong("flutter.hisn_content_index", 0L).toInt()
            
            val hisnDb = context.getDatabasePath("hisnul_muslim.sqlite")
            if (hisnDb.exists()) {
                 try {
                    val db = SQLiteDatabase.openDatabase(hisnDb.path, null, SQLiteDatabase.OPEN_READONLY)
                    
                    // Table is 'adhkar', column is 'arabic_text'
                    val tableName = "adhkar"

                    // Get total count
                    val countCursor = db.rawQuery("SELECT COUNT(*) FROM $tableName", null)
                    var totalSupplications = 0
                    if (countCursor.moveToFirst()) {
                        totalSupplications = countCursor.getInt(0)
                    }
                    countCursor.close()

                    if (totalSupplications > 0) {
                        val safeIndex = hisnIndex % totalSupplications
                        val cursor = db.rawQuery("SELECT * FROM $tableName LIMIT 1 OFFSET $safeIndex", null)
                        
                        if (cursor.moveToFirst()) {
                            val textIdx = cursor.getColumnIndex("arabic_text")
                            val text = if (textIdx != -1) cursor.getString(textIdx) else ""

                            cursor.close()
                            db.close()
                            
                            if (text.isNotEmpty()) {
                                // Increment Hisn index for next time
                                prefs.edit().putLong("flutter.hisn_content_index", (hisnIndex + 1).toLong()).apply()
                                
                                return Pair(text, "Hisn ul-Muslim")
                            }
                        }
                        cursor.close()
                    }
                    db.close()
                 } catch (e: Exception) {
                     Log.e(TAG, "Error reading hisnul_muslim.sqlite", e)
                 }
            } else {
                Log.w(TAG, "hisnul_muslim.sqlite not found at ${hisnDb.path}")
            }
        }
        
        return Pair("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", "In the name of Allah")
    }

    private fun dismiss() {
        try {
            val view = overlayView
            if (view != null) {
                // Animate fade out
                view.animate()
                    .alpha(0f)
                    .setDuration(500)
                    .withEndAction {
                        try {
                            windowManager?.removeView(view)
                        } catch (e: Exception) {
                            Log.e(TAG, "Error removing overlay view", e)
                        }
                    }
                    .start()
                overlayView = null
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error triggering dismiss animation", e)
            try {
                if (overlayView != null) {
                    windowManager?.removeView(overlayView)
                    overlayView = null
                }
            } catch (e2: Exception) {
                Log.e(TAG, "Error force removing overlay", e2)
            }
        }
        
        // Delay stopping service slightly to allow animation to finish visually
        android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
            stopSelf()
        }, 550)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Overlay Service",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection")
            .setContentText("Intervention active")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun renderOverlayContent(container: android.widget.FrameLayout, contentData: ContentWithMetadata) {
        val arabicText = contentData.arabicText
        val referenceText = contentData.reference
        currentContentType = contentData.contentType
        currentSurahId = contentData.surahId
        currentAyahNum = contentData.ayahNum
        currentCategoryName = contentData.categoryName
        
        // Determine content type
        val isQuran = currentContentType == "quran"
        
        // Dynamic colors based on content type
        val primaryColor = if (isQuran) "#1A237E" else "#004D40"
        val secondaryColor = if (isQuran) "#303F9F" else "#00695C"
        val accentColor = if (isQuran) "#7986CB" else "#4DB6AC"
        val cardBgColor = if (isQuran) "#1E3A5F" else "#0D3B35"
        
        // Dynamic icon based on content type
        val iconResource = if (isQuran) R.drawable.ic_overlay_quran else R.drawable.ic_overlay_moon
        
        // Dynamic text sizing based on content length
        val textLength = arabicText.length
        val dynamicTextSize = when {
            textLength < 50 -> 28f
            textLength < 100 -> 24f
            textLength < 200 -> 20f
            textLength < 350 -> 17f
            else -> 15f
        }
        
        // Gradient background
        container.background = android.graphics.drawable.GradientDrawable(
            android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(
                android.graphics.Color.parseColor(primaryColor),
                android.graphics.Color.parseColor(secondaryColor)
            )
        )
        
        // Main ScrollView for content
        val scrollView = android.widget.ScrollView(applicationContext).apply {
            layoutParams = android.widget.FrameLayout.LayoutParams(
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT
            )
            isFillViewport = true
        }
        
        // Content layout
        val content = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(40, 64, 40, 48)
        }
        
        // ===== HEADER SECTION =====
        // Decorative top line
        content.addView(android.view.View(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(80, 4).apply {
                gravity = Gravity.CENTER
                bottomMargin = 32
            }
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor("#40FFFFFF"))
                cornerRadius = 4f
            }
        })
        
        // Icon with glow effect container
        val iconContainer = android.widget.FrameLayout(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(160, 160).apply {
                gravity = Gravity.CENTER
                bottomMargin = 24
            }
        }
        
        // Icon glow background
        iconContainer.addView(android.view.View(applicationContext).apply {
            layoutParams = android.widget.FrameLayout.LayoutParams(160, 160).apply {
                gravity = Gravity.CENTER
                bottomMargin = 24
            }
            background = android.graphics.drawable.GradientDrawable().apply {
                shape = android.graphics.drawable.GradientDrawable.OVAL
                setColor(android.graphics.Color.parseColor("#20FFFFFF"))
            }
        })
        
        // Icon
        iconContainer.addView(android.widget.ImageView(applicationContext).apply {
            setImageResource(iconResource)
            layoutParams = android.widget.FrameLayout.LayoutParams(100, 100).apply {
                gravity = Gravity.CENTER
            }
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        })
        
        content.addView(iconContainer)
        
        // Title text
        val titleText = if (isQuran) "آية من القرآن" else "ذكرٌ من حصن المسلم"
        content.addView(android.widget.TextView(applicationContext).apply {
            text = titleText
            setTextColor(android.graphics.Color.parseColor("#FFFFFF"))
            textSize = 18f
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.SERIF, android.graphics.Typeface.BOLD)
            setPadding(0, 0, 0, 24)
        })
        
        // ===== CONTENT CARD =====
        val cardContainer = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(32, 32, 32, 32)
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = 24
            }
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor(cardBgColor))
                cornerRadius = 24f
                setStroke(1, android.graphics.Color.parseColor("#20FFFFFF"))
            }
        }
        
        // Arabic text
        cardContainer.addView(android.widget.TextView(applicationContext).apply {
            text = arabicText
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = dynamicTextSize
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(16, 16, 16, 20)
            setLineSpacing(8f, 1.3f)
        })
        
        // Decorative divider
        cardContainer.addView(android.view.View(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(120, 2).apply {
                gravity = Gravity.CENTER
                topMargin = 8
                bottomMargin = 16
            }
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor(accentColor))
                cornerRadius = 2f
            }
        })
        
        // Reference text
        cardContainer.addView(android.widget.TextView(applicationContext).apply {
            text = referenceText
            setTextColor(android.graphics.Color.parseColor(accentColor))
            textSize = 13f
            gravity = Gravity.CENTER
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.DEFAULT, android.graphics.Typeface.BOLD)
        })
        
        content.addView(cardContainer)
        
        // ===== PRAYER CHECK SECTION =====
        // ===== PRAYER CHECK SECTION =====
        if (missedPrayersList.isNotEmpty()) {
            val prayersContainer = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    bottomMargin = 24
                }
                background = android.graphics.drawable.GradientDrawable().apply {
                    setColor(android.graphics.Color.parseColor("#44FFD700")) // Goldish background
                    cornerRadius = 16f
                    setStroke(2, android.graphics.Color.parseColor("#FFD700"))
                }
                setPadding(24, 16, 24, 16)
            }

            // Header for prayers section
            // Header for prayers section
            val isArabic = java.util.Locale.getDefault().language == "ar"
            val headerText = if (isArabic) "صلوات فائتة" else "Missed Prayers"
            
            prayersContainer.addView(android.widget.TextView(applicationContext).apply {
                text = headerText
                setTextColor(android.graphics.Color.parseColor("#FFD700"))
                textSize = 14f
                gravity = Gravity.CENTER
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, 0, 0, 16)
            })

            val prefs = applicationContext.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            val today = java.time.LocalDate.now().toString()
            
            val arabicNames = mapOf(
                "Fajr" to "الفجر",
                "Dhuhr" to "الظهر",
                "Asr" to "العصر",
                "Maghrib" to "المغرب",
                "Isha" to "العشاء"
            )

            for ((pName, pTime) in missedPrayersList) {
                val displayName = if (isArabic) {
                    val arName = arabicNames[pName] ?: pName
                    "صليت $arName"
                } else {
                    "I prayed $pName"
                }
            
                val pCheckBox = android.widget.CheckBox(applicationContext).apply {
                    text = displayName
                    setTextColor(android.graphics.Color.WHITE)
                    textSize = 16f
                    buttonTintList = android.content.res.ColorStateList.valueOf(android.graphics.Color.parseColor("#FFD700"))
                    gravity = Gravity.CENTER_VERTICAL
                    layoutParams = android.widget.LinearLayout.LayoutParams(
                         android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                         android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply {
                        bottomMargin = 8
                    }
                    
                    setOnCheckedChangeListener { _, isChecked ->
                        if (isChecked) {
                            try {
                                val key = "flutter.prayer_completed_${today}_${pName.lowercase()}"
                                prefs.edit().putBoolean(key, true).apply()
                            } catch (e: Exception) {
                                Log.e(TAG, "Error marking prayer complete", e)
                            }
                        }
                    }
                }
                prayersContainer.addView(pCheckBox)
            }
            
            content.addView(prayersContainer)
        }
        
        // ===== BUTTONS SECTION =====
        // Spacer before buttons
        content.addView(android.widget.Space(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, 16
            )
        })
        
        // Continue in App button (NEW - navigation feature)
        content.addView(android.widget.Button(applicationContext).apply {
            text = getString(R.string.keep_reading)
            setTextColor(android.graphics.Color.parseColor("#FFFFFF"))
            textSize = 15f
            isAllCaps = false
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                130
            ).apply {
                bottomMargin = 12
            }
            
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor(accentColor))
                cornerRadius = 65f
            }
            
            setOnClickListener {
                recordInteraction(closedApp = true)
                navigateToContent()
                dismiss()
            }
        })
        
        // Close and return button
        content.addView(android.widget.Button(applicationContext).apply {
            text = getString(R.string.close_and_return)
            setTextColor(android.graphics.Color.parseColor("#E8F5E9"))
            textSize = 15f
            isAllCaps = false
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                130
            ).apply {
                bottomMargin = 16
            }
            
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor("#2E7D32"))
                cornerRadius = 65f
                setStroke(2, android.graphics.Color.parseColor("#1AFFFFFF"))
            }
            
            setOnClickListener {
                recordInteraction(closedApp = true)
                
                val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_HOME)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
                startActivity(homeIntent)
                dismiss()
            }
        })
        
        // Decorative divider
        content.addView(android.view.View(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, 1
            ).apply {
                setMargins(48, 8, 48, 16)
            }
            setBackgroundColor(android.graphics.Color.parseColor("#20FFFFFF"))
        })
        
        // Continue anyway link
        content.addView(android.widget.TextView(applicationContext).apply {
            text = getString(R.string.continue_anyway)
            setTextColor(android.graphics.Color.parseColor("#60FFFFFF"))
            textSize = 14f
            gravity = Gravity.CENTER
            isClickable = true
            setPadding(32, 16, 32, 16)
            
            setOnClickListener {
                recordInteraction(closedApp = false)
                dismiss()
            }
        })
        
        scrollView.addView(content)
        container.addView(scrollView)
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            if (overlayView != null) {
                windowManager?.removeView(overlayView)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in cleanup", e)
        }
    }
}