package com.example.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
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
        
        // Content layout
        val content = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
        }
        
        // Icon - using vector drawable
        content.addView(android.widget.ImageView(applicationContext).apply {
            setImageResource(R.drawable.ic_overlay_moon)
            layoutParams = android.widget.LinearLayout.LayoutParams(200, 200).apply {
                gravity = Gravity.CENTER
                bottomMargin = 48
                topMargin = 24
            }
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        })
        
        // Get content from storage
        val contentData = getContentFromStorage()
        val arabicText = contentData.first
        val referenceText = contentData.second
        
        // Arabic text (from stored content)
        content.addView(android.widget.TextView(applicationContext).apply {
            text = arabicText
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = 28f
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(16, 0, 16, 16)
        })
        
        // Reference text (category/source)
        content.addView(android.widget.TextView(applicationContext).apply {
            text = referenceText
            setTextColor(android.graphics.Color.parseColor("#80FFFFFF"))
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(0, 8, 0, 48)
        })
        
        // Close button
        content.addView(android.widget.Button(applicationContext).apply {
            text = "Close and return to calm"
            setTextColor(android.graphics.Color.parseColor("#E0F2F1"))
            textSize = 16f
            isAllCaps = false
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                150
            )
            
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor("#CC004D40"))
                cornerRadius = 100f
                setStroke(2, android.graphics.Color.parseColor("#1AFFFFFF"))
            }
            
            setOnClickListener {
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
            textSize = 14f
            gravity = Gravity.CENTER
            isClickable = true
            setPadding(32, 16, 32, 16)
            setOnClickListener { dismiss() }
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