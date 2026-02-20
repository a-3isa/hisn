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
import androidx.core.app.ServiceCompat

import com.ahmed.hisn.ContentManager
import com.ahmed.hisn.ContentWithMetadata

class HesnMonitorService : Service(), android.content.SharedPreferences.OnSharedPreferenceChangeListener {
    
    private val TAG = "HesnMonitorService"
    private val CHANNEL_ID = "hesn_monitor_channel"
    private val NOTIFICATION_ID = 1001
    private val POLL_INTERVAL_MS = 500L // Faster polling for responsive overlay
    
    @Volatile private var isRunning = false
    private var serviceThread: android.os.HandlerThread? = null
    private var serviceHandler: Handler? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var blockedPackages: Set<String> = emptySet()
    @Volatile private var overlayShowing = false
    private var overlayShownThisSession = false  
    private var lastBlockedPackageName: String? = null // Track specific package for session
    @Volatile private var lastDismissTime: Long = 0L  
    private var nonBlockedScanCount = 0
    private var lastHealthCheckTime = 0L // Track last health check time
    private var lastContentCheckTime = 0L // Track last content notification check time

    
    // Prefetched content for instant overlay
    @Volatile private var nextOverlayContent: ContentWithMetadata? = null
    
    // private var overlayView: android.view.View? = null // Unused
    
    // Dismiss lockout (2s) to prevent re-triggering overlay during dismiss animation.
    // Also acts as safeguard if OverlayService is killed before ACTION_OVERLAY_DISMISSED is processed.
    private val DISMISS_LOCKOUT_MS = 2000L
    
    // If overlay was shown but dismiss broadcast never received (e.g. OverlayService killed), reset state after this delay so overlays can show again.
    private val OVERLAY_STATE_RECOVERY_MS = 25 * 1000L
    private val overlayRecoveryRunnable = Runnable {
        if (overlayShowing) {
            Log.w(TAG, "Overlay state recovery: resetting overlayShowing (no dismiss broadcast received in ${OVERLAY_STATE_RECOVERY_MS / 1000}s)")
            overlayShowing = false
        }
    }
    
