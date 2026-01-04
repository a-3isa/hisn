package com.example.hisn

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
import androidx.core.app.NotificationCompat

/**
 * Foreground service that monitors app usage using UsageStatsManager.
 * This is a fallback/supplement to the AccessibilityService approach.
 */
class HesnMonitorService : Service(), android.content.SharedPreferences.OnSharedPreferenceChangeListener {
    
    private val TAG = "HesnMonitorService"
    private val CHANNEL_ID = "hesn_monitor_channel"
    private val NOTIFICATION_ID = 1001
    private val POLL_INTERVAL_MS = 1000L // Check every second
    
    private var isRunning = false
    private val handler = Handler(Looper.getMainLooper())
    private var blockedPackages = HashSet<String>()
    private var lastCheckedPackage = ""
    private var lastInterventionTime = 0L
    private val COOLDOWN_MS = 3000L // 3 second cooldown between interventions
    
    // Track activities of currently blocked app to avoid re-triggering
    private var currentBlockedAppActivities = mutableListOf<String>()
    
    // Home button watcher
    private var homeWatcher: HomeWatcher? = null
    
    // Preferences
    private var prefs: android.content.SharedPreferences? = null
    
    companion object {
        const val SHARED_PREFS_NAME = "FlutterSharedPreferences"
        const val KEY_BLOCKED_APPS = "flutter.blocked_apps_list"
    }
    
    override fun onCreate() {
        super.onCreate()
        Log.d(TAG, "HesnMonitorService created")
        createNotificationChannel()
        
        // Initialize preferences and listener
        prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs?.registerOnSharedPreferenceChangeListener(this)
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "HesnMonitorService started")
        
        // Start as foreground service with persistent notification
        startForeground(NOTIFICATION_ID, createNotification())
        
        // Load blocked apps initially and start monitoring
        loadBlockedApps()
        startMonitoring()
        
