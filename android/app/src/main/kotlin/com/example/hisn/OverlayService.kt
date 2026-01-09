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

class OverlayService : Service() {

    companion object {
        private const val TAG = "OverlayService"
        private const val CHANNEL_ID = "overlay_channel"
        private const val NOTIFICATION_ID = 2001
        
        // Static cache for content items - loaded once, reused forever
        private var cachedContent: List<Pair<String, String>>? = null
        private var isPreloading = false
        
        /**
         * Preload content in background thread. Call this when monitor service starts.
         */
        fun preloadContent(context: Context) {
            if (cachedContent != null || isPreloading) return
            isPreloading = true
            
            Thread {
                try {
                    Log.d(TAG, "Preloading content in background...")
                    val startTime = System.currentTimeMillis()
                    val allTexts = mutableListOf<Pair<String, String>>()
                    
                    // Load from hisnulmuslim.json
                    try {
                        val hisnStream = context.assets.open("flutter_assets/assets/content/hisnulmuslim.json")
                        val hisnJson = hisnStream.bufferedReader().use { it.readText() }
                        val textArrayPattern = Regex("\"text\"\\s*:\\s*\\[([^\\]]+)\\]")
                        val textItemPattern = Regex("\"([^\"]+)\"")
                        
                        textArrayPattern.findAll(hisnJson).forEach { match ->
                            val textArrayContent = match.groupValues[1]
                            textItemPattern.findAll(textArrayContent).forEach { textMatch ->
                                val arabicText = textMatch.groupValues[1]
                                if (arabicText.isNotBlank() && arabicText.length > 10) {
                                    allTexts.add(Pair(arabicText, "Hisn ul-Muslim"))
                                }
                            }
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Error preloading hisnulmuslim.json", e)
                    }
                    
                    // Load from quran.json
                    try {
                        val quranStream = context.assets.open("flutter_assets/assets/content/quran.json")
                        val quranJson = quranStream.bufferedReader().use { it.readText() }
                        val versePattern = Regex("\"text\"\\s*:\\s*\"([^\"]+)\"")
                        
                        versePattern.findAll(quranJson).forEach { verseMatch ->
                            val verseText = verseMatch.groupValues[1]
                            if (verseText.isNotBlank() && verseText.length > 5 && 
                                verseText.any { it in '\u0600'..'\u06FF' }) {
                                allTexts.add(Pair(verseText, "Quran"))
                            }
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Error preloading quran.json", e)
                    }
                    
                    cachedContent = allTexts
                    val elapsed = System.currentTimeMillis() - startTime
                    Log.d(TAG, "Preloaded ${allTexts.size} items in ${elapsed}ms")
                } catch (e: Exception) {
                    Log.e(TAG, "Error during preload", e)
                } finally {
                    isPreloading = false
                }
            }.start()
        }
        
        /**
         * Get content for display from cache. Called by HesnMonitorService.
         * Returns Pair(arabicText, reference)
         */
        fun getContentForDisplay(context: Context): Pair<String, String> {
            // Ensure content is loaded
            if (cachedContent == null || cachedContent!!.isEmpty()) {
                // Synchronous fallback if not preloaded
                Log.d(TAG, "Content not preloaded, loading synchronously...")
                preloadContentSync(context)
            }
            
            if (cachedContent != null && cachedContent!!.isNotEmpty()) {
                // Get index from SharedPreferences
                val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val currentIndex = prefs.getLong("flutter.content_index", 0L).toInt()
                val safeIndex = currentIndex % cachedContent!!.size
                
                // Increment index for next time
                prefs.edit().putLong("flutter.content_index", (currentIndex + 1).toLong()).apply()
                
                Log.d(TAG, "Returning content at index $safeIndex")
                return cachedContent!![safeIndex]
            }
            
            return Pair("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", "Fallback")
        }
        
        /**
         * Synchronous content loading for fallback.
         */
        private fun preloadContentSync(context: Context) {
            try {
                val allTexts = mutableListOf<Pair<String, String>>()
                
                // Load from hisnulmuslim.json
                val hisnStream = context.assets.open("flutter_assets/assets/content/hisnulmuslim.json")
                val hisnJson = hisnStream.bufferedReader().use { it.readText() }
                val textArrayPattern = Regex("\"text\"\\s*:\\s*\\[([^\\]]+)\\]")
                val textItemPattern = Regex("\"([^\"]+)\"")
                
                textArrayPattern.findAll(hisnJson).forEach { match ->
                    val textArrayContent = match.groupValues[1]
                    textItemPattern.findAll(textArrayContent).forEach { textMatch ->
                        val arabicText = textMatch.groupValues[1]
                        if (arabicText.isNotBlank() && arabicText.length > 10) {
                            allTexts.add(Pair(arabicText, "Hisn ul-Muslim"))
                        }
                    }
                }
                
                // Load from quran.json
                val quranStream = context.assets.open("flutter_assets/assets/content/quran.json")
                val quranJson = quranStream.bufferedReader().use { it.readText() }
                val versePattern = Regex("\"text\"\\s*:\\s*\"([^\"]+)\"")
                
                versePattern.findAll(quranJson).forEach { verseMatch ->
                    val verseText = verseMatch.groupValues[1]
                    if (verseText.isNotBlank() && verseText.length > 5 && 
                        verseText.any { it in '\u0600'..'\u06FF' }) {
                        allTexts.add(Pair(verseText, "Quran"))
                    }
                }
                
                cachedContent = allTexts
                Log.d(TAG, "Sync loaded ${allTexts.size} items")
            } catch (e: Exception) {
                Log.e(TAG, "Error in sync load", e)
            }
        }
        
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
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }
    
    /**
     * Record user interaction with overlay and update statistics.
     * @param closedApp true if user chose to close the app, false if they continued
     */
    private fun recordInteraction(closedApp: Boolean, contentId: String = "unknown") {
        try {
            val prefs = applicationContext.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            
            // Load current stats from JSON stored in SharedPreferences
            val statsJson = prefs.getString("flutter.user_stats", null)
            val stats = if (statsJson != null) {
                parseStatsFromJson(statsJson)
            } else {
                // Create initial stats
                mutableMapOf(
                    "totalInterruptions" to 0,
                    "timesClosedApp" to 0,
                    "timesContinued" to 0,
                    "weeklyData" to mutableMapOf<String, Int>(),
                    "weeklyClosedData" to mutableMapOf<String, Int>()
                )
            }
            
            // Update stats
            val totalInterruptions = (stats["totalInterruptions"] as? Int ?: 0) + 1
            val timesClosedApp = if (closedApp) {
                (stats["timesClosedApp"] as? Int ?: 0) + 1
            } else {
                stats["timesClosedApp"] as? Int ?: 0
            }
            val timesContinued = if (!closedApp) {
                (stats["timesContinued"] as? Int ?: 0) + 1
            } else {
                stats["timesContinued"] as? Int ?: 0
            }
            
            // Update weekly data
            val todayKey = getTodayKey()
            @Suppress("UNCHECKED_CAST")
            val weeklyData = (stats["weeklyData"] as? Map<String, Int>)?.toMutableMap() ?: mutableMapOf()
            weeklyData[todayKey] = (weeklyData[todayKey] ?: 0) + 1
            
            @Suppress("UNCHECKED_CAST")
            val weeklyClosedData = (stats["weeklyClosedData"] as? Map<String, Int>)?.toMutableMap() ?: mutableMapOf()
            if (closedApp) {
                weeklyClosedData[todayKey] = (weeklyClosedData[todayKey] ?: 0) + 1
            }
            
            // Save updated stats back to SharedPreferences
            val updatedStats = mapOf(
                "totalInterruptions" to totalInterruptions,
                "timesClosedApp" to timesClosedApp,
                "timesContinued" to timesContinued,
                "weeklyData" to weeklyData,
                "weeklyClosedData" to weeklyClosedData,
                "lastActivityDate" to System.currentTimeMillis()
            )
            
            val updatedJson = statsToJson(updatedStats)
            prefs.edit().putString("flutter.user_stats", updatedJson).apply()
            
            Log.d(TAG, "Stats updated: closedApp=$closedApp, total=$totalInterruptions, closed=$timesClosedApp")
            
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
     * Parse statistics from JSON string (simple parser for our needs)
     */
    @Suppress("UNCHECKED_CAST")
    private fun parseStatsFromJson(json: String): MutableMap<String, Any> {
        // Simple JSON parsing - in production, use Gson or similar
        val stats = mutableMapOf<String, Any>()
        
        // Extract basic integers
        "totalInterruptions" to "(\\d+)".toRegex().find(json)?.let {
            stats["totalInterruptions"] = it.groupValues[1].toInt()
        }
        "timesClosedApp" to "(\\d+)".toRegex().find(json)?.let {
            stats["timesClosedApp"] = it.groupValues[1].toInt()
        }
        "timesContinued" to "(\\d+)".toRegex().find(json)?.let {
            stats["timesContinued"] = it.groupValues[1].toInt()
        }
        
        // For maps, just pass empty - we'll update them directly
        stats["weeklyData"] = mutableMapOf<String, Int>()
        stats["weeklyClosedData"] = mutableMapOf<String, Int>()
        
        return stats
    }
    
    /**
     * Convert statistics map to JSON string
     */
    private fun statsToJson(stats: Map<String, Any>): String {
        val weeklyData = stats["weeklyData"] as? Map<*, *> ?: emptyMap<String, Int>()
        val weeklyClosedData = stats["weeklyClosedData"] as? Map<*, *> ?: emptyMap<String, Int>()
        
        val weeklyDataJson = weeklyData.entries.joinToString(",") { 
            "\"${it.key}\":${it.value}"
        }
        val weeklyClosedDataJson = weeklyClosedData.entries.joinToString(",") {
            "\"${it.key}\":${it.value}"
        }
        
        return """{
            "totalInterruptions":${stats["totalInterruptions"]},
            "timesClosedApp":${stats["timesClosedApp"]},
            "timesContinued":${stats["timesContinued"]},
            "weeklyData":{$weeklyDataJson},
            "weeklyClosedData":{$weeklyClosedDataJson},
            "contentViewed":{},
            "currentStreak":0,
            "longestStreak":0,
            "lastResetDate":"${java.time.Instant.now()}",
            "totalTimeSavedSeconds":0,
            "lastActivityDate":"${java.time.Instant.now()}"
        }""".replace("\n", "").replace(" ", "")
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

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, createNotification())
        
        val packageName = intent?.getStringExtra("package_name")
        if (packageName != null) {
            showOverlay()
        }
        
        return START_NOT_STICKY
    }

    private fun showOverlay() {
        if (overlayView != null) return
        
        // Simple container with back button handling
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
            // Gradient background
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    android.graphics.Color.parseColor("#004D40"),
                    android.graphics.Color.parseColor("#26A69A")
                )
            )
            
            isFocusable = true
            isFocusableInTouchMode = true
        }
        
        // Get content from storage
        val contentData = getContentFromStorage()
        val arabicText = contentData.first
        val referenceText = contentData.second
        
        // Determine content type
        val isQuran = referenceText.contains("Quran", ignoreCase = true)
        
        // Dynamic colors based on content type
        val primaryColor = if (isQuran) "#1565C0" else "#004D40"  // Blue for Quran, Teal for Hisn
        val secondaryColor = if (isQuran) "#42A5F5" else "#26A69A"
        val accentColor = if (isQuran) "#90CAF9" else "#80CBC4"
        
        // Dynamic icon based on content type
        val iconResource = if (isQuran) R.drawable.ic_overlay_quran else R.drawable.ic_overlay_moon
        
        // Dynamic text sizing based on content length
        val textLength = arabicText.length
        val dynamicTextSize = when {
            textLength < 50 -> 26f      // Short text - larger
            textLength < 150 -> 22f     // Medium text - default
            textLength < 300 -> 18f     // Long text - smaller
            else -> 16f                  // Very long text - smallest
        }
        
        // Update gradient background dynamically
        container.background = android.graphics.drawable.GradientDrawable(
            android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(
                android.graphics.Color.parseColor(primaryColor),
                android.graphics.Color.parseColor(secondaryColor)
            )
        )
        
        // Content layout
        val content = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(32, 32, 32, 32)
        }
        