    // BroadcastReceiver to listen for overlay events from OverlayService
    private val overlayEventReceiver = object : android.content.BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                OverlayService.ACTION_OVERLAY_DISMISSED -> {
                    Log.d(TAG, "Received ACTION_OVERLAY_DISMISSED (user-initiated)")
                    serviceHandler?.removeCallbacks(overlayRecoveryRunnable)
                    overlayShowing = false
                    overlayShownThisSession = true
                    lastDismissTime = System.currentTimeMillis()
                    Log.d(TAG, "Overlay dismissed: overlayShownThisSession set to true, lastBlockedPackageName=$lastBlockedPackageName")
                }
                OverlayService.ACTION_OVERLAY_SHOWN -> {
                    Log.d(TAG, "Received ACTION_OVERLAY_SHOWN - starting prefetch for next cycle")
                    prefetchContent()
                }
            }
        }
    }
    
    companion object {
        const val SHARED_PREFS_NAME = Constants.PREFS_NAME
        const val KEY_BLOCKED_APPS = Constants.PrefKeys.BLOCKED_APPS_LIST
        const val KEY_LAST_OVERLAY_SHOWN = Constants.PrefKeys.LAST_OVERLAY_SHOWN_TIME
        const val KEY_INTERRUPTION_INTERVAL = Constants.PrefKeys.INTERRUPTION_INTERVAL_MINUTES
        const val KEY_CONTENT_NOTIFICATION_INTERVAL = Constants.PrefKeys.CONTENT_NOTIFICATION_INTERVAL_MINUTES
        const val KEY_LAST_CONTENT_NOTIFICATION_DISMISS = Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME
        const val KEY_CONTENT_NOTIFICATION_SHOWING = Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING
        const val KEY_CONTENT_NOTIFICATION_SHOWN_AT = Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWN_AT
        const val KEY_LAST_CONTENT_NOTIFICATION_SHOW = Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_SHOW_TIME
        const val KEY_ONBOARDING_COMPLETE = Constants.PrefKeys.ONBOARDING_COMPLETE
        const val KEY_LAST_BLOCKED_APP_OPEN = Constants.PrefKeys.LAST_BLOCKED_APP_OPEN_TIME
        const val KEY_SHOW_OVERLAY_DURING_USAGE = Constants.PrefKeys.SHOW_OVERLAY_DURING_USAGE
        const val DISMISS_COOLDOWN_MS = 20 * 1000L  // 20 second cooldown after dismiss
        
        const val CONTENT_NOTIFICATION_CHANNEL_ID = "hesn_content_reminder_channel"
        const val CONTENT_NOTIFICATION_ID = 1002
        const val ACTION_CONTENT_NOTIFICATION_TAPPED = "com.ahmed.hisn.CONTENT_NOTIFICATION_TAPPED"
        
        // Reliability: Alarm heartbeat to reschedule service if killed. 15 min avoids frequent notification touch.
        const val HEARTBEAT_INTERVAL_MS = 15 * 60 * 1000L 
        
        @Volatile var isCurrentlyRunning = false
        @Volatile private var manualStopRequested = false

        fun markManualStopRequested() {
            manualStopRequested = true
        }
        
        /**
         * Check if HesnMonitorService is running and restart it if not.
         * Can be called from other services (AdhanService, etc.) to ensure monitoring stays alive.
         */
        fun checkAndRestartIfNeeded(context: Context): Boolean {
            try {
                val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                val systemCheckRunning = manager.getRunningServices(Int.MAX_VALUE).any { 
                    it.service.className == HesnMonitorService::class.java.name 
                }

                // Guard against stale in-process state when service died without onDestroy callback.
                if (isCurrentlyRunning && !systemCheckRunning) {
                    android.util.Log.w("HesnMonitorService", "Stale running flag detected; service missing from system list")
                    isCurrentlyRunning = false
                }

                if (isCurrentlyRunning && systemCheckRunning) {
                    android.util.Log.d("HesnMonitorService", "Service is running (internal + system check)")
                    return true
                }

                if (systemCheckRunning) {
                    android.util.Log.w("HesnMonitorService", "System reports running while internal flag was false; syncing state")
                    isCurrentlyRunning = true
                    return true
                }
                
                if (!systemCheckRunning) {
                    android.util.Log.w("HesnMonitorService", "Service not running - attempting restart")
                    val intent = Intent(context, HesnMonitorService::class.java)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            context.startForegroundService(intent)
                            android.util.Log.d("HesnMonitorService", "Restarted from health check")
                            return true
                        } catch (e: Exception) {
                            android.util.Log.e("HesnMonitorService", "Failed to restart (background restriction?)", e)
                            // Set flag for MainActivity to restart when app comes to foreground
                            val prefs = context.getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                            prefs.edit().putBoolean("service_needs_restart", true).apply()
                            return false
                        }
                    } else {
                        context.startService(intent)
                        android.util.Log.d("HesnMonitorService", "Restarted from health check")
                        return true
                    }
                }
                
                return false
            } catch (e: Exception) {
                android.util.Log.e("HesnMonitorService", "Error checking/restarting service", e)
                return false
            }
        }
    }
    
    override fun onCreate() {
        super.onCreate()
        isCurrentlyRunning = true
        
        // Initialize background thread for polling
        serviceThread = android.os.HandlerThread("HesnMonitorBackground", android.os.Process.THREAD_PRIORITY_BACKGROUND)
        serviceThread?.start()
        serviceThread?.looper?.let {
            serviceHandler = Handler(it)
        }

        createNotificationChannel()
        createContentNotificationChannel()
        
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.registerOnSharedPreferenceChangeListener(this)
        
        loadBlockedApps()
        
        // Register broadcast receiver for overlay events
        val filter = android.content.IntentFilter().apply {
            addAction(OverlayService.ACTION_OVERLAY_DISMISSED)
            addAction(OverlayService.ACTION_OVERLAY_SHOWN)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(overlayEventReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(overlayEventReceiver, filter)
        }
        Log.d(TAG, "Registered overlay event receiver")
        
        // Content is now loaded on-demand from SQLite, no preloading needed
        // OverlayService.preloadContent(applicationContext)

        // Prefetch content immediately on creation
        prefetchContent()
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Ensure handler thread is initialized (in case service was killed and restarted)
        if (serviceThread == null || serviceHandler == null) {
            Log.w(TAG, "Handler thread missing, reinitializing...")
            serviceThread = android.os.HandlerThread("HesnMonitorBackground", android.os.Process.THREAD_PRIORITY_BACKGROUND)
            serviceThread?.start()
            serviceThread?.looper?.let {
                serviceHandler = Handler(it)
            }
        }
        
        // Ensure broadcast receiver is registered (in case service was restarted)
        try {
            val filter = android.content.IntentFilter().apply {
                addAction(OverlayService.ACTION_OVERLAY_DISMISSED)
                addAction(OverlayService.ACTION_OVERLAY_SHOWN)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(overlayEventReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(overlayEventReceiver, filter)
            }
            Log.d(TAG, "Ensured overlay event receiver is registered")
        } catch (e: Exception) {
            // Already registered or other error - log but continue
            Log.d(TAG, "Receiver registration check: ${e.message}")
        }
        
        // If monitoring loop is already running, refresh notification and heartbeat
        if (isRunning && serviceHandler != null) {
            // Update notification to keep it fresh (prevents Android from killing stale notifications)
            try {
                val notification = createNotification()
                val notificationManager = getSystemService(NotificationManager::class.java)
                notificationManager.notify(NOTIFICATION_ID, notification)
            } catch (e: Exception) {
                Log.e(TAG, "Error updating notification", e)
            }
            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            return START_STICKY
        }
        
        // Service was restarted or first start - initialize everything
        try {
            val notification = createNotification()
            // Use ServiceCompat for better Android 14+ compatibility and service persistence
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) { // Android 14 (API 34)
                // Android 14+ requires proper foreground service type (already declared in manifest)
                // ServiceCompat provides better compatibility and handles edge cases
                ServiceCompat.startForeground(
                    this,
                    NOTIFICATION_ID,
                    notification,
                    android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                )
            } else if (Build.VERSION.SDK_INT >= 29) {
                // Android 10+ (API 29+) requires foreground service type
                ServiceCompat.startForeground(
                    this,
                    NOTIFICATION_ID,
                    notification,
                    android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                )
            } else {
                // Pre-Android 10: standard foreground service
                ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, 0)
            }
        } catch (e: Exception) {
             if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                 e is android.app.ForegroundServiceStartNotAllowedException) {
                 Log.e(TAG, "Cannot start foreground service from background", e)
                 val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                 prefs.edit().putBoolean("service_needs_restart", true).apply()
             } else {
                 Log.e(TAG, "Error starting foreground service", e)
             }
             stopSelf()
             return START_NOT_STICKY
        }
        
        // Ensure monitoring loop starts (even if isRunning was stale)
        isRunning = false // Reset to ensure clean start
        startMonitoring()
        if (nextOverlayContent == null) {
            prefetchContent()
        }
        ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
        lastHealthCheckTime = System.currentTimeMillis()
        return START_STICKY // Use START_STICKY for better auto-restart if killed by system
    }
    
    override fun onTaskRemoved(rootIntent: Intent?) {
        Log.d(TAG, "Task removed (app swiped away) - scheduling service restart")
        super.onTaskRemoved(rootIntent)
        
        // Set restart flag for when user reopens app
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("service_needs_restart", true).apply()

        // Schedule both an immediate attempt and the recurring heartbeat chain.
        ServiceRestartReceiver.scheduleImmediateRestartAlarm(applicationContext)
        ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    override fun onDestroy() {
        val wasManualStop = manualStopRequested
        manualStopRequested = false

        super.onDestroy()
        isCurrentlyRunning = false
        isRunning = false
        serviceHandler?.removeCallbacks(overlayRecoveryRunnable)
        serviceHandler?.removeCallbacksAndMessages(null)
        serviceThread?.quitSafely()
        serviceThread = null
        serviceHandler = null
        
        getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            .unregisterOnSharedPreferenceChangeListener(this)
        
        // Unregister overlay event receiver
        try {
            unregisterReceiver(overlayEventReceiver)
            Log.d(TAG, "Unregistered overlay event receiver")
        } catch (e: Exception) {
            Log.e(TAG, "Error unregistering overlay event receiver", e)
        }

        if (!wasManualStop) {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean("service_needs_restart", true).apply()

            ServiceRestartReceiver.scheduleImmediateRestartAlarm(applicationContext)
            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            ServiceHealthWorker.schedulePeriodic(applicationContext)

            val restarted = checkAndRestartIfNeeded(applicationContext)
            if (restarted) {
                prefs.edit().putBoolean("service_needs_restart", false).apply()
                Log.w(TAG, "Service destroyed unexpectedly - restart requested")
            } else {
                Log.w(TAG, "Service destroyed unexpectedly - restart deferred to next foreground")
            }
        } else {
            Log.d(TAG, "Service destroyed after explicit stop request")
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
            val list = mutableListOf<String>()
            try {
                val arr = org.json.JSONArray(jsonString)
                for (i in 0 until arr.length()) {
                    val item = arr.optString(i)
                    if (item.isNotEmpty()) list.add(item)
                }
            } catch (_: Exception) {
                // Fallback for malformed JSON: treat as empty
                Log.w(TAG, "Blocked apps JSON invalid, using empty list")
            }
            if (blockedPackages.size != list.size || !blockedPackages.containsAll(list)) {
                blockedPackages = list.toSet()
                Log.d(TAG, "Loaded ${blockedPackages.size} blocked apps")
            }
            val persistedPackage = prefs.getString("last_session_package", null)
            if (persistedPackage != null) {
                lastBlockedPackageName = persistedPackage
                overlayShownThisSession = true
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
        if (serviceHandler == null) {
            Log.e(TAG, "Cannot start monitoring: serviceHandler is null!")
            return
        }
        Log.d(TAG, "Starting monitoring loop... (blockedPackages=${blockedPackages.size})")
        isRunning = true
        
        serviceHandler?.post(object : Runnable {
            override fun run() {
                try {
                    if (!isRunning) {
                         Log.d(TAG, "Monitoring loop stopped because isRunning is false")
                         return
                    }
                    
                    // Log.d(TAG, "Monitoring loop tick...") // Commented out to avoid spam, uncomment if needed

                    val now = System.currentTimeMillis()

                    // --- PRIORITY 1: Safety Checks (Standard APIs) ---
                    
                    val foregroundApp = getForegroundApp()
                
                    // If SystemUI is active (Safety Suppression)
                    if (foregroundApp == "com.android.systemui" || isSystemUIPriority()) {
                        // Skip processing - Don't show overlay
                        serviceHandler?.postDelayed(this, POLL_INTERVAL_MS)
                        return
                    }
                    
                    // --- PRIORITY 2: Blocked App Detection ---
                    
                    // Case 1: User is in a blocked app
                    if (foregroundApp != null && blockedPackages.contains(foregroundApp)) {
                        // Log.d(TAG, "Foreground app IS blocked: $foregroundApp")
                        nonBlockedScanCount = 0
                        // Track last time user was in a blocked app (for content notification eligibility)
                        getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putLong(KEY_LAST_BLOCKED_APP_OPEN, System.currentTimeMillis())
                            .apply()
                        
                        // Session Logic: Did we already show for THIS specific app session?
                        val sameSession = overlayShownThisSession && (lastBlockedPackageName == foregroundApp)
                        Log.d(TAG, "Session state: sameSession=$sameSession, overlayShownThisSession=$overlayShownThisSession, lastBlockedPackageName=$lastBlockedPackageName, foregroundApp=$foregroundApp")
                        
                        // Show overlay on app enter: not already showing AND not already shown for this session
                        if (!overlayShowing && !sameSession) {
                            Log.d(TAG, "Triggering overlay for: $foregroundApp")
                            showOverlay(isNewAppTransition = true)
                            
                            // Mark session as active for this package
                            lastBlockedPackageName = foregroundApp
                            
                            // Persist immediately
                            getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                                .edit()
                                .putString("last_session_package", foregroundApp)
                                .apply()
                                
                            // Note: overlayShownThisSession will be set to true when overlay is dismissed
                        }
                        // Show overlay during usage: same app session but interval elapsed (uses same interruption interval)
                        else if (!overlayShowing && sameSession) {
                            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                            val showDuringUsage = prefs.getBoolean(KEY_SHOW_OVERLAY_DURING_USAGE, true)
                            Log.d(TAG, "During usage check: showDuringUsage=$showDuringUsage, sameSession=$sameSession, overlayShownThisSession=$overlayShownThisSession, lastBlockedPackageName=$lastBlockedPackageName, foregroundApp=$foregroundApp")
                            if (showDuringUsage && shouldShowOverlay(isNewAppTransition = false)) {
                                Log.d(TAG, "Triggering overlay during usage for: $foregroundApp")
                                // Reset session flag so dismissal can set it again, enabling next cycle
                                overlayShownThisSession = false
                                showOverlay(isNewAppTransition = false)
                            } else {
                                if (!showDuringUsage) {
                                    Log.d(TAG, "During usage overlay skipped: showDuringUsage=false")
                                } else {
                                    Log.d(TAG, "During usage overlay skipped: shouldShowOverlay() returned false")
                                }
                            }
                        }
                    }
                    // Case 2: Overlay is showing and user switched apps - keep overlay visible
                    else if (foregroundApp != null && overlayShowing) {
                        // Ignore if the foreground app is our own app
                        if (foregroundApp == packageName) {
                            nonBlockedScanCount = 0
                            serviceHandler?.postDelayed(this, POLL_INTERVAL_MS)
                            return
                        }
                    }
                    // Case 3: User left blocked apps - reset session flag
                    else if (foregroundApp != null && !blockedPackages.contains(foregroundApp)) {
                        if (overlayShownThisSession || lastBlockedPackageName != null) {
                            Log.d(TAG, "User left blocked apps (now in $foregroundApp) - resetting session")
                            overlayShownThisSession = false
                            lastBlockedPackageName = null
                            
                            // Clear from persistence
                            getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                                .edit()
                                .remove("last_session_package")
                                .apply()
                        }
                    }
                    
                    // Content notification: show verse/dhikr when user hasn't opened blocked app for X time (or use interval when no blocked apps)
                    // PERFORMANCE: only check every 20 seconds as requested by user
                    if (now - lastContentCheckTime > 20 * 1000L) {
                        lastContentCheckTime = now
                        if (shouldShowContentNotification()) {
                            showContentNotification()
                        }
                    }
                    
                    // Periodic health self-check: Every ~5 minutes, verify we're still running properly
                    // This helps detect if the loop stopped unexpectedly
                    if (now - lastHealthCheckTime > 5 * 60 * 1000L) { // 5 minutes
                        lastHealthCheckTime = now
                        if (!isRunning) {
                            Log.w(TAG, "Health check: isRunning is false but loop is executing - restarting monitoring")
                            isRunning = true // Restart flag
                        }
                        // Verify handler is still valid
                        if (serviceHandler == null) {
                            Log.e(TAG, "Health check: serviceHandler is null - reinitializing")
                            serviceThread = android.os.HandlerThread("HesnMonitorBackground", android.os.Process.THREAD_PRIORITY_BACKGROUND)
                            serviceThread?.start()
                            serviceThread?.looper?.let {
                                serviceHandler = Handler(it)
                            }
                        }
                        // Update foreground notification to keep it fresh (prevents Android from killing stale notifications)
                        // UPDATE: Removed to prevent user annoyance (flashing/sound every 5 mins)
                        // The service is valid as long as startForeground was called once.
                        /*
                        try {
                            val notification = createNotification()
                            val notificationManager = getSystemService(NotificationManager::class.java)
                            notificationManager.notify(NOTIFICATION_ID, notification)
                        } catch (e: Exception) {
                            Log.e(TAG, "Error updating notification in health check", e)
                        }
                        */
                    }
                    
                    // Schedule next iteration
                    serviceHandler?.postDelayed(this, POLL_INTERVAL_MS)
                } catch (e: Exception) {
                    Log.e(TAG, "Error in monitoring loop", e)
                    // Continue monitoring even if there's an error
                    if (isRunning) {
                        serviceHandler?.postDelayed(this, POLL_INTERVAL_MS)
                    }
                }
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
        // [GUARD] If overlay is already visible, do not attempt to show another
        if (overlayShowing) {
            return false
        }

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
                 Log.d(TAG, "Overlay throttled. Interval: ${intervalMinutes}m, Remaining: ~${remainingMin}m (Shown: $timeSinceLastShown ms ago)")
                 lastThrottleLogTime = now
            }
        } else {
             Log.d(TAG, "Overlay ALLOWED. Interval: ${intervalMinutes}m, TimeSinceLast: ${timeSinceLastShown / 1000}s, ThrottleMs: $throttleMs")
        }
        
        return shouldShow
    }
    
    // Log throttling helper
    private var lastThrottleLogTime = 0L

    private fun showOverlay(isNewAppTransition: Boolean = false) {
        // [GUARD] Immediate re-entry guard for visibility
        if (overlayShowing) {
            Log.d(TAG, "Overlay already showing, ignoring request")
            return
        }
        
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
        
        // Removed Accessibility suppression check
        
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
            // New Feature: Prayer + Morning/Evening checks
            val missedPrayers = checkForIncompletePrayers()
            val missingDailyChecks = checkForIncompleteMorningEveningChecks()
            
            val intent = Intent(this, OverlayService::class.java).apply {
                // Attach PREFETCHED content if available
                if (nextOverlayContent != null) {
                    putExtra("prefetched_content", nextOverlayContent)
                    Log.d(TAG, "Attached prefetched content: ${nextOverlayContent?.contentType}")
                }
                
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

                if (missingDailyChecks.isNotEmpty()) {
                    val checksJson = org.json.JSONArray()
                    for (check in missingDailyChecks) {
                        checksJson.put(check)
                    }
                    putExtra("missed_daily_checks_json", checksJson.toString())
                    Log.d(TAG, "Attached ${missingDailyChecks.size} missing daily checks")
                }
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            
            overlayShowing = true
            // Schedule recovery in case OverlayService is killed without sending dismiss broadcast
            serviceHandler?.removeCallbacks(overlayRecoveryRunnable)
            serviceHandler?.postDelayed(overlayRecoveryRunnable, OVERLAY_STATE_RECOVERY_MS)
            
            // Invalidate used content; prefetch cycle will start when ACTION_OVERLAY_SHOWN is received
            nextOverlayContent = null
            // REMOVED: prefetchContent() - triggered by event now to avoid race
            
        } catch (e: Exception) {
            Log.e(TAG, "Failed to show overlay", e)
            overlayShowing = false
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
            
            // Iterate through prayers to find ALL prayers where adhan time has been reached (not completed)
            // Show checkbox as soon as adhan time arrives (now >= prayerTime), not after prayer time passes
            
            // Filter prayers where adhan time has been reached (now >= prayerTime)
            val prayersWithAdhanReached = prayerTimes.filter { it.value > 0 && now >= it.value }
            
            // Sort by time ascending (earliest first)
            val sortedPrayers = prayersWithAdhanReached.entries.sortedBy { it.value }
            
            Log.d(TAG, "Checking prayers with adhan reached: ${sortedPrayers.size} prayers, now=$now")
            
            for ((name, time) in sortedPrayers) {
                // Check if time matches today
                val timeDate = java.time.Instant.ofEpochMilli(time)
                    .atZone(java.time.ZoneId.systemDefault())
                    .toLocalDate()
                    .toString()
                
                if (timeDate != today) {
                    Log.d(TAG, "Skipping $name because date $timeDate != $today")
                    continue
                }

                // Check if completed
                val completionKey = Constants.PrayerKeys.getCompletedKey(today, name)
                val isCompleted = prefs.getBoolean(completionKey, false)
                
                Log.d(TAG, "Prayer $name: adhanTime=$time, now=$now, completed=$isCompleted")
                
                if (!isCompleted) {
                    missedPrayers.add(Pair(name, time))
                    Log.d(TAG, "Added missed prayer: $name (adhan time reached but not completed)")
                }
            }
            
            Log.d(TAG, "Total missed prayers: ${missedPrayers.size}")
        } catch (e: Exception) {
            Log.e(TAG, "Error checking prayer status", e)
        }
        return missedPrayers
    }

    private fun checkForIncompleteMorningEveningChecks(): List<String> {
        val missingChecks = mutableListOf<String>()
        try {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val today = java.time.LocalDate.now().toString()
            val now = System.currentTimeMillis()

            val fajr = prefs.getLong(Constants.PrayerKeys.FAJR, 0L)
            val dhuhr = prefs.getLong(Constants.PrayerKeys.DHUHR, 0L)
            val asr = prefs.getLong(Constants.PrayerKeys.ASR, 0L)
            val maghrib = prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L)

            val inMorningWindow = fajr > 0L && dhuhr > 0L && now >= fajr && now < dhuhr
            if (inMorningWindow) {
                val morningKey = Constants.DailyCheckKeys.getCompletedKey(
                    today,
                    Constants.DailyCheckKeys.MORNING_ADHKAR
                )
                if (!prefs.getBoolean(morningKey, false)) {
                    missingChecks.add(Constants.DailyCheckKeys.MORNING_ADHKAR)
                }
            }

            val inEveningWindow = asr > 0L && maghrib > 0L && now >= asr && now < maghrib
            if (inEveningWindow) {
                val eveningKey = Constants.DailyCheckKeys.getCompletedKey(
                    today,
                    Constants.DailyCheckKeys.EVENING_ADHKAR
                )
                if (!prefs.getBoolean(eveningKey, false)) {
                    missingChecks.add(Constants.DailyCheckKeys.EVENING_ADHKAR)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error checking morning/evening checks", e)
        }
        return missingChecks
    }
    
    /**
     * Load next content in background so it's ready when needed.
     * We clear Flutter scheduled_content first so we don't keep reusing the same item:
     * then getContentWithMetadata() falls back to native 50/50 (Quran/Adhkar) and advances indices.
     */
    private fun prefetchContent() {
        Log.d(TAG, "🔄 Starting prefetchContent (background thread)...")
        Thread {
            try {
                // [FIX] Give Flutter a moment to write new content after dismiss
                Thread.sleep(750)
                
                val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                // Log.d(TAG, "   [DEBUG] Clearing scheduled_content to ensure rotation")
                // REMOVED: Do not clear here! ContentManager handles clearing AFTER reading.
                // prefs.edit().remove(Constants.PrefKeys.SCHEDULED_CONTENT).apply()
                
                nextOverlayContent = ContentManager.getContentWithMetadata(applicationContext)
                Log.d(TAG, "✅ Prefetch complete: type=${nextOverlayContent?.contentType} (surah=${nextOverlayContent?.surahId} ayah=${nextOverlayContent?.ayahNum}) ref=${nextOverlayContent?.reference}")
            } catch (e: Exception) {
                Log.e(TAG, "❌ Error prefetching content", e)
            }
        }.start()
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
                setShowBadge(false)
                enableLights(false)
                enableVibration(false)
                setSound(null, null)
                setLockscreenVisibility(Notification.VISIBILITY_SECRET)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
    
    private fun createContentNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CONTENT_NOTIFICATION_CHANNEL_ID,
                "Content reminder",
                NotificationManager.IMPORTANCE_HIGH // High priority for better visibility and reliability
            ).apply {
                description = "Verse or dhikr when you haven't opened a blocked app for a while"
                enableLights(true)
                enableVibration(true)
                // High priority ensures notification is shown even in Do Not Disturb mode (if app has permission)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
    
    private fun shouldShowContentNotification(): Boolean {
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        
        // 0. Check Onboarding
        if (!prefs.getBoolean(KEY_ONBOARDING_COMPLETE, false)) {
            // Log.d(TAG, "Content notification suppressed: Onboarding in progress")
            return false
        }
        
        // 1. Check Interval
        val intervalMinutes = try {
            prefs.getInt(KEY_CONTENT_NOTIFICATION_INTERVAL, 0)
        } catch (e: ClassCastException) {
            prefs.getLong(KEY_CONTENT_NOTIFICATION_INTERVAL, 0L).toInt()
        }
        
        if (intervalMinutes <= 0) {
            return false
        }

        val now = System.currentTimeMillis()
        val intervalMs = intervalMinutes * 60 * 1000L

        // 2. First-run Check: initialize last dismiss time so we wait a full interval
        if (prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_DISMISS, 0L) == 0L) {
             Log.i(TAG, "First run: initializing last content dismiss time to $now")
             prefs.edit().putLong(KEY_LAST_CONTENT_NOTIFICATION_DISMISS, now).apply()
             return false
        }

        // 2. Check if already showing (with stale flag protection)
        val showing = prefs.getBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, false)
        if (showing) {
            // FIX: Check if the flag is stale (e.g. app crashed while notification was showing)
            // If the "showing" flag has been true for > 2 hours, assume it's stuck and clear it.
            // We use the last dismiss time as a proxy, or ideally we should track "time shown".
            // Since we don't track "time shown", let's use the last DISMISS time. 
            // If last dismiss is very old, it doesn't help. 
            // Let's rely on a fail-safe: if it's "showing" but user hasn't interacted for a long time?
            // Better: When we show, we could save a "shown_time". 
            // For now, let's just assume if it's been "showing" for > 3 hours, it's stuck. 
            // We can check if the notification is actually visible in NotificationManager? 
            // getActiveNotifications() is API 23+.
            
            var isStale = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                try {
                    val nm = getSystemService(NotificationManager::class.java)
                    val active = nm.activeNotifications.any { it.id == CONTENT_NOTIFICATION_ID }
                    if (!active) {
                        // RACE CONDITION PROTECTION: Only count as stale if it's been "showing" for at least 60s
                        val shownAt = prefs.getLong(KEY_CONTENT_NOTIFICATION_SHOWN_AT, 0L)
                        if (System.currentTimeMillis() - shownAt > 60 * 1000L) {
                            Log.w(TAG, "Found stale 'showing' flag (Notification not active for >60s). Resetting.")
                            isStale = true
                        }
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error checking active notifications", e)
                }
            }
            
            if (isStale) {
                prefs.edit().putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, false).apply()
                // Continue to checks
            } else {
                Log.d(TAG, "Content notification suppressed: Already showing")
                return false
            }
        }
        
        // 3.5 Check time since last show (Shown-time cooldown)
        val lastShown = prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_SHOW, 0L)
        if (now - lastShown < intervalMs) {
             val remaining = (intervalMs - (now - lastShown)) / 1000 / 60
             Log.d(TAG, "Content notification suppressed: Cooldown active (Last shown: ${remaining}m ago)")
             return false
        }

        // 3. Check time since last dismiss
        val lastDismiss = prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_DISMISS, 0L)
        
        if (now - lastDismiss < intervalMs) {
            val remaining = (intervalMs - (now - lastDismiss)) / 1000 / 60
            Log.d(TAG, "Content notification suppressed: Cooldown active (Remaining: ${remaining}m)")
            return false
        }
        
        // 4. Check blocked app usage (Don't annoy if user is already being interrupted by overlay)
        if (blockedPackages.isNotEmpty()) {
            val lastBlockedOpen = prefs.getLong(KEY_LAST_BLOCKED_APP_OPEN, 0L)
            if (lastBlockedOpen > 0 && now - lastBlockedOpen < intervalMs) {
                // If user opened a blocked app recently, we count that as an "interaction" 
                // and delay the passive notification to avoid double-interrupting.
                 val remaining = (intervalMs - (now - lastBlockedOpen)) / 1000 / 60
                 Log.d(TAG, "Content notification suppressed: Recent blocked app usage (Remaining: ${remaining}m)")
                return false
            }
        }
        
        Log.d(TAG, "Content notification allowed! (Interval: ${intervalMinutes}m)")
        return true
    }
    
    private fun showContentNotification() {
        try {
            // Health check: Ensure monitoring loop is still running
            if (!isRunning || serviceHandler == null) {
                Log.w(TAG, "Monitoring loop stopped - restarting before showing content notification")
                isRunning = false
                if (serviceHandler == null && serviceThread == null) {
                    serviceThread = android.os.HandlerThread("HesnMonitorBackground", android.os.Process.THREAD_PRIORITY_BACKGROUND)
                    serviceThread?.start()
                    serviceThread?.looper?.let {
                        serviceHandler = Handler(it)
                    }
                }
                startMonitoring()
            }
            
            val content = ContentManager.getContentSnapshotForNotification(applicationContext)
            // Advance index so overlay/last-read and next notification stay in sync
            when (content.contentType) {
                "quran" -> ContentManager.advanceQuranIndexAfterDisplay(
                    applicationContext, 
                    content.lastSurahId, 
                    content.lastAyahNum
                )
                "hisn" -> ContentManager.advanceHisnIndexAfterDisplay(applicationContext)
            }
            
            val now = System.currentTimeMillis()
            getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, true)
                .putLong(KEY_CONTENT_NOTIFICATION_SHOWN_AT, now)
                .putLong(KEY_LAST_CONTENT_NOTIFICATION_SHOW, now)
                .apply()
            val deleteIntent = Intent(this, ContentNotificationDismissReceiver::class.java)
            val deletePending = PendingIntent.getBroadcast(
                this,
                CONTENT_NOTIFICATION_ID,
                deleteIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val openIntent = Intent(this, MainActivity::class.java).apply {
                action = ACTION_CONTENT_NOTIFICATION_TAPPED
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                // T006: Pass content extras for navigation when user taps notification
                putExtra("contentType", content.contentType)
                if (content.contentType == "quran") {
                    putExtra("surahId", content.surahId)
                    putExtra("ayahNum", content.lastAyahNum.takeIf { it > 0 } ?: content.ayahNum)
                } else {
                    putExtra("adhkarId", content.adhkarId)
                    putExtra("categoryName", content.categoryName)
                }
            }
            val contentPending = PendingIntent.getActivity(
                this,
                CONTENT_NOTIFICATION_ID,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            // Remove parentheses from hisn/adhkar text; Quran text already uses ornamental brackets
            val sanitizedText = if (content.contentType == "quran") content.arabicText else content.arabicText.replace("(", "").replace(")", "")
            val notification = NotificationCompat.Builder(this, CONTENT_NOTIFICATION_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification_shield)
                .setContentTitle(if (content.contentType == "quran") ContentManager.getLocalizedContext(this).getString(R.string.quran_kareem) else ContentManager.getLocalizedContext(this).getString(R.string.hisn_ul_muslim))
                .setContentText(sanitizedText)
                .setStyle(NotificationCompat.BigTextStyle()
                    .bigText(sanitizedText)
                    .setSummaryText(content.reference))
                .setContentIntent(contentPending)
                .setDeleteIntent(deletePending)
                .setAutoCancel(true)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .build()
            getSystemService(NotificationManager::class.java).notify(CONTENT_NOTIFICATION_ID, notification)
            getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, true)
                .apply()
            val logDetails = if (content.contentType == "quran") {
                "surah=${content.surahId} ayah=${content.ayahNum}"
            } else {
                "category=${content.categoryName}"
            }
            Log.d(TAG, "✅ Content notification shown: ${content.contentType} ($logDetails)")
        } catch (e: Exception) {
            Log.e(TAG, "Error showing content notification", e)
        }
    }

    /** Foreground notification: minimal and low-profile. Required for background monitoring. */
    private fun createNotification(): Notification {
        // Update notification periodically to keep service alive (Android may kill stale notifications)
        // This is called every heartbeat, so the notification stays fresh
        val notificationIntent = Intent(this, MainActivity::class.java)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            notificationIntent,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        )
        val adhkar = listOf(
            "لا إله إلا الله",
            "الله أكبر",
            "سبحان الله",
            "الحمد لله",
            "لا حول ولا قوة إلا بالله",
            "أستغفر الله",
            "صلى على رسول الله"
        )
        val randomZekr = adhkar.random()
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(randomZekr)
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setVisibility(NotificationCompat.VISIBILITY_SECRET)
            .setShowWhen(false)
            .setSilent(true)
            .build()
    }
}
