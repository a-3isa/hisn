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
    private val POLL_INTERVAL_MS = 1000L
    
    private var isRunning = false
    private val handler = Handler(Looper.getMainLooper())
    private var blockedPackages = HashSet<String>()
    private var lastBlockedPackage = ""
    private var overlayShowing = false
    private var overlayView: android.view.View? = null
    
    companion object {
        const val SHARED_PREFS_NAME = "FlutterSharedPreferences"
        const val KEY_BLOCKED_APPS = "flutter.blocked_apps_list"
        const val KEY_LAST_OVERLAY_SHOWN = "flutter.last_overlay_shown_time"
        const val OVERLAY_THROTTLE_MS = 10 * 60 * 1000L // 10 minutes in milliseconds
    }
    
    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.registerOnSharedPreferenceChangeListener(this)
        
        loadBlockedApps()
        
        // Preload overlay content in background for instant display
        OverlayService.preloadContent(applicationContext)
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
        if (isRunning) return
        isRunning = true
        
        handler.post(object : Runnable {
            override fun run() {
                if (!isRunning) return
                
                val foregroundApp = getForegroundApp()
                
                // Case 1: User opened a blocked app
                if (foregroundApp != null && blockedPackages.contains(foregroundApp)) {
                    if (!overlayShowing || lastBlockedPackage != foregroundApp) {
                        Log.d(TAG, "Blocked app detected: $foregroundApp")
                        lastBlockedPackage = foregroundApp
                        showOverlay()
                    }
                }
                // Case 2: User left the blocked app (home button, switched app, etc.)
                else if (foregroundApp != null && overlayShowing) {
                    Log.d(TAG, "User left blocked app, dismissing overlay")
                    dismissOverlay()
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
        
        return timeSinceLastShown >= OVERLAY_THROTTLE_MS
    }
    
    private fun showOverlay() {
        if (!Settings.canDrawOverlays(this)) {
            Log.e(TAG, "Missing overlay permission")
            return
        }
        
        // Check if we should throttle the overlay display
        if (!shouldShowOverlay()) {
            Log.d(TAG, "Overlay throttled - shown too recently")
            return
        }
        
        try {
            Log.d(TAG, "Showing overlay for: $lastBlockedPackage")
            OverlayService.show(this, lastBlockedPackage)
            overlayShowing = true
            
            // Save the current time as last shown time
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putLong(KEY_LAST_OVERLAY_SHOWN, System.currentTimeMillis()).apply()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to show overlay", e)
        }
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
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection Active")
            .setContentText("Monitoring ${blockedPackages.size} apps")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
}