        // Icon - dynamic based on content type
        content.addView(android.widget.ImageView(applicationContext).apply {
            setImageResource(iconResource)
            layoutParams = android.widget.LinearLayout.LayoutParams(120, 120).apply {
                gravity = Gravity.CENTER
                bottomMargin = 32
                topMargin = 16
            }
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        })
        
        // Arabic text (from stored content) - dynamic sizing
        content.addView(android.widget.TextView(applicationContext).apply {
            text = arabicText
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = dynamicTextSize
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(24, 0, 24, 12)
            // Add scrolling for very long text
            if (textLength > 300) {
                maxLines = 8
                setVerticalScrollBarEnabled(true)
            }
        })
        
        // Reference text (category/source) - with dynamic accent color
        content.addView(android.widget.TextView(applicationContext).apply {
            text = referenceText
            setTextColor(android.graphics.Color.parseColor("#80FFFFFF"))
            textSize = 12f
            gravity = Gravity.CENTER
            setPadding(0, 8, 0, 32)
            // Highlight the source type
            typeface = android.graphics.Typeface.DEFAULT_BOLD
        })
        
        // Close button - dynamic colors
        content.addView(android.widget.Button(applicationContext).apply {
            text = "Close and return to calm"
            setTextColor(android.graphics.Color.parseColor("#E0F2F1"))
            textSize = 15f
            isAllCaps = false
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                120
            )
            
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor("${primaryColor}CC")) // Add alpha for transparency
                cornerRadius = 100f
                setStroke(2, android.graphics.Color.parseColor("#1AFFFFFF"))
            }
            
            setOnClickListener {
                // User chose to close the app - record this as a successful intervention
                recordInteraction(closedApp = true)
                
                val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_HOME)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
                startActivity(homeIntent)
                dismiss()
            }
        })
        
        // Spacer
        content.addView(android.widget.Space(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, 32
            )
        })
        
        // Continue button
        content.addView(android.widget.TextView(applicationContext).apply {
            text = "Continue anyway"
            setTextColor(android.graphics.Color.parseColor("#66FFFFFF"))
            textSize = 13f
            gravity = Gravity.CENTER
            isClickable = true
            setPadding(24, 12, 24, 12)
            setOnClickListener {
                // User chose to continue - record this
                recordInteraction(closedApp = false)
                dismiss()
            }
        })
        
        container.addView(content)
        
        // Window parameters - SIMPLE and CORRECT
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            0, // No special flags - just let it work normally
            PixelFormat.TRANSLUCENT
        )
        
        overlayView = container
        windowManager?.addView(container, params)
        
        // Request focus after adding
        container.post {
            container.requestFocus()
        }
        
        Log.d(TAG, "Overlay shown")
    }

    /**
     * Load content directly from bundled JSON assets using stored index.
     * Returns Pair(arabicText, reference)
     */
    private fun getContentFromStorage(): Pair<String, String> {
        try {
            // Get current index from SharedPreferences
            val prefs = applicationContext.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            val currentIndex = prefs.getLong("flutter.content_index", 0L).toInt()
            
            // Load content from bundled hisnulmuslim.json
            val content = loadContentFromAssets(currentIndex)
            
            // Increment index for next time
            val nextIndex = currentIndex + 1
            prefs.edit().putLong("flutter.content_index", nextIndex.toLong()).apply()
            Log.d(TAG, "Content index: $currentIndex -> $nextIndex")
            
            return content
        } catch (e: Exception) {
            Log.e(TAG, "Error loading content", e)
        }
        
        // Fallback content
        return Pair("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", "In the name of Allah")
    }
    
    /**
     * Load content from bundled JSON by index.
     * Uses static cache - loads once, reused forever for instant display.
     */
    private fun loadContentFromAssets(index: Int): Pair<String, String> {
        // Use cached content if available
        if (cachedContent != null && cachedContent!!.isNotEmpty()) {
            val safeIndex = index % cachedContent!!.size
            Log.d(TAG, "Using cached content (${cachedContent!!.size} items), index: $safeIndex")
            return cachedContent!![safeIndex]
        }
        
        // First time - load and cache all content
        Log.d(TAG, "Loading content for first time...")
        val allTexts = mutableListOf<Pair<String, String>>()
        
        try {
            // Load from hisnulmuslim.json - new format: [{text: [...]}, ...]
            val hisnStream = applicationContext.assets.open("flutter_assets/assets/content/hisnulmuslim.json")
            val hisnJson = hisnStream.bufferedReader().use { it.readText() }
            
            // Parse new hisnulmuslim format: array of objects with "text" arrays
            val textArrayPattern = Regex("\"text\"\\s*:\\s*\\[([^\\]]+)\\]")
            val textItemPattern = Regex("\"([^\"]+)\"")
            
            textArrayPattern.findAll(hisnJson).forEach { match ->
                val textArrayContent = match.groupValues[1]
                textItemPattern.findAll(textArrayContent).forEach { textMatch ->
                    val arabicText = textMatch.groupValues[1]
                    if (arabicText.isNotBlank() && arabicText.length > 10) {
                        allTexts.add(Pair(arabicText, "Hisn ul-Muslim"))
                    }
                }
            }
            Log.d(TAG, "Loaded ${allTexts.size} items from hisnulmuslim.json")
        } catch (e: Exception) {
            Log.e(TAG, "Error reading hisnulmuslim.json", e)
        }
        
        try {
            // Load from quran.json - simpler approach: just extract all verse texts
            val quranStream = applicationContext.assets.open("flutter_assets/assets/content/quran.json")
            val quranJson = quranStream.bufferedReader().use { it.readText() }
            
            val quranCountBefore = allTexts.size
            
            // Simple parse: extract all "text" values that look like Arabic verses
            // Pattern: "text":"Arabic text here"
            val versePattern = Regex("\"text\"\\s*:\\s*\"([^\"]+)\"")
            
            versePattern.findAll(quranJson).forEach { verseMatch ->
                val verseText = verseMatch.groupValues[1]
                // Filter for Arabic text (has Arabic characters and reasonable length)
                if (verseText.isNotBlank() && verseText.length > 5 && 
                    verseText.any { it in '\u0600'..'\u06FF' }) {
                    allTexts.add(Pair(verseText, "Quran"))
                }
            }
            
            val quranCount = allTexts.size - quranCountBefore
            Log.d(TAG, "Loaded $quranCount items from quran.json, total: ${allTexts.size}")
        } catch (e: Exception) {
            Log.e(TAG, "Error reading quran.json", e)
        }
        
        // Cache the content for future use
        cachedContent = allTexts
        
        if (allTexts.isNotEmpty()) {
            // Use modulo to wrap around
            val safeIndex = index % allTexts.size
            return allTexts[safeIndex]
        }
        
        return Pair("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", "Fallback")
    }

    private fun dismiss() {
        try {
            if (overlayView != null) {
                windowManager?.removeView(overlayView)
                overlayView = null
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error removing overlay", e)
        }
        stopSelf()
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