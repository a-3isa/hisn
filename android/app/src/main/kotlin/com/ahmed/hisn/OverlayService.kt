package com.ahmed.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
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
        
        // Broadcast action to notify HesnMonitorService that overlay was dismissed
        const val ACTION_OVERLAY_DISMISSED = "com.ahmed.hisn.OVERLAY_DISMISSED"
                
        fun show(context: Context, packageName: String) {
            val intent = Intent(context, OverlayService::class.java).apply {
                putExtra("package_name", packageName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try {
                    if (Build.VERSION.SDK_INT >= 29) {
                        context.startForegroundService(intent)
                    } else {
                        // Keep original logic for older versions if needed, though startForegroundService covers O+
                        context.startForegroundService(intent)
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to start foreground service", e)
                    // If we can't start standard service, try fallback
                    try {
                        context.startService(intent)
                    } catch (e2: Exception) {
                        Log.e(TAG, "Failed to start service (fallback)", e2)
                    }
                }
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
    private var dismissInProgress = false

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
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIFICATION_ID, createNotification(), android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION_ID, createNotification())
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error starting OverlayService foreground", e)
            stopSelf()
            return START_NOT_STICKY
        }
        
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

        Log.d(TAG, "OverlayService onStartCommand")
        
        // Check if dismiss is in progress - don't interrupt it
        if (dismissInProgress) {
            Log.d(TAG, "Dismiss in progress, ignoring show request")
            return START_NOT_STICKY
        }
        
        // If overlay exists, don't show again (prevents flicker)
        if (overlayView != null) {
            Log.d(TAG, "Overlay already showing, ignoring refresh request")
            return START_NOT_STICKY
        }
        
        showOverlay()
        
        return START_NOT_STICKY
    }

    // Store current content metadata for navigation
    private var currentContentType: String = ""
    private var currentSurahId: Int = 0
    private var currentAyahNum: Int = 0
    private var currentCategoryName: String = ""
    private var currentAdhkarId: Int = 0

    private fun showOverlay() {
        if (overlayView != null) {
            Log.d(TAG, "Overlay already exists, skipping")
            return
        }
        
        // Check if dismiss is in progress - critical to prevent flicker
        if (dismissInProgress) {
            Log.d(TAG, "Dismiss in progress, cannot show overlay") 
            return
        }
        
        // Immediate check for suppression before animating
        if (HesnAccessibilityService.shouldSuppressOverlay(this)) {
            Log.d(TAG, "Overlay suppressed by Accessibility state at startCommand")
            stopSelf()
            return
        }
        
        // Container with back button handling and Global Swipe Gesture
        val container = object : android.widget.FrameLayout(applicationContext) {
            private var startX = 0f
            private var startY = 0f
            private var isTracking = false
            private val swipeThreshold by lazy { 
                applicationContext.resources.displayMetrics.widthPixels * 0.3f 
            }
            private val touchSlop by lazy {
                android.view.ViewConfiguration.get(applicationContext).scaledTouchSlop
            }

            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                // Intercept on ACTION_DOWN for instant response, dismiss on ACTION_UP
                if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                    if (event.action == KeyEvent.ACTION_DOWN) {
                        Log.d(TAG, "Back button down - preparing dismiss")
                        // Consume the down event
                        return true
                    } else if (event.action == KeyEvent.ACTION_UP) {
                        Log.d(TAG, "Back button up - dismissing immediately")
                        dismiss()
                        return true
                    }
                }
                return super.dispatchKeyEvent(event)
            }
            
            override fun dispatchTouchEvent(ev: android.view.MotionEvent): Boolean {
                when (ev.action) {
                    android.view.MotionEvent.ACTION_DOWN -> {
                        startX = ev.rawX
                        startY = ev.rawY
                        isTracking = false
                    }
                    android.view.MotionEvent.ACTION_MOVE -> {
                        val currentX = ev.rawX
                        val currentY = ev.rawY
                        val deltaX = startX - currentX // Positive if swiping Left
                        val deltaY = kotlin.math.abs(startY - currentY)
                        
                        if (!isTracking) {
                            // Check if we should start tracking (more horizontal than vertical, and moved past slop)
                            if (deltaX > touchSlop && deltaX > deltaY) {
                                isTracking = true
                                // Don't let children see this event anymore
                                ev.action = android.view.MotionEvent.ACTION_CANCEL
                                super.dispatchTouchEvent(ev)
                                return true
                            }
                        }
                        
                        if (isTracking) {
                            // Provide visual feedback (drag the view left)
                            // We move the container itself or children. Moving 'this' works well.
                            this.translationX = -deltaX
                            return true
                        }
                    }
                    android.view.MotionEvent.ACTION_UP, android.view.MotionEvent.ACTION_CANCEL -> {
                        if (isTracking) {
                            val deltaX = startX - ev.rawX
                            
                            if (ev.action == android.view.MotionEvent.ACTION_UP && deltaX > swipeThreshold) {
                                // Successful swipe
                                Log.d(TAG, "Global swipe committed: delta=$deltaX")
                                try {
                                    // SWAP: Swipe now means "Continue to App" (Dismiss overlay)
                                    recordInteraction(closedApp = false)
                                    dismiss()
                                } catch (e: Exception) {
                                    Log.e(TAG, "Error processing swipe action", e)
                                    animate().translationX(0f).setDuration(200).start()
                                }
                            } else {
                                // Snap back
                                animate().translationX(0f).setDuration(200).start()
                            }
                            isTracking = false
                            return true
                        }
                    }
                }
                // Pass through if not tracking
                return super.dispatchTouchEvent(ev)
            }
        }.apply {
            isFocusable = true
            isFocusableInTouchMode = true
        }
        
        // Window parameters
        val params = android.view.WindowManager.LayoutParams(
            android.view.WindowManager.LayoutParams.MATCH_PARENT,
            android.view.WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                android.view.WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                android.view.WindowManager.LayoutParams.TYPE_SYSTEM_ERROR
            },
            // FLAG_NOT_FOCUSABLE removed to allow key events (back button)
            // FLAG_NOT_TOUCH_MODAL allows touches outside to pass through
            android.view.WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            android.view.WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            android.view.WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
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
        
        return
    }
        
    /**
     * Helper to convert digits to Arabic numerals
     */
    private fun toArabicDigits(num: Int): String {
         return num.toString().map { 
             when(it) {
                 '0' -> '٠'; '1' -> '١'; '2' -> '٢'; '3' -> '٣'; '4' -> '٤';
                 '5' -> '٥'; '6' -> '٦'; '7' -> '٧'; '8' -> '٨'; '9' -> '٩';
                 else -> it
             }
         }.joinToString("")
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
        val categoryName: String = "",
        val categoryId: Int = 0, // [NEW] For time-based validation
        val adhkarId: Int = 0,  // Specific adhkar item ID for precise navigation
        val repeatCount: Int = 1,
        val currentCount: Int = 0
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
                    putExtra("adhkarId", currentAdhkarId)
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
     * Helper to get localized context based on app settings
     */
    private fun getLocalizedContext(context: Context): Context {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val langCode = prefs.getString("app_language", "ar") ?: "ar" // Default to Arabic
        val locale = java.util.Locale(langCode)
        java.util.Locale.setDefault(locale)
        
        val config = android.content.res.Configuration(context.resources.configuration)
        config.setLocale(locale)
        config.setLayoutDirection(locale)
        return context.createConfigurationContext(config)
    }

    /**
     * Get content from SQLite databases with metadata.
     * Updated to support Chunk-based reading.
     */
    private fun getContentFromDatabaseWithMetadata(context: Context): ContentWithMetadata {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val random = Random()
        
        val useQuran = random.nextBoolean()
        
        if (useQuran) {
            val quranIndex = try {
                prefs.getLong("flutter.quran_content_index", 0L).toInt()
            } catch (e: ClassCastException) {
                prefs.getInt("flutter.quran_content_index", 0)
            }
            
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
                        // 1. Get info for current position
                        val safeIndex = quranIndex % totalVerses
                        val cursor = db.rawQuery("SELECT SURA_num, AYA_num, chunks FROM $tableName LIMIT 1 OFFSET $safeIndex", null)
                        
                        var currSura = 1
                        var currAya = 1
                        var currChunk = 1
                        
                        if (cursor.moveToFirst()) {
                            currSura = cursor.getInt(0)
                            currAya = cursor.getInt(1)
                            // 'chunks' is passed as String or Int depending on schema update, safe to read as Int
                            currChunk = cursor.getInt(2)
                        }
                        cursor.close()
                        
                        // 2. Check if this is the last ayah of the current chunk
                        // Query the last ayah of this chunk
                        val lastAyahCursor = db.rawQuery(
                            "SELECT SURA_num, AYA_num FROM $tableName WHERE chunks = ? ORDER BY SURA_num DESC, AYA_num DESC LIMIT 1",
                            arrayOf(currChunk.toString())
                        )
                        var chunkLastSura = 0
                        var chunkLastAya = 0
                        if (lastAyahCursor.moveToFirst()) {
                            chunkLastSura = lastAyahCursor.getInt(0)
                            chunkLastAya = lastAyahCursor.getInt(1)
                        }
                        lastAyahCursor.close()
                        
                        // 3. Determine Target Chunk
                        var targetChunk = currChunk
                        if (currSura == chunkLastSura && currAya == chunkLastAya) {
                            // We are at the end of the current chunk -> Move to next
                            targetChunk = currChunk + 1
                        } else {
                            // We are in the middle (or start) -> Show current chunk to complete it
                            targetChunk = currChunk
                        }
                        
                        // 4. Fetch content for Target Chunk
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
                        
                             val isArabicList = prefs.getString("app_language", "ar") == "ar"
                             
                             while (contentCursor.moveToNext()) {
                                 /* Not needed with new formatting logic
                                 if (!hasContent) {
                                     firstSura = contentCursor.getInt(0)
                                     firstAya = contentCursor.getInt(1)
                                 }
                                 */
                                 // We always track first/last for metadata
                                 if (!hasContent) {
                                     firstSura = contentCursor.getInt(0)
                                     firstAya = contentCursor.getInt(1)
                                 }
                                 lastSura = contentCursor.getInt(0)
                                 lastAya = contentCursor.getInt(1)
                                 
                                 val textRaw = contentCursor.getString(2)
                                 // Strip existing numbers like "(1)" or "( ١ )" if present at the end
                                 val text = textRaw.replace(Regex("\\s*\\(\\d+\\)\\s*$"), "")
                                 
                                 val ayahNum = contentCursor.getInt(1)
                                 val numStr = if (isArabicList) toArabicDigits(ayahNum) else ayahNum.toString()
                                 
                                 // Append text and then number in ornate parentheses
                                 // \uFD3F = Ornate Right Parenthesis (looks like Left in RTL context: ﴿ )
                                 // \uFD3E = Ornate Left Parenthesis (looks like Right in RTL context: ﴾ )
                                 // Standard Quran usage: ﴿ NUMBER ﴾
                                 sb.append(text).append(" \uFD3F$numStr\uFD3E ")
                                 
                                 hasContent = true
                             }
                             contentCursor.close()
                             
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
                                     
                                     val ayahNum = retryCursor.getInt(1)
                                     val numStr = if (isArabicList) toArabicDigits(ayahNum) else ayahNum.toString()
                                     
                                     sb.append(text).append(" \uFD3F$numStr\uFD3E ")
                                     
                                     hasContent = true
                                 }
                                 retryCursor.close()
                             }
                             
                             db.close()
                             
                             if (hasContent) {
                                  // 5. Update Index to point to the LAST ayah of the displayed chunk
                                  // We need to find the absolute index (OFFSET) of (lastSura, lastAya)
                                  // Re-open DB slightly inefficient but safe
                                  val checkDb = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
                                  val countQuery = "SELECT COUNT(*) FROM $tableName WHERE (SURA_num < ?) OR (SURA_num = ? AND AYA_num <= ?)"
                                  val idxCursor = checkDb.rawQuery(countQuery, arrayOf(lastSura.toString(), lastSura.toString(), lastAya.toString()))
                                  var newIndex = quranIndex // Fallback
                                  if (idxCursor.moveToFirst()) {
                                      newIndex = (idxCursor.getLong(0) - 1).toInt()
                                  }
                                  idxCursor.close()
                                  checkDb.close()
                                  
                                  prefs.edit().putLong("flutter.quran_content_index", newIndex.toLong()).apply()
                                  
                                  // Moved isArabicList up
                                  val surahName = SurahNames.getName(firstSura, isArabicList)
                             
                             val refText = if (firstSura == lastSura) {
                                 val firstAyaStr = toArabicDigits(firstAya)
                                 val lastAyaStr = toArabicDigits(lastAya)
                                 if (isArabicList) "سورة $surahName : $firstAyaStr-$lastAyaStr"
                                 else "Surah $surahName : $firstAya-$lastAya"
                             } else {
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
                                 val favIndex = prefs.getLong("flutter.favorites_content_index", 0L).toInt()
                                 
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
                                         // Category ID might be 1 or 2, but since we are in off-season and showing favorites,
                                         // we should force it to 0 or another value to avoid the button being hidden?
                                         // Actually, if it IS a Morning Adhkar favored, but shown at night via Favorites,
                                         // we probably want to allow it.
                                         // But renderOverlayContent hides button based on Cat ID.
                                         // Let's keep the real Category ID. If the user favorited a Morning Adhkar, 
                                         // and views it at Night, the "Keep Reading" button (link to Morning Adhkar) 
                                         // might be confusing if checks strict time logic.
                                         // However, for now, let's respect the data.
                                         val categoryId = if (catIdIdx != -1) cursor.getInt(catIdIdx) else 0 
                                         
                                         val category = if (categoryIdx != -1) cursor.getString(categoryIdx) ?: "أذكار" else "أذكار"
                                         cursor.close()
                                         
                                         if (text.isNotEmpty()) {
                                             prefs.edit().putLong("flutter.favorites_content_index", (favIndex + 1).toLong()).apply()
                                             
                                              // Load current count...
                                             var currentCount = 0
                                             try {
                                                 val countersJson = prefs.getString("flutter.adhkar_counters_json", "{}") ?: "{}"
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
                            SELECT a.id, a.arabic_text, a.category_id, c.name_ar 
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
                                     prefs.edit().putLong("flutter.hisn_content_index", (currentOffset + 1).toLong()).apply()
                                     
                                     var currentCount = 0
                                     try {
                                         val countersJson = prefs.getString("flutter.adhkar_counters_json", "{}") ?: "{}"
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
                            SELECT a.id, a.arabic_text, a.category_id, c.name_ar 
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
                                 prefs.edit().putLong("flutter.hisn_content_index", (hisnIndex + 1).toLong()).apply()
                                 
                                 var currentCount = 0
                                 try {
                                     val countersJson = prefs.getString("flutter.adhkar_counters_json", "{}") ?: "{}"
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
                                
                                val appLang = prefs.getString("app_language", "ar") ?: "ar" 
                                val isArabic = appLang == "ar"
                                
                                val ref = if (isArabic) {
                                    val sId = toArabicDigits(surahId)
                                    val vId = toArabicDigits(verseId)
                                    "سورة $sId:$vId" 
                                } else "Surah $surahId:$verseId"
                                
                                cursor.close()
                                db.close()
                                
                                // Increment Quran index for next time
                                prefs.edit().putLong("flutter.quran_content_index", (quranIndex + 1).toLong()).apply()
                                
                                return Pair(text, if (isArabic) "$ref (القرآن)" else "$ref (Quran)")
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
                                
                               return Pair(text, getLocalizedContext(context).getString(R.string.hisn_ul_muslim))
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
        // Prevent duplicate dismiss calls
        if (dismissInProgress) {
            Log.d(TAG, "Dismiss already in progress, ignoring")
            return
        }
        dismissInProgress = true
        
        // Notify HesnMonitorService IMMEDIATELY to prevent re-trigger
        try {
            val dismissIntent = Intent(ACTION_OVERLAY_DISMISSED)
            dismissIntent.setPackage(packageName)  // Ensure broadcast goes to our app
            sendBroadcast(dismissIntent)
            Log.d(TAG, "Sent overlay dismissed broadcast")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending dismiss broadcast", e)
        }
        
        // Instant removal - no animation to prevent flicker
        try {
            val view = overlayView
            overlayView = null
            
            if (view != null) {
                view.alpha = 0f  // Make invisible instantly before removal
                windowManager?.removeView(view)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error removing overlay view", e)
        }
        
        dismissInProgress = false
        stopSelf()
    }
    
    // Instant dismiss for navigation to prevent any visible flicker
    private fun dismissInstant() {
        if (dismissInProgress) {
            return
        }
        dismissInProgress = true
        
        // Notify HesnMonitorService IMMEDIATELY
        try {
            val dismissIntent = Intent(ACTION_OVERLAY_DISMISSED)
            dismissIntent.setPackage(packageName)  // Ensure broadcast goes to our app
            sendBroadcast(dismissIntent)
            Log.d(TAG, "Sent overlay dismissed broadcast (instant)")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending dismiss broadcast", e)
        }
        
        try {
            val view = overlayView
            overlayView = null
            
            if (view != null) {
                view.alpha = 0f  // Make invisible instantly before removal
                // No animation - instant removal
                windowManager?.removeView(view)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error removing overlay instantly", e)
        }
        
        dismissInProgress = false
        stopSelf()
    }


    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Overlay Service",
                NotificationManager.IMPORTANCE_MIN
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        val notificationIntent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            notificationIntent,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection")
            .setContentText("Intervention active")
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setContentIntent(pendingIntent)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setSilent(true)
            .setShowWhen(false)
            .build()
    }

    private fun renderOverlayContent(container: android.widget.FrameLayout, contentData: ContentWithMetadata) {
        val isQuran = contentData.contentType == "quran"
        val arabicText = if (isQuran) {
            contentData.arabicText 
        } else {
            contentData.arabicText.replace("(", "").replace(")", "")
        }
        val referenceText = contentData.reference.replace("(", "").replace(")", "") // Keep reference clean if needed, or remove suppression here too checks
        currentContentType = contentData.contentType
        currentSurahId = contentData.surahId
        currentAyahNum = contentData.ayahNum
        currentCategoryName = contentData.categoryName
        currentAdhkarId = contentData.adhkarId
        
        Log.d(TAG, "Setting navigation data: type=$currentContentType, cat=$currentCategoryName, adhkarId=$currentAdhkarId, surah=$currentSurahId")
        
        // ===== SCREEN METRICS FOR RESPONSIVE SIZING =====
        val displayMetrics = applicationContext.resources.displayMetrics
        val density = displayMetrics.density
        val screenWidth = displayMetrics.widthPixels
        val screenHeight = displayMetrics.heightPixels
        
        // Helper function to convert dp to pixels
        fun dp(value: Int): Int = (value * density).toInt()
        fun dpf(value: Float): Float = value * density
        

        val localizedContext = getLocalizedContext(applicationContext)

        // Determine content type and locale
        // isQuran is already determined at the top
        
        // Use the preference-based locale logic
        val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val appLang = prefs.getString("app_language", "ar") ?: "ar"
        val isArabic = appLang == "ar"
        
        // ===== PREMIUM COLOR PALETTE =====
        val primaryGradientStart = if (isQuran) "#0D1B2A" else "#071210"
        val primaryGradientMid = if (isQuran) "#152238" else "#0E1F1A"
        val primaryGradientEnd = if (isQuran) "#1B263B" else "#162922"
        val accentColor = if (isQuran) "#64B5F6" else "#4DB6AC"
        val accentColorDim = if (isQuran) "#3D8BC9" else "#2E9A8A"
        val accentColorGlow = if (isQuran) "#2064B5F6" else "#204DB6AC"
        val glassColor = "#12FFFFFF"
        val glassBorderColor = "#20FFFFFF"
        val cardGlassColor = "#15FFFFFF"
        val successColor = "#4CAF50"
        val goldColor = "#FFD700"
        
        // Dynamic icon based on content type
        val iconResource = if (isQuran) R.drawable.ic_overlay_quran else R.drawable.ic_overlay_moon
        
        // Dynamic text sizing based on content length and screen size
        val textLength = arabicText.length
        val baseTextSize = when {
            textLength < 50 -> 24f
            textLength < 100 -> 20f
            textLength < 200 -> 17f
            textLength < 350 -> 15f
            else -> 13f
        }
        // Scale based on screen width (reference: 360dp)
        val textScaleFactor = (screenWidth / density / 360f).coerceIn(0.85f, 1.3f)
        val dynamicTextSize = baseTextSize * textScaleFactor
        
        // ===== ANIMATED BACKGROUND LAYER =====
        container.background = android.graphics.drawable.GradientDrawable(
            android.graphics.drawable.GradientDrawable.Orientation.TL_BR,
            intArrayOf(
                android.graphics.Color.parseColor(primaryGradientStart),
                android.graphics.Color.parseColor(primaryGradientMid),
                android.graphics.Color.parseColor(primaryGradientEnd)
            )
        )

        
        // ===== FLOATING PARTICLES LAYER =====
        val particlesContainer = android.widget.FrameLayout(applicationContext).apply {
            layoutParams = android.widget.FrameLayout.LayoutParams(
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT
            )
        }
        
        // Create floating particles
        val random = java.util.Random()
        // Reduced particle count for better performance/less lag
        val particleCount = 4
        for (i in 0 until particleCount) {
            val particleSize = dp(random.nextInt(6) + 3)
            val startX = random.nextInt(screenWidth)
            val startY = random.nextInt(screenHeight)
            val particleAlpha = random.nextFloat() * 0.15f + 0.05f
            
            val particle = android.view.View(applicationContext).apply {
                layoutParams = android.widget.FrameLayout.LayoutParams(particleSize, particleSize).apply {
                    leftMargin = startX
                    topMargin = startY
                }
                background = android.graphics.drawable.GradientDrawable().apply {
                    shape = android.graphics.drawable.GradientDrawable.OVAL
                    setColor(android.graphics.Color.parseColor(accentColor))
                }
                alpha = particleAlpha
            }
            particlesContainer.addView(particle)
            
            // Animate particle floating up slowly
            val floatDuration = (random.nextInt(8000) + 12000).toLong()
            val floatDistance = screenHeight * (random.nextFloat() * 0.3f + 0.2f)
            
            android.animation.ObjectAnimator.ofFloat(particle, "translationY", 0f, -floatDistance).apply {
                duration = floatDuration
                repeatMode = android.animation.ObjectAnimator.REVERSE
                repeatCount = android.animation.ObjectAnimator.INFINITE
                interpolator = android.view.animation.AccelerateDecelerateInterpolator()
                startDelay = random.nextInt(3000).toLong()
                start()
            }
            
            // Subtle horizontal drift
            android.animation.ObjectAnimator.ofFloat(particle, "translationX", 0f, dpf((random.nextInt(60) - 30).toFloat())).apply {
                duration = floatDuration + 2000
                repeatMode = android.animation.ObjectAnimator.REVERSE
                repeatCount = android.animation.ObjectAnimator.INFINITE
                interpolator = android.view.animation.AccelerateDecelerateInterpolator()
                startDelay = random.nextInt(2000).toLong()
                start()
            }
            
            // Alpha pulse
            android.animation.ObjectAnimator.ofFloat(particle, "alpha", particleAlpha * 0.5f, particleAlpha * 1.5f).apply {
                duration = (random.nextInt(3000) + 2000).toLong()
                repeatMode = android.animation.ObjectAnimator.REVERSE
                repeatCount = android.animation.ObjectAnimator.INFINITE
                startDelay = random.nextInt(1000).toLong()
                start()
            }
        }
        
        container.addView(particlesContainer)
        
        // ===== MAIN SCROLLVIEW =====
        val scrollView = android.widget.ScrollView(applicationContext).apply {
            layoutParams = android.widget.FrameLayout.LayoutParams(
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT
            )
            isFillViewport = true
            isVerticalScrollBarEnabled = false
        }
        
        // ===== MAIN CONTENT LAYOUT =====
        val horizontalPadding = dp(24)
        val content = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(horizontalPadding, dp(48), horizontalPadding, dp(32))
        }
        
        // ===== DECORATIVE TOP PILL =====
        // content.addView(android.view.View(applicationContext).apply {
        //     layoutParams = android.widget.LinearLayout.LayoutParams(dp(48), dp(4)).apply {
        //         gravity = Gravity.CENTER
        //         bottomMargin = dp(32)
        //     }
        //     background = android.graphics.drawable.GradientDrawable().apply {
        //         setColor(android.graphics.Color.parseColor("#40FFFFFF"))
        //         cornerRadius = dpf(4f)
        //     }
        // })
        
        // ===== COMPACT TITLE WITH INLINE ICON =====
        val titleText = if (isQuran) "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ" else ""
        val titleRow = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                // bottomMargin = dp(8)
                topMargin = dp(70)
            }
        }
        
        // Small icon
        // titleRow.addView(android.widget.ImageView(applicationContext).apply {
        //     setImageResource(iconResource)
        //     layoutParams = android.widget.LinearLayout.LayoutParams(dp(28), dp(28)).apply {
        //         marginEnd = dp(10)
        //         gravity = Gravity.CENTER_VERTICAL
        //     }
        //     scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        // })
        
        // Title text
        titleRow.addView(android.widget.TextView(applicationContext).apply {
            text = titleText
            setTextColor(android.graphics.Color.parseColor("#D0FFFFFF"))
            textSize = 15f * textScaleFactor
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.SERIF, android.graphics.Typeface.BOLD)
            letterSpacing = 0.04f
        })
        
        content.addView(titleRow)
        
        // ===== GLASSMORPHISM CONTENT CARD =====
        val cardContainer = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(20), dp(20), dp(20))
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                bottomMargin = dp(20)
                topMargin = dp(10)
            }
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor(cardGlassColor))
                cornerRadius = dpf(24f)
                setStroke(dp(1), android.graphics.Color.parseColor(glassBorderColor))
            }
            elevation = dpf(6f)
        }
        
        // Arabic text
        cardContainer.addView(android.widget.TextView(applicationContext).apply {
            text = arabicText
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = dynamicTextSize
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(dp(8), dp(8), dp(8), dp(16))
            setLineSpacing(dpf(8f), 1.35f)
        })
        
        // Gradient divider
        cardContainer.addView(android.view.View(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(dp(80), dp(2)).apply {
                gravity = Gravity.CENTER
                topMargin = dp(8)
                bottomMargin = dp(12)
            }
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(
                    android.graphics.Color.TRANSPARENT,
                    android.graphics.Color.parseColor(accentColor),
                    android.graphics.Color.TRANSPARENT
                )
            )
        })
        
        // Reference text
        cardContainer.addView(android.widget.TextView(applicationContext).apply {
            text = referenceText
            setTextColor(android.graphics.Color.parseColor(accentColor))
            textSize = 11f * textScaleFactor
            gravity = Gravity.CENTER
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.SANS_SERIF, android.graphics.Typeface.BOLD)
            letterSpacing = 0.06f
        })
        
        // ===== PROGRESS TRACKER (NEW FEATURE) =====
        if (!isQuran && contentData.repeatCount > 1) {
            val progressContainer = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    topMargin = dp(16)
                    bottomMargin = dp(8)
                }
            }

            // Circular Progress Background
            val progressSize = dp(60)
            val progressView = android.widget.FrameLayout(applicationContext).apply {
                layoutParams = android.widget.LinearLayout.LayoutParams(progressSize, progressSize)
                
                // Click to increment
                isClickable = true
                isFocusable = true
                
                background = android.graphics.drawable.GradientDrawable().apply {
                    shape = android.graphics.drawable.GradientDrawable.OVAL
                    setColor(android.graphics.Color.parseColor("#15FFFFFF"))
                    setStroke(dp(2), android.graphics.Color.parseColor("#30FFFFFF"))
                }
            }

            // Progress Text
            val progressText = android.widget.TextView(applicationContext).apply {
                text = "${contentData.currentCount}/${contentData.repeatCount}"
                setTextColor(android.graphics.Color.parseColor(goldColor))
                textSize = 16f
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                layoutParams = android.widget.FrameLayout.LayoutParams(
                    android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                    android.widget.FrameLayout.LayoutParams.MATCH_PARENT
                )
            }
            
            progressView.addView(progressText)
            
            // Helper to update progress
            var currentCount = contentData.currentCount
            val targetCount = contentData.repeatCount
            
            // Handle Increment
            progressView.setOnClickListener {
                if (currentCount < targetCount) {
                    currentCount++
                    progressText.text = "$currentCount/$targetCount"
                    
                    // Visual feedback
                    progressView.animate().scaleX(0.9f).scaleY(0.9f).setDuration(50).withEndAction {
                        progressView.animate().scaleX(1f).scaleY(1f).setDuration(100).start()
                    }.start()
                    
                    if (currentCount == targetCount) {
                        progressText.setTextColor(android.graphics.Color.parseColor(successColor))
                        progressView.background = android.graphics.drawable.GradientDrawable().apply {
                            shape = android.graphics.drawable.GradientDrawable.OVAL
                            setColor(android.graphics.Color.parseColor("#204CAF50"))
                            setStroke(dp(2), android.graphics.Color.parseColor(successColor))
                        }
                    }

                    // Save to SharedPreferences
                    Thread {
                        try {
                            val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                            val countersJson = prefs.getString("flutter.adhkar_counters_json", "{}") ?: "{}"
                            val countersMap = JSONObject(countersJson)
                            countersMap.put("adhkar_${contentData.adhkarId}", currentCount)
                            prefs.edit().putString("flutter.adhkar_counters_json", countersMap.toString()).apply()
                            Log.d(TAG, "Adhkar progress updated: adhkar_${contentData.adhkarId} = $currentCount")
                            
                            // Also update legacy/stats if needed (but we have separate stats for that)
                        } catch (e: Exception) {
                            Log.e(TAG, "Error saving adhkar progress", e)
                        }
                    }.start()
                } else {
                     // Already done - visual bump
                     progressView.animate().rotation(10f).setDuration(50).withEndAction {
                         progressView.animate().rotation(0f).setDuration(50).start()
                     }.start()
                }
            }

            // Label
            val labelText = android.widget.TextView(applicationContext).apply {
                text = if (isArabic) "التكرار" else "Repetition"
                setTextColor(android.graphics.Color.parseColor("#A0FFFFFF"))
                textSize = 12f
                gravity = Gravity.CENTER
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    marginStart = dp(12)
                }
            }
            
            progressContainer.addView(progressView)
            progressContainer.addView(labelText)
            
            cardContainer.addView(progressContainer)
        }
        
        content.addView(cardContainer)
        

        
        // ===== MISSED PRAYERS SECTION =====
        if (missedPrayersList.isNotEmpty()) {
            val prayersContainer = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    bottomMargin = dp(24)
                }
                background = android.graphics.drawable.GradientDrawable().apply {
                    setColor(android.graphics.Color.parseColor(cardGlassColor))
                    cornerRadius = dpf(24f)
                    setStroke(dp(1), android.graphics.Color.parseColor("#40FFD700")) // Subtle gold border for importance
                }
                setPadding(dp(20), dp(16), dp(20), dp(16))
            }

            val prayerHeaderText = if (isArabic) "صلوات فائتة" else "Missed Prayers"
            prayersContainer.addView(android.widget.TextView(applicationContext).apply {
                text = prayerHeaderText
                setTextColor(android.graphics.Color.parseColor(goldColor))
                textSize = 14f * textScaleFactor
                gravity = Gravity.CENTER
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, 0, 0, dp(16))
                letterSpacing = 0.03f
            })

            val prefs = applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val today = java.time.LocalDate.now().toString()
            
            val arabicNames = mapOf("Fajr" to "الفجر", "Dhuhr" to "الظهر", "Asr" to "العصر", "Maghrib" to "المغرب", "Isha" to "العشاء")

            val rowsContainer = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                )
            }

            val totalPrayers = missedPrayersList.size
            val splitIndex = (totalPrayers + 1) / 2
            
            var currentRow = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.HORIZONTAL
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    if (totalPrayers > splitIndex) bottomMargin = dp(8)
                }
                weightSum = if (totalPrayers < splitIndex) totalPrayers.toFloat() else splitIndex.toFloat()
            }
            rowsContainer.addView(currentRow)

            var index = 0
            for ((pName, _) in missedPrayersList) {
                if (index == splitIndex) {
                    currentRow = android.widget.LinearLayout(applicationContext).apply {
                        orientation = android.widget.LinearLayout.HORIZONTAL
                        layoutParams = android.widget.LinearLayout.LayoutParams(
                            android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                            android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                        )
                        weightSum = (totalPrayers - splitIndex).toFloat()
                    }
                    rowsContainer.addView(currentRow)
                }

                val displayName = if (isArabic) "صليت ${arabicNames[pName] ?: pName}" else "$pName"
            
                // Item Container
                val itemContainer = android.widget.LinearLayout(applicationContext).apply {
                    orientation = android.widget.LinearLayout.HORIZONTAL
                    layoutParams = android.widget.LinearLayout.LayoutParams(
                        0,
                        android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                        1.0f
                    ).apply {
                        val isFirstInRow = (index == 0 || index == splitIndex)
                        if (!isFirstInRow) marginStart = dp(6)
                    }
                    background = android.graphics.drawable.GradientDrawable().apply {
                        setColor(android.graphics.Color.parseColor("#10FFD700")) 
                        cornerRadius = dpf(12f)
                    }
                    setPadding(dp(4), dp(8), dp(4), dp(8))
                    gravity = Gravity.CENTER
                }

                val pCheckBox = android.widget.CheckBox(applicationContext).apply {
                    text = displayName
                    setTextColor(android.graphics.Color.WHITE)
                    textSize = 12f * textScaleFactor
                    buttonTintList = android.content.res.ColorStateList.valueOf(android.graphics.Color.parseColor(goldColor))
                    layoutParams = android.widget.LinearLayout.LayoutParams(
                         android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                         android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                    )
                    
                    setOnCheckedChangeListener { _, isChecked ->
                        if (isChecked) {
                            try {
                                prefs.edit().putBoolean("flutter.prayer_completed_${today}_${pName.lowercase()}", true).apply()
                                paintFlags = paintFlags or android.graphics.Paint.STRIKE_THRU_TEXT_FLAG
                                setTextColor(android.graphics.Color.parseColor("#70FFFFFF"))
                            } catch (e: Exception) {
                                Log.e(TAG, "Error marking prayer complete", e)
                            }
                        }
                    }
                }
                itemContainer.addView(pCheckBox)
                currentRow.addView(itemContainer)
                index++
            }
            
            prayersContainer.addView(rowsContainer)
            
            content.addView(prayersContainer)
        }
        
        // // ===== SPACER =====
        // content.addView(android.widget.Space(applicationContext).apply {
        //     layoutParams = android.widget.LinearLayout.LayoutParams(
        //         android.widget.LinearLayout.LayoutParams.MATCH_PARENT, dp(16)
        //     )
        // })
        
        // // ===== BUTTON HEIGHT (responsive) =====
        // val buttonHeight = dp(56)
        // val buttonCornerRadius = dpf(20f)
        

        
        // // ===== PREMIUM BUTTON: CLOSE AND RETURN =====
        // content.addView(android.widget.Button(applicationContext).apply {
        //     text = getString(R.string.close_and_return)
        //     // Use lighter green text for better contrast on dark glass
        //     setTextColor(android.graphics.Color.parseColor("#B9F6CA")) 
        //     textSize = 15f * textScaleFactor
        //     isAllCaps = false
        //     letterSpacing = 0.04f
        //     layoutParams = android.widget.LinearLayout.LayoutParams(
        //         android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
        //         buttonHeight
        //     ).apply {
        //         bottomMargin = dp(24)
        //     }
            
        //     background = android.graphics.drawable.GradientDrawable().apply {
        //         // Glassy background instead of solid color
        //         setColor(android.graphics.Color.parseColor("#15FFFFFF")) 
        //         cornerRadius = buttonCornerRadius
        //         // Success color stroke
        //         setStroke(dp(1), android.graphics.Color.parseColor(successColor))
        //     }
            
        //     elevation = dpf(0f) // Flat for secondary action
        //     stateListAnimator = null
            
        //     setOnClickListener {
        //         recordInteraction(closedApp = true)
        //         val homeIntent = Intent(Intent.ACTION_MAIN).apply {
        //             addCategory(Intent.CATEGORY_HOME)
        //             flags = Intent.FLAG_ACTIVITY_NEW_TASK
        //         }
        //         startActivity(homeIntent)
        //         dismiss()
        
        scrollView.addView(content)
        container.addView(scrollView)
        
        // ===== KEEP READING BUTTON (Top Right) =====
        // STRICT LOGIC:
        // 1. Quran -> Always Visible
        // 2. Morning Adhkar (Cat 1) -> Visible ONLY between Fajr and Dhuhr
        // 3. Evening Adhkar (Cat 2) -> Visible ONLY between Asr and Maghrib
        // 4. Others -> Hidden
        
        var showKeepReading = false
        
        if (isQuran) {
            showKeepReading = true
        } else {
            // Check Adhkar Category Time constraints
            val catId = contentData.categoryId
            if (catId == 1 || catId == 2) {
                // Get Prayer Times
                val pFajr = prefs.getLong(Constants.PrayerKeys.FAJR, 0L)
                val pDhuhr = prefs.getLong(Constants.PrayerKeys.DHUHR, 0L)
                val pAsr = prefs.getLong(Constants.PrayerKeys.ASR, 0L)
                val pMaghrib = prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L)
                
                val now = System.currentTimeMillis()
                
                if (catId == 1) {
                    // Morning: Fajr <= Now < Dhuhr
                    if (pFajr > 0 && pDhuhr > 0 && now >= pFajr && now < pDhuhr) {
                        showKeepReading = true
                    }
                } else if (catId == 2) {
                    // Evening: Asr <= Now < Maghrib
                    if (pAsr > 0 && pMaghrib > 0 && now >= pAsr && now < pMaghrib) {
                        showKeepReading = true
                    }
                }
            }
        }
        
        if (showKeepReading) {
            container.addView(android.widget.TextView(applicationContext).apply {
                text = localizedContext.getString(R.string.keep_reading)
                setTextColor(android.graphics.Color.parseColor("#ffffffff"))
                textSize = 16f * textScaleFactor
                isClickable = true
                setPadding(dp(16), dp(16), dp(16), dp(16))
                layoutParams = android.widget.FrameLayout.LayoutParams(
                    android.widget.FrameLayout.LayoutParams.WRAP_CONTENT,
                    android.widget.FrameLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    gravity = Gravity.TOP or Gravity.END
                    topMargin = dp(30)
                    marginEnd = dp(8)
                }
                
                setOnClickListener {
                    // SWAP: Button now means "Keep Reading Content" (Navigate to app)
                    recordInteraction(closedApp = true)
                    // Fix navigation flicker: Navigate first, then dismiss after delay
                    navigateToContent()
                    android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                        dismiss()
                    }, 500)
                }
            })
        }
    } // End of renderOverlayContent
    
    /**
     * Helper to fetch Quran content.
     * Returns null if database missing or error.
     */
    private fun fetchQuranContent(context: Context, prefs: SharedPreferences): ContentWithMetadata? {
        // NOTE: No recursive call here! The logic is self-contained below.
        
        // ==========================================
        // QURAN LOGIC
        // ==========================================
        val quranIndex = try {
            prefs.getLong("flutter.quran_content_index", 0L).toInt()
        } catch (e: ClassCastException) {
            prefs.getInt("flutter.quran_content_index", 0)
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
                    
                    // We need to determine the CHUNK for this ayah index.
                    // 1. Find the chunk ID for the ayah at offset $safeIndex.
                    // OFFSET $safeIndex is the linearized index.
                    // Ideally we query by OFFSET, but SQLite OFFSET is slow for large values? No, it's fine.
                    // But our table structure might not have linearized ID easily matching OFFSET if IDs skip?
                    // "ALL" table usually has sequential IDs?
                    // Let's use LIMIT 1 OFFSET $safeIndex to find the target row.
                    
                    val tableName = "`ALL`" // Use backticks for table named ALL
                    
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
                        // 'chunks' is passed as String or Int depending on schema update, safe to read as Int
                        val chunkIdx = cursor.getColumnIndex("chunks")
                        if (chunkIdx != -1) {
                             currChunk = cursor.getInt(chunkIdx)
                        }
                    }
                    cursor.close()
                    
                    // 2. Check if this is the last ayah of the current chunk
                    // Query the last ayah of this chunk
                    val lastAyahCursor = db.rawQuery(
                        "SELECT SURA_num, AYA_num FROM $tableName WHERE chunks = ? ORDER BY SURA_num DESC, AYA_num DESC LIMIT 1",
                        arrayOf(currChunk.toString())
                    )
                    var chunkLastSura = 0
                    var chunkLastAya = 0
                    if (lastAyahCursor.moveToFirst()) {
                        chunkLastSura = lastAyahCursor.getInt(0)
                        chunkLastAya = lastAyahCursor.getInt(1)
                    }
                    lastAyahCursor.close()
                    
                    // 3. Determine Target Chunk
                    var targetChunk = currChunk
                    if (currSura == chunkLastSura && currAya == chunkLastAya) {
                        // We are at the end of the current chunk -> Move to next
                        targetChunk = currChunk + 1
                    } else {
                        // We are in the middle (or start) -> Show current chunk to complete it
                        targetChunk = currChunk
                    }
                    
                    // 4. Fetch content for Target Chunk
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
                    
                    while (contentCursor.moveToNext()) {
                        if (!hasContent) {
                            firstSura = contentCursor.getInt(0)
                            firstAya = contentCursor.getInt(1)
                        }
                        lastSura = contentCursor.getInt(0)
                        lastAya = contentCursor.getInt(1)
                        
                        val text = contentCursor.getString(2)
                        if (hasContent) sb.append(" \u06DD ") // Ayah separator
                        sb.append(text)
                        hasContent = true
                    }
                    contentCursor.close()
                    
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
                            val text = retryCursor.getString(2)
                            if (hasContent) sb.append(" \u06DD ") 
                            sb.append(text)
                            hasContent = true
                        }
                        retryCursor.close()
                    }
                    
                    db.close()
                    
                    if (hasContent) {
                         // 5. Update Index to point to the LAST ayah of the displayed chunk
                         // We need to find the absolute index (OFFSET) of (lastSura, lastAya)
                         val checkDb = SQLiteDatabase.openDatabase(quranDb.path, null, SQLiteDatabase.OPEN_READONLY)
                         val countQuery = "SELECT COUNT(*) FROM $tableName WHERE (SURA_num < ?) OR (SURA_num = ? AND AYA_num <= ?)"
                         val idxCursor = checkDb.rawQuery(countQuery, arrayOf(lastSura.toString(), lastSura.toString(), lastAya.toString()))
                         var newIndex = quranIndex // Fallback
                         if (idxCursor.moveToFirst()) {
                             newIndex = (idxCursor.getLong(0) - 1).toInt()
                         }
                         idxCursor.close()
                         checkDb.close()
                         
                         prefs.edit().putLong("flutter.quran_content_index", newIndex.toLong()).apply()
                         
                         val isArabic = java.util.Locale.getDefault().language == "ar"
                         val surahName = SurahNames.getName(firstSura, isArabic)
                         
                         return ContentWithMetadata(
                             arabicText = sb.toString(),
                             reference = "$surahName ($firstSura:$firstAya-$lastAya)",
                             contentType = "quran",
                             surahId = firstSura,
                             ayahNum = lastAya // Navigate to END of chunk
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