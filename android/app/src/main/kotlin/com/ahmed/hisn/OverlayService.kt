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
        // Broadcast when overlay content is displayed so Flutter can schedule NEXT content (for prefetch)
        const val ACTION_OVERLAY_SHOWN = "com.ahmed.hisn.OVERLAY_SHOWN"
                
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
    @Volatile private var isDestroyed = false
    private var overlayRenderCompleted = false
    private var overlayRenderTimeoutRunnable: Runnable? = null
    private var autoDismissRunnable: Runnable? = null
    private val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val OVERLAY_RENDER_TIMEOUT_MS = 10_000L
    // Timestamp (elapsedRealtime) when the overlay card became visible.
    // Navigation taps within the first second are ignored to prevent accidental
    // navigation when the overlay suddenly appears over an active app.
    private var overlayShownAtMs = 0L
    private val OVERLAY_TAP_GUARD_MS = 1_000L

    private inline fun debugLog(message: () -> String) {
        if (Log.isLoggable(TAG, Log.DEBUG)) {
            Log.d(TAG, message())
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "OverlayService onCreate")
        isDestroyed = false
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }

    private fun scheduleOverlayRenderTimeout() {
        cancelOverlayRenderTimeout()
        overlayRenderTimeoutRunnable = Runnable {
            if (isDestroyed || overlayRenderCompleted || overlayView == null || dismissInProgress) {
                return@Runnable
            }
            Log.e(TAG, "Overlay render watchdog timeout reached - dismissing stale overlay")
            dismiss()
        }
        mainHandler.postDelayed(overlayRenderTimeoutRunnable!!, OVERLAY_RENDER_TIMEOUT_MS)
    }

    private fun cancelOverlayRenderTimeout() {
        overlayRenderTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        overlayRenderTimeoutRunnable = null
    }

    /**
     * Close the overlay by itself after the user-configured display duration.
     * A duration of 0 (the default) means the overlay waits for the user.
     */
    private fun scheduleAutoDismiss() {
        cancelAutoDismiss()
        val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val seconds = try {
            prefs.getInt(Constants.PrefKeys.OVERLAY_DISPLAY_DURATION_SECONDS, 0)
        } catch (_: ClassCastException) {
            prefs.getLong(Constants.PrefKeys.OVERLAY_DISPLAY_DURATION_SECONDS, 0L).toInt()
        }
        if (seconds <= 0) return
        autoDismissRunnable = Runnable {
            if (isDestroyed || overlayView == null || dismissInProgress) {
                return@Runnable
            }
            Log.d(TAG, "Auto-dismissing overlay after ${seconds}s display duration")
            dismiss()
        }
        mainHandler.postDelayed(autoDismissRunnable!!, seconds * 1000L)
    }

    private fun cancelAutoDismiss() {
        autoDismissRunnable?.let { mainHandler.removeCallbacks(it) }
        autoDismissRunnable = null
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
        val didWrite = StatsRecorder.recordOverlayInteraction(
            context = applicationContext,
            closedApp = closedApp,
            contentType = currentContentType,
            surahId = currentSurahId.takeIf { it > 0 },
            ayahNum = currentAyahNum.takeIf { it > 0 },
            endSurahId = currentEndSurahId.takeIf { it > 0 },
            endAyahNum = currentEndAyahNum.takeIf { it > 0 },
            categoryName = currentCategoryName,
            adhkarId = currentAdhkarId.takeIf { it > 0 }
        )
        if (!didWrite) {
            Log.w(TAG, "recordInteraction: failed to write stats")
        }
    }

    // Store missed prayer info
    private var missedPrayersList: ArrayList<Pair<String, Long>> = ArrayList()
    private var missedDailyChecksList: ArrayList<String> = ArrayList()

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
        // Always clear first, then populate if extras are present
        missedPrayersList.clear()
        if (intent?.hasExtra("missed_prayers_json") == true) {
            val jsonStr = intent.getStringExtra("missed_prayers_json")
            try {
                val jsonArray = JSONArray(jsonStr)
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
                 missedPrayersList.add(Pair(name, time))
                 Log.d(TAG, "Received 1 missed prayer (legacy format)")
             }
        } else {
            Log.d(TAG, "No missed prayers extra found, list cleared")
        }

        // Capture missing morning/evening checks if present
        // Always clear first, then populate if extras are present
        missedDailyChecksList.clear()
        if (intent?.hasExtra("missed_daily_checks_json") == true) {
            val jsonStr = intent.getStringExtra("missed_daily_checks_json")
            try {
                val jsonArray = JSONArray(jsonStr)
                for (i in 0 until jsonArray.length()) {
                    missedDailyChecksList.add(jsonArray.getString(i))
                }
                Log.d(TAG, "Received ${missedDailyChecksList.size} missing daily checks")
            } catch (e: Exception) {
                Log.e(TAG, "Error parsing missed daily checks json", e)
            }
        } else {
            Log.d(TAG, "No missed daily checks extra found, list cleared")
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
    private var currentEndSurahId: Int = 0
    private var currentEndAyahNum: Int = 0
    private var currentCategoryName: String = ""
    private var currentAdhkarId: Int = 0

    /** Snapshot for deferred progression until user checks "mark as read". */
    private var pendingOverlayContent: ContentWithMetadata? = null
    private var pendingOverlayEventId: String? = null
    private var chunkReadChecked: Boolean = false
    private var overlayProgressApplied: Boolean = false

    private fun resetOverlayProgressState() {
        pendingOverlayContent = null
        pendingOverlayEventId = null
        chunkReadChecked = false
        overlayProgressApplied = false
    }

    /**
     * Advance indices / remove scheduled JSON only if the user marked the chunk read.
     * Sends [ACTION_OVERLAY_SHOWN] after consume so prefetch uses updated cursors.
     */
    private fun finalizeOverlayProgressIfRead() {
        if (!chunkReadChecked || overlayProgressApplied) return
        val content = pendingOverlayContent ?: return
        val eventId = pendingOverlayEventId ?: return
        try {
            ContentProgressCoordinator.consumeProvidedContent(
                context = applicationContext,
                channel = ContentProgressCoordinator.CHANNEL_OVERLAY_RENDERED,
                eventId = eventId,
                content = content
            )
            overlayProgressApplied = true
            sendBroadcast(Intent(ACTION_OVERLAY_SHOWN))
            Log.d(TAG, "Overlay progression applied (chunk marked read)")
        } catch (e: Exception) {
            Log.e(TAG, "finalizeOverlayProgressIfRead failed", e)
        }
    }

    private fun showOverlay() {
        if (overlayView != null) {
            Log.d(TAG, "Overlay already exists, skipping")
            return
        }
        
        // ... (existing checks)
        
        // Check if dismiss is in progress - critical to prevent flicker
        if (dismissInProgress) {
            Log.d(TAG, "Dismiss in progress, cannot show overlay") 
            return
        }

        resetOverlayProgressState()
        
        // Accessibility suppression check REMOVED
        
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
                if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                    if (event.action == KeyEvent.ACTION_DOWN) {
                        // Hide instantly on Back down so no flash on dismiss
                        alpha = 0f
                        visibility = android.view.View.GONE
                        Log.d(TAG, "Back button down - dismissing immediately")
                        dismiss()
                        return true
                    }
                    return true // Consume entire Back key
                }
                return super.dispatchKeyEvent(event)
            }

            override fun onWindowFocusChanged(hasFocus: Boolean) {
                super.onWindowFocusChanged(hasFocus)
                // Home or Recents: overlay loses focus -> dismiss instantly (no flash)
                if (!hasFocus && visibility == android.view.View.VISIBLE && overlayView == this) {
                    alpha = 0f
                    visibility = android.view.View.GONE
                    Log.d(TAG, "Window focus lost (e.g. Home) - dismissing overlay")
                    dismiss()
                }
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
                        val deltaX = startX - currentX
                        val absDeltaX = kotlin.math.abs(deltaX)
                        val deltaY = kotlin.math.abs(startY - currentY)
                        
                        if (!isTracking) {
                            // Check horizontal movement in both directions.
                            if (absDeltaX > touchSlop && absDeltaX > deltaY) {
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
                            val absDeltaX = kotlin.math.abs(deltaX)
                            
                            if (ev.action == android.view.MotionEvent.ACTION_UP && absDeltaX > swipeThreshold) {
                                // Successful swipe - hide immediately in this frame to avoid flash
                                alpha = 0f
                                visibility = android.view.View.GONE
                                Log.d(TAG, "Global swipe committed: delta=$deltaX")
                                try {
                                    Thread { recordInteraction(closedApp = false) }.start()
                                    dismiss()
                                } catch (e: Exception) {
                                    Log.e(TAG, "Error processing swipe action", e)
                                    alpha = 1f
                                    visibility = android.view.View.VISIBLE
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
            android.view.WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            android.view.WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            android.view.WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            android.view.WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
            PixelFormat.TRANSLUCENT
        )
        params.gravity = Gravity.TOP or Gravity.START
        params.x = 0
        params.y = 0
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            params.layoutInDisplayCutoutMode =
                android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        
        // Show container immediately but invisible first
        try {
            overlayView = container
            overlayRenderCompleted = false
            scheduleOverlayRenderTimeout()
            container.alpha = 0f
            windowManager?.addView(container, params)

            // Animate fade in
            container.animate()
                .alpha(1f)
                .setDuration(500)
                .start()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to attach overlay view", e)
            overlayView = null
            cancelOverlayRenderTimeout()
            stopSelf()
            return
        }
        
        Log.d(TAG, "Loading overlay content (progression deferred until mark-as-read)")

        // Load content in background; consume/advance only on dismiss if user checked "read".
        Thread {
            try {
                val eventId = ContentProgressCoordinator.newEventId(
                    ContentProgressCoordinator.CHANNEL_OVERLAY_RENDERED
                )
                val contentData = ContentManager.getContentWithMetadata(
                    applicationContext,
                    consumeScheduledJson = false
                )
                 
                android.os.Handler(android.os.Looper.getMainLooper()).post {
                    if (isDestroyed || overlayView == null) return@post // Service might have been stopped

                    try {
                        pendingOverlayContent = contentData
                        pendingOverlayEventId = eventId
                        renderOverlayContent(container, contentData)
                        overlayRenderCompleted = true
                        overlayShownAtMs = android.os.SystemClock.elapsedRealtime()
                        cancelOverlayRenderTimeout()
                        // Start counting only once the card is actually on screen.
                        scheduleAutoDismiss()

                        container.post {
                            container.requestFocus()
                        }
                        Log.d(TAG, "Overlay shown - contentType=${contentData.contentType}")
                    } catch (e: Exception) {
                        Log.e(TAG, "Error rendering overlay content", e)
                        dismiss()
                    }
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
     * Navigate to the content detail screen in the main app
     */
    private fun navigateToContent() {
        try {
            val intent = Intent(applicationContext, MainActivity::class.java).apply {
                action = "navigateToContent"
                // Use singleTop to reuse activity, but ensure we trigger onNewIntent
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                
                // Add unique data to prevent Android from coalescing intents
                data = android.net.Uri.parse("hisn://navigation/${System.currentTimeMillis()}")
                
                putExtra("contentType", currentContentType)
                if (currentContentType == "quran") {
                    putExtra("surahId", currentSurahId)
                    putExtra("ayahNum", currentAyahNum)
                    putExtra("endSurahNum", currentEndSurahId)
                    putExtra("endAyahNum", currentEndAyahNum)
                    putExtra("markAsRead", true)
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
    
    // REDUNDANT METHODS REMOVED - Logic moved to ContentManager.kt


    private fun dismiss() {
        // Prevent duplicate dismiss calls
        if (dismissInProgress) {
            Log.d(TAG, "Dismiss already in progress, ignoring")
            return
        }
        finalizeOverlayProgressIfRead()
        dismissInProgress = true
        cancelOverlayRenderTimeout()
        cancelAutoDismiss()

        val view = overlayView
        overlayView = null

        // Hide immediately so no flash on removal
        if (view != null) {
            view.alpha = 0f
            view.visibility = android.view.View.GONE
        }
        
        // Notify HesnMonitorService IMMEDIATELY to prevent re-trigger
        try {
            val dismissIntent = Intent(ACTION_OVERLAY_DISMISSED)
            dismissIntent.setPackage(packageName)  // Ensure broadcast goes to our app
            sendBroadcast(dismissIntent)
            Log.d(TAG, "Sent overlay dismissed broadcast")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending dismiss broadcast", e)
        }
        
        // Remove view on next frame so alpha=0 is drawn first (avoids flash)
        if (view != null && windowManager != null) {
            view.post {
                try {
                    windowManager?.removeView(view)
                } catch (e: Exception) {
                    Log.e(TAG, "Error removing overlay view", e)
                }
                dismissInProgress = false
                stopSelf()
            }
        } else {
            dismissInProgress = false
            stopSelf()
        }
    }
    
    // Instant dismiss for navigation to prevent any visible flicker
    private fun dismissInstant() {
        if (dismissInProgress) {
            return
        }
        finalizeOverlayProgressIfRead()
        dismissInProgress = true
        cancelOverlayRenderTimeout()
        cancelAutoDismiss()

        val view = overlayView
        overlayView = null
        if (view != null) {
            view.alpha = 0f
            view.visibility = android.view.View.GONE
        }
        
        try {
            val dismissIntent = Intent(ACTION_OVERLAY_DISMISSED)
            dismissIntent.setPackage(packageName)
            sendBroadcast(dismissIntent)
            Log.d(TAG, "Sent overlay dismissed broadcast (instant)")
        } catch (e: Exception) {
            Log.e(TAG, "Error sending dismiss broadcast", e)
        }
        
        if (view != null && windowManager != null) {
            view.post {
                try {
                    windowManager?.removeView(view)
                } catch (e: Exception) {
                    Log.e(TAG, "Error removing overlay instantly", e)
                }
                dismissInProgress = false
                stopSelf()
            }
        } else {
            dismissInProgress = false
            stopSelf()
        }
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
        val notificationIntent = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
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

    private fun getOverlayPrayerTime(
        prefs: SharedPreferences,
        todayKey: String,
        fallbackKey: String
    ): Long {
        val todayTime = prefs.getLong(todayKey, 0L)
        return if (todayTime > 0L) todayTime else prefs.getLong(fallbackKey, 0L)
    }

    private fun renderOverlayContent(container: android.widget.FrameLayout, contentData: ContentWithMetadata) {
        val isQuran = contentData.contentType == "quran"
        // ContentManager now handles cleaning the text (removing numbers/parentheses)
        // remove "(" and ")" from the hesn content
        val arabicText = if (!isQuran) contentData.arabicText.replace("(", "").replace(")", "") else contentData.arabicText
        
        // ContentManager now handles cleaning the text and building the reference (including range for Quran)
        val referenceText = contentData.reference
        currentContentType = contentData.contentType
        currentSurahId = contentData.surahId
        currentAyahNum = contentData.ayahNum
        currentEndSurahId = contentData.lastSurahId.takeIf { it > 0 } ?: contentData.surahId
        currentEndAyahNum = contentData.lastAyahNum.takeIf { it > 0 } ?: contentData.ayahNum
        currentCategoryName = contentData.categoryName
        currentAdhkarId = contentData.adhkarId
        
        Log.d(TAG, "📱 Setting navigation data: type=$currentContentType, cat=$currentCategoryName, adhkarId=$currentAdhkarId, surah=$currentSurahId")
        
        // ===== SCREEN METRICS FOR RESPONSIVE SIZING =====
        val displayMetrics = applicationContext.resources.displayMetrics
        val density = displayMetrics.density
        val screenWidth = displayMetrics.widthPixels
        val screenHeight = displayMetrics.heightPixels
        
        // Helper function to convert dp to pixels
        fun dp(value: Int): Int = (value * density).toInt()
        fun dpf(value: Float): Float = value * density
        

        val localizedContext = ContentManager.getLocalizedContext(applicationContext)

        // Determine content type and locale
        // isQuran is already determined at the top
        
        // Use the preference-based locale logic
        val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val appLang = prefs.getString(Constants.PrefKeys.APP_LANGUAGE, "ar") ?: "ar"
        val isArabic = appLang == "ar"
        
        // Whether "Keep Reading" (navigate to content) is available — used for tappable content and hint
        var showKeepReading = false
        if (isQuran) {
            showKeepReading = true
        } else {
            val catId = contentData.categoryId
            if (catId == 1 || catId == 2) {
                val pFajr = getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_FAJR,
                    Constants.PrayerKeys.FAJR
                )
                val pDhuhr = getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_DHUHR,
                    Constants.PrayerKeys.DHUHR
                )
                val pAsr = getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_ASR,
                    Constants.PrayerKeys.ASR
                )
                val pMaghrib = getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_MAGHRIB,
                    Constants.PrayerKeys.MAGHRIB
                )
                val now = System.currentTimeMillis()
                if (catId == 1 && pFajr > 0 && pDhuhr > 0 && now >= pFajr && now < pDhuhr) showKeepReading = true
                if (catId == 2 && pAsr > 0 && pMaghrib > 0 && now >= pAsr && now < pMaghrib) showKeepReading = true
            }
        }
        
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
        
        val arabicContentTv = android.widget.TextView(applicationContext).apply {
            text = arabicText
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = dynamicTextSize
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(dp(8), dp(8), dp(8), dp(16))
            setLineSpacing(dpf(8f), 1.35f)
        }
        cardContainer.addView(arabicContentTv)
        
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
        
        val referenceContentTv = android.widget.TextView(applicationContext).apply {
            text = referenceText
            setTextColor(android.graphics.Color.parseColor(accentColor))
            textSize = 11f * textScaleFactor
            gravity = Gravity.CENTER
            textDirection = if (isQuran) android.view.View.TEXT_DIRECTION_RTL else android.view.View.TEXT_DIRECTION_LTR
            typeface = android.graphics.Typeface.create(android.graphics.Typeface.SANS_SERIF, android.graphics.Typeface.BOLD)
            letterSpacing = 0.06f
        }
        cardContainer.addView(referenceContentTv)

        var tapHintTv: android.widget.TextView? = null

        fun applyReadVisuals(read: Boolean) {
            if (read) {
                arabicContentTv.setTextColor(android.graphics.Color.parseColor("#808080"))
                referenceContentTv.setTextColor(android.graphics.Color.parseColor("#607D8B"))
                cardContainer.alpha = 0.88f
                tapHintTv?.setTextColor(android.graphics.Color.argb(0x70, 0x80, 0x80, 0x80))
            } else {
                arabicContentTv.setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
                referenceContentTv.setTextColor(android.graphics.Color.parseColor(accentColor))
                cardContainer.alpha = 1f
                tapHintTv?.setTextColor(android.graphics.Color.parseColor("#D0FFFFFF"))
            }
        }

        val markReadRow = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(12)
                bottomMargin = dp(4)
            }
            setPadding(dp(8), dp(8), dp(8), dp(8))
        }
        val pCheckBox = android.widget.CheckBox(applicationContext).apply {
            text = localizedContext.getString(R.string.overlay_mark_chunk_read)
            setTextColor(android.graphics.Color.parseColor("#E8FFFFFF"))
            textSize = 13f * textScaleFactor
            buttonTintList = android.content.res.ColorStateList.valueOf(
                android.graphics.Color.parseColor(goldColor)
            )
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            )
            textDirection = if (isArabic) android.view.View.TEXT_DIRECTION_RTL else android.view.View.TEXT_DIRECTION_LTR
            // Extra padding grows the touch target without changing the visual size.
            setPadding(dp(4), dp(10), dp(16), dp(10))
            setOnCheckedChangeListener { _, isChecked ->
                chunkReadChecked = isChecked
                applyReadVisuals(isChecked)
            }
        }
        markReadRow.addView(pCheckBox)

        // Expand the checkbox touch target further via TouchDelegate after layout.
        markReadRow.viewTreeObserver.addOnGlobalLayoutListener(object : android.view.ViewTreeObserver.OnGlobalLayoutListener {
            override fun onGlobalLayout() {
                markReadRow.viewTreeObserver.removeOnGlobalLayoutListener(this)
                val extra = dp(12)
                val rect = android.graphics.Rect()
                pCheckBox.getHitRect(rect)
                rect.left   -= extra
                rect.top    -= extra
                rect.right  += extra
                rect.bottom += extra
                markReadRow.touchDelegate = android.view.TouchDelegate(rect, pCheckBox)
            }
        })

        // Keep the entire row clickable as a fallback for taps outside the delegate zone.
        markReadRow.isClickable = true
        markReadRow.isFocusable = true
        markReadRow.setOnClickListener {
            pCheckBox.isChecked = !pCheckBox.isChecked
        }
        
        cardContainer.addView(markReadRow)
        
        // T005: Content body (Arabic, reference, transliteration) tappable for navigation
        cardContainer.isClickable = true
        cardContainer.isFocusable = true
        cardContainer.setOnClickListener {
            val elapsed = android.os.SystemClock.elapsedRealtime() - overlayShownAtMs
            if (elapsed < OVERLAY_TAP_GUARD_MS) {
                Log.d(TAG, "Overlay tap ignored (within guard period: ${elapsed}ms < ${OVERLAY_TAP_GUARD_MS}ms)")
                return@setOnClickListener
            }
            Thread { recordInteraction(closedApp = true) }.start()
            Log.d(TAG, "Overlay content tapped: Navigating to content")
            navigateToContent()
            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({ dismiss() }, 100)
        }
        // Hint at bottom of content: tap to keep reading (Arabic)
        if (showKeepReading) {
            cardContainer.addView(android.view.View(applicationContext).apply {
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    dp(1)
                ).apply {
                    topMargin = dp(14)
                    bottomMargin = dp(6)
                }
                setBackgroundColor(android.graphics.Color.parseColor("#30FFFFFF"))
            })
            val hint = android.widget.TextView(applicationContext).apply {
                text = localizedContext.getString(R.string.tap_to_keep_reading)
                setTextColor(android.graphics.Color.parseColor("#D0FFFFFF"))
                textSize = 12f * textScaleFactor
                gravity = Gravity.CENTER
                textDirection = if (isArabic) android.view.View.TEXT_DIRECTION_RTL else android.view.View.TEXT_DIRECTION_LTR
                typeface = android.graphics.Typeface.SERIF
                setPadding(dp(8), dp(6), dp(8), dp(4))
            }
            tapHintTv = hint
            cardContainer.addView(hint)
        }
        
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
                val activeCount = contentData.currentCount
                val totalCount = contentData.repeatCount
                
                // Arabize numbers if needed
                val currentStr = if (isArabic) ContentManager.toArabicDigits(activeCount) else activeCount.toString()
                val totalStr = if (isArabic) ContentManager.toArabicDigits(totalCount) else totalCount.toString()
                
                text = "$currentStr/$totalStr"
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
                            val countersJson = prefs.getString(Constants.PrefKeys.ADHKAR_COUNTERS_JSON, "{}") ?: "{}"
                            val countersMap = JSONObject(countersJson)
                            countersMap.put("adhkar_${contentData.adhkarId}", currentCount)
                            prefs.edit().putString(Constants.PrefKeys.ADHKAR_COUNTERS_JSON, countersMap.toString()).apply()
                            debugLog { "Adhkar progress updated: adhkar_${contentData.adhkarId} = $currentCount" }
                            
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
        

        
        // ===== MISSED PRAYERS / DAILY CHECKS SECTION =====
        debugLog { "[renderOverlayContent] Checking missed items: prayers=${missedPrayersList.size}, dailyChecks=${missedDailyChecksList.size}" }
        
        val today = java.time.LocalDate.now().toString()
        
        val arabicNames = mapOf("Fajr" to "الفجر", "Dhuhr" to "الظهر", "Asr" to "العصر", "Maghrib" to "المغرب", "Isha" to "العشاء")
        val checkItems = mutableListOf<Pair<String, Boolean>>() // name, isPrayer
        
        // Add missed prayers (always shown)
        for ((prayerName, _) in missedPrayersList) {
            checkItems.add(Pair(prayerName, true))
            debugLog { "[renderOverlayContent] Added prayer check: $prayerName" }
        }
        
        // Filter adhkar checks based on current time window
        val now = System.currentTimeMillis()
        val fajr = getOverlayPrayerTime(
            prefs,
            Constants.PrayerKeys.TODAY_FAJR,
            Constants.PrayerKeys.FAJR
        )
        val dhuhr = getOverlayPrayerTime(
            prefs,
            Constants.PrayerKeys.TODAY_DHUHR,
            Constants.PrayerKeys.DHUHR
        )
        val asr = getOverlayPrayerTime(
            prefs,
            Constants.PrayerKeys.TODAY_ASR,
            Constants.PrayerKeys.ASR
        )
        val maghrib = getOverlayPrayerTime(
            prefs,
            Constants.PrayerKeys.TODAY_MAGHRIB,
            Constants.PrayerKeys.MAGHRIB
        )
        
        val inMorningWindow = fajr > 0L && dhuhr > 0L && now >= fajr && now < dhuhr
        val inEveningWindow = asr > 0L && maghrib > 0L && now >= asr && now < maghrib
        
        debugLog { "[renderOverlayContent] Time check: now=$now, fajr=$fajr, dhuhr=$dhuhr, asr=$asr, maghrib=$maghrib" }
        debugLog { "[renderOverlayContent] Time windows: morning=$inMorningWindow, evening=$inEveningWindow" }
        debugLog { "[renderOverlayContent] Daily checks list: $missedDailyChecksList" }
        
        // Only add adhkar checks if we're in the appropriate time window
        for (checkName in missedDailyChecksList) {
            val shouldShow = when (checkName) {
                Constants.DailyCheckKeys.MORNING_ADHKAR -> inMorningWindow
                Constants.DailyCheckKeys.EVENING_ADHKAR -> inEveningWindow
                else -> true // Show other checks regardless of time
            }
            if (shouldShow) {
                checkItems.add(Pair(checkName, false))
                debugLog { "[renderOverlayContent] Adding adhkar check: $checkName (in time window)" }
            } else {
                debugLog { "[renderOverlayContent] Skipping adhkar check: $checkName (outside time window)" }
            }
        }
        
        debugLog { "[renderOverlayContent] Total checkItems after filtering: ${checkItems.size}" }
        
        // Only render section if there are items to show
        if (checkItems.isNotEmpty()) {
            debugLog { "[renderOverlayContent] Rendering missed prayers/daily checks section with ${checkItems.size} items" }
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

            val hasPrayers = missedPrayersList.isNotEmpty()
            val hasDailyChecks = checkItems.any { !it.second } // Check if any non-prayer items
            val prayerHeaderText = when {
                isArabic && hasPrayers && hasDailyChecks -> "صلوات وأذكار فائتة"
                isArabic && hasPrayers -> "صلوات فائتة"
                isArabic -> "أذكار مطلوبة"
                !isArabic && hasPrayers && hasDailyChecks -> "Missed Prayers & Daily Checks"
                !isArabic && hasPrayers -> "Missed Prayers"
                else -> "Daily Checks"
            }
            prayersContainer.addView(android.widget.TextView(applicationContext).apply {
                text = prayerHeaderText
                setTextColor(android.graphics.Color.parseColor(goldColor))
                textSize = 14f * textScaleFactor
                gravity = Gravity.CENTER
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, 0, 0, dp(16))
                letterSpacing = 0.03f
            })

            val rowsContainer = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                )
            }

            val totalItems = checkItems.size
            val splitIndex = (totalItems + 1) / 2
            
            var currentRow = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.HORIZONTAL
                layoutParams = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    if (totalItems > splitIndex) bottomMargin = dp(8)
                }
                weightSum = if (totalItems < splitIndex) totalItems.toFloat() else splitIndex.toFloat()
            }
            rowsContainer.addView(currentRow)

            debugLog { "[renderOverlayContent] Creating ${checkItems.size} checkboxes" }
            var index = 0
            for ((itemName, isPrayerItem) in checkItems) {
                debugLog { "[renderOverlayContent] Creating checkbox $index: $itemName (isPrayer=$isPrayerItem)" }
                if (index == splitIndex) {
                    currentRow = android.widget.LinearLayout(applicationContext).apply {
                        orientation = android.widget.LinearLayout.HORIZONTAL
                        layoutParams = android.widget.LinearLayout.LayoutParams(
                            android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                            android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                        )
                        weightSum = (totalItems - splitIndex).toFloat()
                    }
                    rowsContainer.addView(currentRow)
                }

                val displayName = if (isPrayerItem) {
                    if (isArabic) "${arabicNames[itemName] ?: itemName}" else itemName
                } else {
                    if (isArabic) {
                        when (itemName) {
                            Constants.DailyCheckKeys.MORNING_ADHKAR -> "قرأت أذكار الصباح"
                            Constants.DailyCheckKeys.EVENING_ADHKAR -> "قرأت أذكار المساء"
                            else -> itemName
                        }
                    } else {
                        when (itemName) {
                            Constants.DailyCheckKeys.MORNING_ADHKAR -> "Morning Adhkar"
                            Constants.DailyCheckKeys.EVENING_ADHKAR -> "Evening Adhkar"
                            else -> itemName
                        }
                    }
                }
            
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
                        try {
                            val completedKey = if (isPrayerItem) {
                                Constants.PrayerKeys.getCompletedKey(today, itemName)
                            } else {
                                Constants.DailyCheckKeys.getCompletedKey(today, itemName)
                            }
                            prefs.edit().putBoolean(completedKey, isChecked).apply()
                            debugLog { "[Checkbox] Saved to SharedPreferences: $completedKey = $isChecked" }
                            if (isChecked) {
                                paintFlags = paintFlags or android.graphics.Paint.STRIKE_THRU_TEXT_FLAG
                                setTextColor(android.graphics.Color.parseColor("#70FFFFFF"))
                            } else {
                                paintFlags = paintFlags and android.graphics.Paint.STRIKE_THRU_TEXT_FLAG.inv()
                                setTextColor(android.graphics.Color.WHITE)
                            }
                        } catch (e: Exception) {
                            Log.e(TAG, "Error toggling check item", e)
                        }
                    }
                }
                itemContainer.addView(pCheckBox)
                currentRow.addView(itemContainer)
                debugLog { "[renderOverlayContent] Added checkbox $index to view hierarchy" }
                index++
            }
            
            prayersContainer.addView(rowsContainer)
            
            content.addView(prayersContainer)
            debugLog { "[renderOverlayContent] Added prayersContainer to content view" }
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
    } // End of renderOverlayContent
    
    // Old content loading methods removed in favor of ContentManager


    override fun onDestroy() {
        isDestroyed = true
        cancelOverlayRenderTimeout()
        cancelAutoDismiss()
        super.onDestroy()
        try {
            if (overlayView != null) {
                windowManager?.removeView(overlayView)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in cleanup", e)
        }
        overlayView = null
        windowManager = null
    }
}