        return START_STICKY // Restart if killed
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        handler.removeCallbacksAndMessages(null)
        homeWatcher?.stopWatch()
        homeWatcher = null
        prefs?.unregisterOnSharedPreferenceChangeListener(this)
        Log.d(TAG, "HesnMonitorService destroyed")
    }

    override fun onSharedPreferenceChanged(sharedPreferences: android.content.SharedPreferences?, key: String?) {
        if (key == KEY_BLOCKED_APPS || key == "flutter.$KEY_BLOCKED_APPS") {
            Log.d(TAG, "Blocked apps preference changed, reloading...")
            loadBlockedApps()
        }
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
            
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }
    
    private fun createNotification(): Notification {
        val intent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection Active")
            .setContentText("Your spiritual fortress is guarding you")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
    
    private fun loadBlockedApps() {
        try {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val jsonString = prefs.getString(KEY_BLOCKED_APPS, "[]")
            
            // Avoid parsing and logging if nothing changed
            if (jsonString == null) return

            val cleaned = jsonString.replace("[", "").replace("]", "").replace("\"", "")
            val list = cleaned.split(",").map { it.trim() }.filter { it.isNotEmpty() }
            
            // Only update and log if different
            if (blockedPackages.size != list.size || !blockedPackages.containsAll(list)) {
                blockedPackages.clear()
                blockedPackages.addAll(list)
                Log.d(TAG, "Loaded ${blockedPackages.size} blocked apps: $blockedPackages")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error loading blocked apps", e)
        }
    }
    
    private var logCounter = 0
    
    private fun startMonitoring() {
        if (isRunning) return
        isRunning = true
        
        // Setup home button watcher
        homeWatcher = HomeWatcher(this)
        homeWatcher?.setOnHomePressedListener(object : HomeWatcher.OnHomePressedListener {
            override fun onHomePressed() {
                Log.d(TAG, "Home pressed - clearing blocked app state")
                currentBlockedAppActivities.clear()
                lastCheckedPackage = ""
            }
            
            override fun onHomeLongPressed() {
                Log.d(TAG, "Home long pressed - clearing blocked app state")
                currentBlockedAppActivities.clear()
                lastCheckedPackage = ""
            }
        })
        homeWatcher?.startWatch()
        
        // Log initial blocked apps
        Log.d(TAG, "🚀 Starting monitoring with ${blockedPackages.size} blocked apps: $blockedPackages")
        
        handler.post(object : Runnable {
            override fun run() {
                if (!isRunning) return
                
                // Check current foreground app
                val foregroundApp = getForegroundApp()
                
                // Verbose logging every 5 iterations (5 seconds)
                logCounter++
                if (logCounter % 5 == 0) {
                    Log.d(TAG, "📊 Poll #$logCounter: foreground=$foregroundApp, blocked=${blockedPackages.size} apps, lastChecked=$lastCheckedPackage")
                }
                
                if (foregroundApp != null && 
                    foregroundApp != lastCheckedPackage &&
                    blockedPackages.contains(foregroundApp)) {
                    
                    Log.d(TAG, "🚫 Blocked app detected via UsageStats: $foregroundApp")
                    lastCheckedPackage = foregroundApp
                    currentBlockedAppActivities.clear() // New blocked app, reset activity tracking
                    triggerIntervention()
                } else if (foregroundApp != null && !blockedPackages.contains(foregroundApp)) {
                    // User switched to a non-blocked app, reset state
                    if (lastCheckedPackage.isNotEmpty() && blockedPackages.contains(lastCheckedPackage)) {
                        Log.d(TAG, "User left blocked app, clearing state")
                        currentBlockedAppActivities.clear()
                        lastCheckedPackage = ""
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
            // Use a longer window (10 seconds) to ensure we catch events
            val startTime = endTime - 10000L
            
            // First try queryEvents for real-time detection
            val usageEvents = usageStatsManager.queryEvents(startTime, endTime)
            val event = android.app.usage.UsageEvents.Event()
            
            var lastResumedPackage: String? = null
            var lastResumedTime: Long = 0
            
            while (usageEvents.hasNextEvent()) {
                usageEvents.getNextEvent(event)
                // Look for ACTIVITY_RESUMED or MOVE_TO_FOREGROUND events
                if (event.eventType == android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED ||
                    event.eventType == 1) { // MOVE_TO_FOREGROUND = 1
                    if (event.timeStamp > lastResumedTime) {
                        lastResumedPackage = event.packageName
                        lastResumedTime = event.timeStamp
                    }
                }
            }
            
            // If queryEvents didn't return anything, try queryUsageStats as fallback
            if (lastResumedPackage == null) {
                val usageStatsList = usageStatsManager.queryUsageStats(
                    UsageStatsManager.INTERVAL_DAILY, 
                    startTime, 
                    endTime
                )
                
                if (usageStatsList.isNotEmpty()) {
                    // Find the most recently used app
                    val sorted = usageStatsList.sortedByDescending { it.lastTimeUsed }
                    val mostRecent = sorted.firstOrNull()
                    if (mostRecent != null && mostRecent.lastTimeUsed > endTime - 5000) {
                        // Only consider if it was used in the last 5 seconds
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
    
    private fun triggerIntervention() {
        // Check cooldown to prevent spam
        val now = System.currentTimeMillis()
        if (now - lastInterventionTime < COOLDOWN_MS) {
            Log.d(TAG, "Intervention on cooldown, skipping")
            return
        }
        
        // Check overlay permission
        if (!Settings.canDrawOverlays(this)) {
            Log.e(TAG, "❌ Missing overlay permission - cannot show intervention")
            return
        }
        
        Log.d(TAG, "Launching intervention for: $lastCheckedPackage")
        
        try {
            // Launch overlay service (creates system overlay window + launches Flutter activity)
            OverlayService.show(this, lastCheckedPackage)
            lastInterventionTime = now
            
            Log.d(TAG, "✅ Intervention launched via OverlayService")
        } catch (e: Exception) {
            Log.e(TAG, "❌ Failed to launch intervention: ${e.message}", e)
        }
    }
}
