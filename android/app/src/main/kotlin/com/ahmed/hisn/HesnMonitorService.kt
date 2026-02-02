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

class HesnMonitorService : Service(), android.content.SharedPreferences.OnSharedPreferenceChangeListener {
    
    private val TAG = "HesnMonitorService"
    private val CHANNEL_ID = "hesn_monitor_channel"
    private val NOTIFICATION_ID = 1001
    private val POLL_INTERVAL_MS = 1000L
    
    private var isRunning = false
    private val handler = Handler(Looper.getMainLooper())
    private var blockedPackages = HashSet<String>()
    private var lastBlockedPackage = ""
    private var overlayShowing = false
    private var overlayView: android.view.View? = null
    
    // BroadcastReceiver to listen for overlay dismissal from OverlayService
    private val overlayDismissReceiver = object : android.content.BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == OverlayService.ACTION_OVERLAY_DISMISSED) {
                Log.d(TAG, "Received overlay dismissed broadcast - resetting overlayShowing")
                overlayShowing = false
                // Don't reset lastBlockedPackage here, let the throttle logic handle re-display
            } else if (intent?.action == HesnAccessibilityService.ACTION_SUPPRESS_OVERLAY) {
                if (overlayShowing) {
                    Log.d(TAG, "Received immediate suppression broadcast - dismissing")
                    dismissOverlay()
                }
            }
        }
    }
    
    companion object {
        const val SHARED_PREFS_NAME = Constants.PREFS_NAME
        const val KEY_BLOCKED_APPS = Constants.PrefKeys.BLOCKED_APPS_LIST
        const val KEY_LAST_OVERLAY_SHOWN = Constants.PrefKeys.LAST_OVERLAY_SHOWN_TIME
        const val KEY_INTERRUPTION_INTERVAL = Constants.PrefKeys.INTERRUPTION_INTERVAL_MINUTES
        // OLD: const val OVERLAY_THROTTLE_MS = 10 * 60 * 1000L 
    }
    
    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.registerOnSharedPreferenceChangeListener(this)
        
        loadBlockedApps()
        
        // Register broadcast receiver for overlay dismissal and suppression notifications
        val filter = android.content.IntentFilter().apply {
            addAction(OverlayService.ACTION_OVERLAY_DISMISSED)
            addAction(HesnAccessibilityService.ACTION_SUPPRESS_OVERLAY)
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
        startForeground(NOTIFICATION_ID, createNotification())
        startMonitoring()
        return START_STICKY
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

                
                // --- PRIORITY 1: SystemUI / Notification Shade Suppression ---
                if (HesnAccessibilityService.shouldSuppressOverlay(this@HesnMonitorService)) {
                    if (overlayShowing) {
                        Log.d(TAG, "Suppression active - dismissing overlay immediately")
                        dismissOverlay()
                    }
                    handler.postDelayed(this, POLL_INTERVAL_MS)
                    return
                }

                val foregroundApp = getForegroundApp()
                
                // Redundant but safe check for SystemUI via UsageStats or Process priority
                if (foregroundApp == "com.android.systemui" || isSystemUIPriority()) {
                    if (overlayShowing) {
                        Log.d(TAG, "SystemUI detected in foreground - dismissing overlay")
                        dismissOverlay()
                    }
                    handler.postDelayed(this, POLL_INTERVAL_MS)
                    return
                }
                
                // --- PRIORITY 2: Blocked App Detection ---
                
                // Case 1: User opened a blocked app
                if (foregroundApp != null && blockedPackages.contains(foregroundApp)) {
                    Log.d(TAG, "Foreground app IS blocked: $foregroundApp")
                    if (!overlayShowing || lastBlockedPackage != foregroundApp) {
                        Log.d(TAG, "Blocked app detected: $foregroundApp. overlayShowing=$overlayShowing, lastBlocked=$lastBlockedPackage")
                        lastBlockedPackage = foregroundApp
                        showOverlay()
                    } else {
                         Log.d(TAG, "Overlay already showing for $foregroundApp")
                    }
                }
                // Case 2: User left the blocked app (home button, switched app, etc.)
                else if (foregroundApp != null && overlayShowing) {
                    val isBlocked = blockedPackages.contains(foregroundApp)
                    Log.d(TAG, "User left blocked app? Current: $foregroundApp, IsBlocked: $isBlocked, OverlayShowing: $overlayShowing")
                    
                    // Only dismiss if we moved to a NON-blocked app
                    if (!isBlocked) {
                         Log.d(TAG, "Dismissing overlay because current app $foregroundApp is not blocked")
                         dismissOverlay()
                    }
                } else if (foregroundApp != null) {
                    // Log.v(TAG, "App in foreground: $foregroundApp (Not Blocked)")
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
    
    private fun shouldShowOverlay(): Boolean {
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        val lastShownTime = prefs.getLong(KEY_LAST_OVERLAY_SHOWN, 0L)
        val currentTime = System.currentTimeMillis()
        val timeSinceLastShown = currentTime - lastShownTime
        
        // Get dynamic interval from prefs (default 10 min)
        // Fix: content might be stored as Long by Flutter, so we need to handle that
        val intervalMinutes = try {
            val value = prefs.getInt(KEY_INTERRUPTION_INTERVAL, 10)
            Log.d(TAG, "✓ Read interval from prefs: $value (key: $KEY_INTERRUPTION_INTERVAL)")
            value
        } catch (e: ClassCastException) {
            val value = prefs.getLong(KEY_INTERRUPTION_INTERVAL, 10L).toInt()
            Log.d(TAG, "✓ Read interval from prefs (long): $value")
            value
        }
        
        // Debug: Log all SharedPreferences keys
        val allPrefs = prefs.all
        Log.d(TAG, "SharedPreferences file: $SHARED_PREFS_NAME")
        Log.d(TAG, "All keys in SharedPreferences (${allPrefs.size} total):")
        for ((key, value) in allPrefs) {
            Log.d(TAG, "  - $key = $value (${value?.javaClass?.simpleName})")
        }
        Log.d(TAG, "Looking for key: '$KEY_INTERRUPTION_INTERVAL'")
        Log.d(TAG, "Key exists: ${allPrefs.containsKey(KEY_INTERRUPTION_INTERVAL)}")
        
        Log.d(TAG, "Checking throttle: LastShown=$lastShownTime, Current=$currentTime, Diff=$timeSinceLastShown, IntervalMin=$intervalMinutes")

        // Enforce a minimum 20-second interval regardless of settings
        val minIntervalMs = 20 * 1000L
        if (timeSinceLastShown < minIntervalMs) {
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
            Log.d(TAG, "Overlay throttled. Interval: ${intervalMinutes}m, Remaining: ~${remainingMin}m")
        }
        
        return shouldShow
    }
    
    private fun showOverlay() {
        Log.d(TAG, "Attempting to show overlay...")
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
        
        try {
            // New Feature: Prayer Check
            // Check if ANY prayer times have passed and not been completed
            val missedPrayers = checkForIncompletePrayers()
            
            val intent = Intent(this, OverlayService::class.java).apply {
                putExtra("package_name", lastBlockedPackage)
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
            
            // Save the current time as last shown time
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putLong(KEY_LAST_OVERLAY_SHOWN, System.currentTimeMillis()).apply()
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
    
    private fun dismissOverlay() {
        OverlayService.dismiss(this)
        overlayShowing = false
        lastBlockedPackage = ""
    }
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Hisn Protection",
                NotificationManager.IMPORTANCE_LOW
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

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection Active")
            // .setContentText("Monitoring ${blockedPackages.size} apps")
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
}