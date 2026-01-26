package com.example.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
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
    private val POLL_INTERVAL_MS = 3000L
    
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
                Log.d(TAG, "Received overlay dismissed broadcast - restoring monitor notification")
                overlayShowing = false
                
                // Restore the monitor notification since overlay is gone
                 try {
                    // We need to restart foreground to show the notification again
                    // Just calling startForeground updates it if service is running
                    startForeground(NOTIFICATION_ID, createNotification())
                } catch (e: Exception) {
                    Log.e(TAG, "Error restoring monitor notification", e)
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
        
        // Register broadcast receiver for overlay dismissal notifications
        val filter = android.content.IntentFilter(OverlayService.ACTION_OVERLAY_DISMISSED)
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

                
                val foregroundApp = getForegroundApp()
                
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
            val startTime = endTime - 10000L
            
            // Try queryEvents first (more accurate)
            val usageEvents = usageStatsManager.queryEvents(startTime, endTime)
            val event = android.app.usage.UsageEvents.Event()
            
            var lastResumedPackage: String? = null
            var lastResumedTime: Long = 0
            
            while (usageEvents.hasNextEvent()) {
                usageEvents.getNextEvent(event)
                if (event.eventType == android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED ||
                    event.eventType == 1) {
                    if (event.timeStamp > lastResumedTime) {
                        lastResumedPackage = event.packageName
                        lastResumedTime = event.timeStamp
                    }
                }
            }
            
            // Fallback to queryUsageStats
            if (lastResumedPackage == null) {
                val usageStatsList = usageStatsManager.queryUsageStats(
                    UsageStatsManager.INTERVAL_DAILY, 
                    startTime, 
                    endTime
                )
                
                if (usageStatsList.isNotEmpty()) {
                    val mostRecent = usageStatsList.maxByOrNull { it.lastTimeUsed }
                    if (mostRecent != null && mostRecent.lastTimeUsed > endTime - 5000) {
                        lastResumedPackage = mostRecent.packageName
                    }
                }
            }
            
            return lastResumedPackage
        } catch (e: Exception) {
            Log.e(TAG, "Error getting foreground app", e)
            return null
        }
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

        // If interval is 0, it means "Always"
        if (intervalMinutes == 0) {
            Log.d(TAG, "Interval is 0 (Always show), allowing overlay.")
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
        
        // Check if we should throttle the overlay display
        if (!shouldShowOverlay()) {
            Log.d(TAG, "Overlay throttled by time interval")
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
            
            // Hide OUR notification while overlay is showing to reduce clutter
            // We stay alive because the OverlayService is now foreground (or we rely on OS grace period)
            // But OverlayService starts separate process? No, same process usually.
            // Safe approach: We are bound or started. 
            // If we call stopForeground(STOP_FOREGROUND_REMOVE), we might be killed if system is aggressive,
            // BUT OverlayService is also a foreground service in the same app process, so the process remains foreground.
            // So this is safe.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
            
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
                NotificationManager.IMPORTANCE_MIN
            ).apply {
                description = "Keeps Hisn protection active"
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
    
    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection Active")
            .setContentText("Monitoring based on your settings")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setShowWhen(false)
            .build()
    }
}