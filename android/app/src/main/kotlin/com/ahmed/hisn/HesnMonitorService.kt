package com.ahmed.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import android.database.sqlite.SQLiteDatabase
import java.io.File
import java.util.Random

class HesnMonitorService : Service(), android.content.SharedPreferences.OnSharedPreferenceChangeListener {
    
    private val TAG = "HesnMonitorService"
    private val CHANNEL_ID = "hesn_monitor_channel"
    private val NOTIFICATION_ID = 1001
    private val POLL_INTERVAL_MS = 500L // Faster polling for responsive overlay
    
    private var isRunning = false
    private val handler = Handler(Looper.getMainLooper())
    private var blockedPackages = HashSet<String>()
    private var overlayShowing = false
    private var overlayShownThisSession = false  // Tracks if overlay was shown in current blocked app session
    private var lastDismissTime: Long = 0L  // Track when overlay was last dismissed
    private var nonBlockedScanCount = 0     // Debounce counter
    
    private var overlayView: android.view.View? = null
    
    // Dismiss lockout to prevent re-triggering overlay during dismiss animation
    // The lastDismissTime variable is now declared above with a comment.
    private val DISMISS_LOCKOUT_MS = 2000L
    
    // BroadcastReceiver to listen for overlay dismissal from OverlayService
    // NOTE: Overlay is ONLY dismissed by user interaction (swipe or button)
    private val overlayDismissReceiver = object : android.content.BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == OverlayService.ACTION_OVERLAY_DISMISSED) {
                Log.d(TAG, "Received overlay dismissed broadcast (user-initiated)")
                overlayShowing = false
                overlayShownThisSession = true  // Mark that overlay was shown and dismissed in this session
                lastDismissTime = System.currentTimeMillis()
            }
        }
    }
    
    companion object {
        const val SHARED_PREFS_NAME = Constants.PREFS_NAME
        const val KEY_BLOCKED_APPS = Constants.PrefKeys.BLOCKED_APPS_LIST
        const val KEY_LAST_OVERLAY_SHOWN = Constants.PrefKeys.LAST_OVERLAY_SHOWN_TIME
        const val KEY_INTERRUPTION_INTERVAL = Constants.PrefKeys.INTERRUPTION_INTERVAL_MINUTES
        const val DISMISS_COOLDOWN_MS = 20 * 1000L  // 20 second cooldown after dismiss
    }
    
    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.registerOnSharedPreferenceChangeListener(this)
        
        loadBlockedApps()
        
        // Register broadcast receiver for overlay dismissal (user-initiated only)
        val filter = android.content.IntentFilter().apply {
            addAction(OverlayService.ACTION_OVERLAY_DISMISSED)
            // Removed: ACTION_SUPPRESS_OVERLAY - overlay no longer auto-dismisses
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(overlayDismissReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(overlayDismissReceiver, filter)
        }
        Log.d(TAG, "Registered overlay dismiss receiver")
        
        // Content is now loaded on-demand from SQLite, no preloading needed
        // OverlayService.preloadContent(applicationContext)
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                // For Android 14+ (API 34), we need to handle specific foreground service types if specified in manifest.
                // dataSync is used here.
                startForeground(NOTIFICATION_ID, createNotification(), android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(NOTIFICATION_ID, createNotification())
            }
        } catch (e: Exception) {
             // In Android 12+ (API 31+), starting foreground service from background is restricted.
             // If system tries to restart us (START_STICKY) while in bg, this might crash.
             // We catch it and stop safely.
             if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && 
                 e is android.app.ForegroundServiceStartNotAllowedException) {
                 Log.e(TAG, "Cannot start foreground service from background", e)
                 
                 // Set flag so MainActivity can restart us when app comes to foreground
                 val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                 prefs.edit().putBoolean("service_needs_restart", true).apply()
             } else {
                 Log.e(TAG, "Error starting foreground service", e)
             }
             stopSelf()
             return START_NOT_STICKY
        }
        startMonitoring()
        // Changed from START_STICKY to START_REDELIVER_INTENT for better restart semantics
        // This ensures the last intent is redelivered if the service is killed and restarted
        return START_REDELIVER_INTENT
    }
    
    override fun onTaskRemoved(rootIntent: Intent?) {
        Log.d(TAG, "Task removed (app swiped away) - scheduling service restart")
        super.onTaskRemoved(rootIntent)
        
        // Set restart flag for when user reopens app
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("service_needs_restart", true).apply()
        
        // Try to restart via alarm (allowed even after task removal)
        try {
            val restartIntent = Intent(applicationContext, ServiceRestartReceiver::class.java)
            val pendingIntent = android.app.PendingIntent.getBroadcast(
                applicationContext,
                12345, // Unique request code for service restart
                restartIntent,
                android.app.PendingIntent.FLAG_ONE_SHOT or android.app.PendingIntent.FLAG_IMMUTABLE
            )
            
            val alarmManager = getSystemService(Context.ALARM_SERVICE) as android.app.AlarmManager
            // Schedule restart in 5 seconds
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    android.app.AlarmManager.RTC_WAKEUP,
                    System.currentTimeMillis() + 5000,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    android.app.AlarmManager.RTC_WAKEUP,
                    System.currentTimeMillis() + 5000,
                    pendingIntent
                )
            }
            Log.d(TAG, "Scheduled service restart via alarm")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to schedule restart alarm", e)
        }
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            .unregisterOnSharedPreferenceChangeListener(this)
        
        // Unregister overlay dismiss receiver
        try {
            unregisterReceiver(overlayDismissReceiver)
            Log.d(TAG, "Unregistered overlay dismiss receiver")
        } catch (e: Exception) {
            Log.e(TAG, "Error unregistering overlay dismiss receiver", e)
        }
    }

    override fun onSharedPreferenceChanged(sharedPreferences: android.content.SharedPreferences?, key: String?) {
        if (key == KEY_BLOCKED_APPS || key == "flutter.$KEY_BLOCKED_APPS") {
            loadBlockedApps()
        }
    }
    
    private fun loadBlockedApps() {
        try {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val jsonString = prefs.getString(KEY_BLOCKED_APPS, "[]") ?: "[]"
            
            val cleaned = jsonString.replace("[", "").replace("]", "").replace("\"", "")
            val list = cleaned.split(",").map { it.trim() }.filter { it.isNotEmpty() }
            
            if (blockedPackages.toSet() != list.toSet()) {
                blockedPackages.clear()
                blockedPackages.addAll(list)
                Log.d(TAG, "Loaded ${blockedPackages.size} blocked apps")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error loading blocked apps", e)
        }
    }
    
    private fun startMonitoring() {
        if (isRunning) {
             Log.d(TAG, "startMonitoring called but already running")
             return
        }
        Log.d(TAG, "Starting monitoring loop...")
        isRunning = true
        
        handler.post(object : Runnable {
            override fun run() {
                if (!isRunning) {
                     Log.d(TAG, "Monitoring loop stopped because isRunning is false")
                     return
                }
                
                // Log.d(TAG, "Monitoring loop tick...") // Commented out to avoid spam, uncomment if needed

                
                // --- PRIORITY 1: Check if user is interacting with notification shade ---
                // When notification shade is open or user recently interacted with a notification,
                // we suppress TRIGGERING new overlays (but don't dismiss existing ones)
                val isSuppressed = HesnAccessibilityService.shouldSuppressOverlay(this@HesnMonitorService)
                
                val foregroundApp = getForegroundApp()
                
                // If SystemUI is active (notification shade, quick settings, etc.)
                // Skip this monitoring tick entirely - don't trigger OR dismiss overlay
                if (foregroundApp == "com.android.systemui" || isSystemUIPriority() || isSuppressed) {
                    // Don't auto-dismiss overlay - just skip processing this tick
                    // Overlay stays visible and will only be dismissed by user interaction
                    handler.postDelayed(this, POLL_INTERVAL_MS)
                    return
                }
                
                // --- PRIORITY 2: Blocked App Detection ---
                
                // Case 1: User is in a blocked app
                if (foregroundApp != null && blockedPackages.contains(foregroundApp)) {
                    Log.d(TAG, "Foreground app IS blocked: $foregroundApp")
                    nonBlockedScanCount = 0
                    
                    // Show overlay only if:
                    // - Not already showing AND
                    // - Not already shown and dismissed in this session
                    if (!overlayShowing && !overlayShownThisSession) {
                        Log.d(TAG, "User OPENED blocked app: $foregroundApp - triggering overlay")
                        showOverlay(isNewAppTransition = true)
                    }
                }
                // Case 2: Overlay is showing and user switched apps - keep overlay visible
                else if (foregroundApp != null && overlayShowing) {
                    // Ignore if the foreground app is our own app
                    if (foregroundApp == packageName) {
                        nonBlockedScanCount = 0
                        handler.postDelayed(this, POLL_INTERVAL_MS)
                        return
                    }
                    // Overlay stays visible - user must swipe or tap to dismiss
                }
                // Case 3: User left blocked apps - reset session flag
                else if (foregroundApp != null && !blockedPackages.contains(foregroundApp)) {
                    if (overlayShownThisSession) {
                        Log.d(TAG, "User left blocked apps (now in $foregroundApp) - resetting session")
                        overlayShownThisSession = false
                    }
                }
                
                handler.postDelayed(this, POLL_INTERVAL_MS)
            }
        })
    }
    
    private fun getForegroundApp(): String? {
        try {
            val usageStatsManager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val endTime = System.currentTimeMillis()
            val startTime = endTime - 10000L // 10s window
            
            val usageEvents = usageStatsManager.queryEvents(startTime, endTime)
            val event = android.app.usage.UsageEvents.Event()
            
            var lastResumedPackage: String? = null
            var lastEventTime: Long = 0
            var lastEventType: Int = -1
            
            // We want the ABSOLUTE last event to know if we are still "IN" the app
            while (usageEvents.hasNextEvent()) {
                usageEvents.getNextEvent(event)
                if (event.timeStamp > lastEventTime) {
                    lastEventTime = event.timeStamp
                    lastEventType = event.eventType
                    
                    if (event.eventType == android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED ||
                        event.eventType == 1) { // 1 is MOVE_TO_FOREGROUND
                        lastResumedPackage = event.packageName
                    }
                }
            }
            
            // If the very last event was a "PAUSE" or "MOVE_TO_BACKGROUND", 
            // and it happened recently, we consider ourselves NOT in the app anymore.
            // This helps distinguish between "I pulled the shade" (PAUSE) and "I am in the app".
            if (lastEventType == android.app.usage.UsageEvents.Event.ACTIVITY_PAUSED || 
                lastEventType == 2) { // 2 is MOVE_TO_BACKGROUND
                if (endTime - lastEventTime < 2000) { // If it paused in the last 2 seconds
                     Log.v(TAG, "Detected recent PAUSE/BACKGROUND event for $lastResumedPackage - suppressing show")
                     return null 
                }
            }
            
            return lastResumedPackage
        } catch (e: Exception) {
            Log.e(TAG, "Error getting foreground app", e)
            return null
        }
    }

    /**
     * Fallback to check if SystemUI has high priority (indicates interaction with shade/lockscreen)
     */
    private fun isSystemUIPriority(): Boolean {
        try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
            val processes = am.runningAppProcesses
            if (processes != null) {
                for (process in processes) {
                    if (process.processName == "com.android.systemui") {
                        // IMPORTANCE_FOREGROUND is 100, IMPORTANCE_VISIBLE is 200
                        return process.importance <= android.app.ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
                    }
                }
            }
        } catch (e: Exception) {
            // Log.e(TAG, "Error checking process priority", e)
        }
        return false
    }
    
    // In-memory backup for last shown time to handle rapid re-entries
    private var memoryLastShownTime = 0L

    private fun shouldShowOverlay(isNewAppTransition: Boolean = false): Boolean {
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        
        // Use the MAX of disk and memory to be safe
        val diskLastShown = prefs.getLong(KEY_LAST_OVERLAY_SHOWN, 0L)
        val lastShownTime = kotlin.math.max(diskLastShown, memoryLastShownTime)
        
        val currentTime = System.currentTimeMillis()
        val timeSinceLastShown = currentTime - lastShownTime
        
        // Get dynamic interval from prefs (default 10 min)
        // Fix: content might be stored as Long by Flutter, so we need to handle that
        val intervalMinutes = try {
            val value = prefs.getInt(KEY_INTERRUPTION_INTERVAL, 10)
            // Log.d(TAG, "✓ Read interval from prefs: $value (key: $KEY_INTERRUPTION_INTERVAL)")
            value
        } catch (e: ClassCastException) {
            val value = prefs.getLong(KEY_INTERRUPTION_INTERVAL, 10L).toInt()
            // Log.d(TAG, "✓ Read interval from prefs (long): $value")
            value
        }
        
        Log.d(TAG, "Checking throttle: LastShown=$lastShownTime (Disk=$diskLastShown, Mem=$memoryLastShownTime), Current=$currentTime, Diff=$timeSinceLastShown, IntervalMin=$intervalMinutes")

        // Enforce a minimum 20-second interval - BUT bypass for new app transitions
        // When user opens a DIFFERENT blocked app, should always show overlay
        val minIntervalMs = 20 * 1000L
        if (!isNewAppTransition && timeSinceLastShown < minIntervalMs) {
            Log.d(TAG, "Overlay suppressed by minimum 20s interval. Remaining: ${(minIntervalMs - timeSinceLastShown) / 1000}s")
            return false
        }

        // If interval is 0, it means "Every time"
        if (intervalMinutes == 0) {
            Log.d(TAG, "Interval is 0 (Every time), 20s min passed, allowing overlay.")
            return true
        }
        
        val throttleMs = intervalMinutes * 60 * 1000L
        
        val shouldShow = timeSinceLastShown >= throttleMs
        if (!shouldShow) {
            val remainingMin = (throttleMs - timeSinceLastShown) / 1000 / 60
            // Throttle logs: only log every 5 seconds
            val now = System.currentTimeMillis()
            if (now - lastThrottleLogTime > 5000) {
                 Log.d(TAG, "Overlay throttled. Interval: ${intervalMinutes}m, Remaining: ~${remainingMin}m")
                 lastThrottleLogTime = now
            }
        }
        
        return shouldShow
    }
    
    // Log throttling helper
    private var lastThrottleLogTime = 0L

    private fun showOverlay(isNewAppTransition: Boolean = false) {
        // Log.d(TAG, "Attempting to show overlay...") // Too noisy
        
        // Check dismiss lockout to prevent re-triggering during animation/transition
        val timeSinceDismiss = System.currentTimeMillis() - lastDismissTime
        if (timeSinceDismiss < DISMISS_LOCKOUT_MS) {
            Log.d(TAG, "Overlay suppressed by dismiss lockout (${timeSinceDismiss}ms since last dismiss)")
            return
        }
        
        // Check throttle (Frequency + 20s minimum, bypassed for new app transitions)
        if (!shouldShowOverlay(isNewAppTransition)) {
            return
        }

        if (!Settings.canDrawOverlays(this)) {
            Log.e(TAG, "Missing overlay permission - cannot show overlay")
            return
        }
        
        // Check accessibility suppression
        if (HesnAccessibilityService.shouldSuppressOverlay(this)) {
            Log.d(TAG, "Overlay suppressed by Accessibility state")
            return
        }

        Log.d(TAG, "Showing overlay now! (Permission OK, Throttle OK)")
        
        // [FIX] Save the current time as last shown time IMPERATIVELY BEFORE showing
        // This prevents retry loops if the show fails or process dies, enforcing the cooldown
        val now = System.currentTimeMillis()
        memoryLastShownTime = now // Update memory immediately
        
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        // Use commit() for synchronous save to disk to ensure it persists across process death
        prefs.edit().putLong(KEY_LAST_OVERLAY_SHOWN, now).commit()
        Log.d(TAG, "Saved last shown time (pre-show): $now")

        try {
            // New Feature: Prayer Check
            // Check if ANY prayer times have passed and not been completed
            val missedPrayers = checkForIncompletePrayers()
            
            val intent = Intent(this, OverlayService::class.java).apply {
                if (missedPrayers.isNotEmpty()) {
                    // Convert list to JSON string
                    val jsonArray = org.json.JSONArray()
                    for ((name, time) in missedPrayers) {
                        val obj = org.json.JSONObject()
                        obj.put("name", name)
                        obj.put("time", time)
                        jsonArray.put(obj)
                    }
                    putExtra("missed_prayers_json", jsonArray.toString())
                    
                    Log.d(TAG, "Attached ${missedPrayers.size} missed prayers")
                }
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            
            overlayShowing = true
            
        } catch (e: Exception) {
            Log.e(TAG, "Failed to show overlay", e)
        }
    }
    
    private fun checkForIncompletePrayers(): List<Pair<String, Long>> {
        val missedPrayers = mutableListOf<Pair<String, Long>>()
        try {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val today = java.time.LocalDate.now().toString()
            
            // Read prayer times
            val prayerTimes = mapOf(
                "Fajr" to prefs.getLong(Constants.PrayerKeys.FAJR, 0L),
                "Dhuhr" to prefs.getLong(Constants.PrayerKeys.DHUHR, 0L),
                "Asr" to prefs.getLong(Constants.PrayerKeys.ASR, 0L),
                "Maghrib" to prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L),
                "Isha" to prefs.getLong(Constants.PrayerKeys.ISHA, 0L)
            )
            
            val now = System.currentTimeMillis()
            
            // Iterate through prayers to find ALL passed prayers that were not completed
            
            // Filter only passed prayers
            val passedPrayers = prayerTimes.filter { it.value > 0 && it.value < now }
            
            // Sort by time ascending (earliest first) or descending?
            // Usually usually list them in order: Fajr, Dhuhr... 
            // Let's sort by time ascending.
            val sortedPrayers = passedPrayers.entries.sortedBy { it.value }
            
            for ((name, time) in sortedPrayers) {
                // Check if time matches today
                val timeDate = java.time.Instant.ofEpochMilli(time)
                    .atZone(java.time.ZoneId.systemDefault())
                    .toLocalDate()
                    .toString()
                
                // Log.d(TAG, "Checking prayer: $name ($timeDate) vs Today ($today). Completed? Key=$completionKey")
                
                if (timeDate != today) {
                    Log.d(TAG, "Skipping $name because date $timeDate != $today")
                    continue
                }

                // Check if completed
                val completionKey = Constants.PrayerKeys.getCompletedKey(today, name)
                val isCompleted = prefs.getBoolean(completionKey, false)
                
                if (!isCompleted) {
                    missedPrayers.add(Pair(name, time))
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking prayer status", e)
        }
        return missedPrayers
    }
    
    // NOTE: This function is now only called internally when needed
    // User-initiated dismissals come through the broadcast receiver
    private fun dismissOverlay() {
        overlayShowing = false
    }
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Hisn Protection",
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = "Keeps Hisn protection active"
                setShowBadge(false)
            }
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

        val titleText = getAdhkarForTitle()

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(titleText)
            .setContentText("Hisn Protection Active")
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setVisibility(NotificationCompat.VISIBILITY_SECRET)  // Hide from lock screen
            .setShowWhen(false)  // Hide timestamp
            .setSilent(true)  // No sound or vibration
            .build()
    }

    private fun getAdhkarForTitle(): String {
        try {
            val hisnDb = getDatabasePath("hisnul_muslim.sqlite")
            if (!hisnDb.exists()) return "Hisn Protection Active"

            val db = SQLiteDatabase.openDatabase(hisnDb.path, null, SQLiteDatabase.OPEN_READONLY)
            var text = ""

            // 1. Try Favorites (User Request: fetch random adhkar from user_favorites)
            try {
                val favCursor = db.rawQuery("SELECT a.arabic_text FROM adhkar a JOIN user_favorites f ON a.id = f.adhkar_id ORDER BY RANDOM() LIMIT 1", null)
                if (favCursor.moveToFirst()) {
                    val colIdx = favCursor.getColumnIndex("arabic_text")
                    if (colIdx != -1) text = favCursor.getString(colIdx)
                }
                favCursor.close()
            } catch (e: Exception) {
                // Table might not exist or other error
            }

            // 2. Fallback to Time-Based/General if no favorites found
            if (text.isEmpty()) {
                val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                val pFajr = prefs.getLong(Constants.PrayerKeys.FAJR, 0L)
                val pDhuhr = prefs.getLong(Constants.PrayerKeys.DHUHR, 0L)
                val pAsr = prefs.getLong(Constants.PrayerKeys.ASR, 0L)
                val pMaghrib = prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L)
                val now = System.currentTimeMillis()

                var categoryId = 0
                if (pFajr > 0 && pDhuhr > 0 && now >= pFajr && now < pDhuhr) {
                    categoryId = 1 // Morning
                } else if (pAsr > 0 && pMaghrib > 0 && now >= pAsr && now < pMaghrib) {
                    categoryId = 2 // Evening
                }

                val cursor = if (categoryId > 0) {
                     db.rawQuery("SELECT arabic_text FROM adhkar WHERE category_id = $categoryId ORDER BY RANDOM() LIMIT 1", null)
                } else {
                     db.rawQuery("SELECT arabic_text FROM adhkar ORDER BY RANDOM() LIMIT 1", null)
                }

                if (cursor.moveToFirst()) {
                    val colIdx = cursor.getColumnIndex("arabic_text")
                    if (colIdx != -1) text = cursor.getString(colIdx)
                }
                cursor.close()
            }
            
            db.close()
            
            if (text.isEmpty()) return "Hisn Protection Active"
            
            // Simple cleanup: remove trailing numbers in parenthesis
            return text.replace(Regex("\\s*\\(\\d+\\)\\s*$"), "")
            
        } catch (e: Exception) {
            Log.e(TAG, "Error fetching adhkar for notification", e)
            return "Hisn Protection Active"
        }
    }
}