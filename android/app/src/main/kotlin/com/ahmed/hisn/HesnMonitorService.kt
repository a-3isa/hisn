package com.ahmed.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.KeyguardManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

import com.ahmed.hisn.ContentManager
import com.ahmed.hisn.ContentWithMetadata

class HesnMonitorService : Service(), android.content.SharedPreferences.OnSharedPreferenceChangeListener {
    
    private val TAG = "HesnMonitorService"
    private val CHANNEL_ID = "hesn_monitor_channel"
    private val NOTIFICATION_ID = 1001
    private val FAST_POLL_INTERVAL_MS = 2500L
    private val NORMAL_POLL_INTERVAL_MS = 6000L
    private val IDLE_POLL_INTERVAL_MS = 12_000L
    private val PASSIVE_POLL_INTERVAL_MS = 60_000L
    private val INITIAL_FOREGROUND_QUERY_WINDOW_MS = 8000L
    private val MAX_USAGE_QUERY_WINDOW_MS = 20_000L
    private val USAGE_QUERY_LOOKBACK_BUFFER_MS = 750L
    private val PAUSE_SUPPRESSION_WINDOW_MS = 2000L
    private val PREFETCH_DELAY_MS = 600L
    private val BLOCKED_OPEN_WRITE_THROTTLE_MS = 15_000L
    private val CONTENT_CHECK_INTERVAL_MS = 60 * 1000L
    private val NON_BLOCKED_BACKOFF_STEP_1_MS = 8000L
    private val NON_BLOCKED_BACKOFF_STEP_2_MS = 12_000L
    private val NON_BLOCKED_BACKOFF_STEP_3_MS = 20_000L
    
    @Volatile private var isRunning = false
    private var serviceThread: android.os.HandlerThread? = null
    private var serviceHandler: Handler? = null
    @Volatile private var blockedPackages: Set<String> = emptySet()
    @Volatile private var overlayShowing = false
    private var overlayShownThisSession = false  
    private var lastBlockedPackageName: String? = null // Track specific package for session
    @Volatile private var lastDismissTime: Long = 0L  
    private var lastHealthCheckTime = 0L // Track last health check time
    private var lastContentCheckTime = 0L // Track last content notification check time
    private var lastBlockedOpenWriteAt = 0L
    private var lastBlockedOpenPackage: String? = null
    private var nonBlockedForegroundStreak = 0
    private var lastUsageQueryAnchorMs = 0L
    private var cachedForegroundPackage: String? = null
    private var cachedLastEventType = -1
    private var cachedLastEventTime = 0L
    @Volatile private var runtimeContentNotificationsEnabled = false
    @Volatile private var runtimeOverlayEnabled = true
    @Volatile private var runtimeShowOverlayDuringUsage = true
    @Volatile private var runtimeInterruptionIntervalMinutes = 10
    @Volatile private var runtimeHasMonitoringWorkload = false

    // Track previous foreground app to detect when a blocked app went to background (for "short absence" heuristic).
    private var previousForegroundPackage: String? = null
    private val lastTimeBlockedWentToBackground = mutableMapOf<String, Long>()

    
    // Prefetched content for instant overlay
    @Volatile private var nextOverlayContent: ContentWithMetadata? = null
    
    // private var overlayView: android.view.View? = null // Unused
    
    // Dismiss lockout (2s) to prevent re-triggering overlay during dismiss animation.
    // Also acts as safeguard if OverlayService is killed before ACTION_OVERLAY_DISMISSED is processed.
    private val DISMISS_LOCKOUT_MS = 2000L
    
    // If overlay was shown but dismiss broadcast never received (e.g. OverlayService killed), reset state after this delay so overlays can show again.
    private val OVERLAY_STATE_RECOVERY_MS = 25 * 1000L

    // Skip overlay when blocked app was in background for less than this (e.g. user opened from notification / quick return).
    private val SHORT_ABSENCE_THRESHOLD_MS = 15_000L

    /** Known launcher package names. If previous foreground is not in this set, treat as "normal app" (likely notification). Treat unknown as launcher = when set empty, never skip by this. */
    private val LAUNCHER_PACKAGES: Set<String> = setOf(
        "com.android.launcher",
        "com.android.launcher2",
        "com.android.launcher3",
        "com.google.android.apps.nexuslauncher",
        "com.sec.android.app.launcher",
        "com.samsung.android.launcher",
        "com.samsung.android.launcher2",
        "com.samsung.android.app.launcher",
        "com.samsung.android.launcher3",
        "com.miui.home",
        "com.mi.android.globallauncher",
        "com.huawei.android.launcher",
        "com.huawei.android.launcher3",
        "com.hihonor.android.launcher",
        "com.oppo.launcher",
        "com.coloros.launcher",
        "com.realme.launcher",
        "com.oplus.launcher",
        "com.bbk.launcher",
        "com.bbk.launcher2",
        "com.vivo.launcher",
        "com.vivo.nex",
        "com.iqoo.launcher",
        "com.oneplus.launcher",
        "com.sonyericsson.home",
        "com.sonyericsson.organizer",
        "com.sony.mobile.home",
        "com.lge.launcher",
        "com.lge.launcher2",
        "com.lge.launcher3",
        "com.motorola.launcher",
        "com.motorola.launcher3",
        "com.evenwell.launcher",
        "com.nokia.launcher",
        "com.asus.launcher",
        "com.asus.launcher3",
        "com.lenovo.launcher",
        "com.lenovo.launcher3",
        "com.teslacoilsw.launcher",
        "com.launcher.launcher",
        "com.microsoft.launcher",
        "com.microsoft.launcher.enterprise",
        "com.anddoes.launcher",
        "org.adw.launcher",
        "org.adw.launcher.icons",
        "com.sec.android.app.twlauncher",
        "com.gau.go.launcherex",
        "com.qihoo360.launcher",
        "com.tencent.qq.launcher",
        "com.yandex.launcher",
        "com.ft.launcher",
        "ch.deletescape.lawnchair",
        "ch.deletescape.lawnchair.plah",
        "com.niagara.launcher"
    )

    private val overlayRecoveryRunnable = Runnable {
        if (overlayShowing) {
            Log.w(TAG, "Overlay state recovery: resetting overlayShowing (no dismiss broadcast received in ${OVERLAY_STATE_RECOVERY_MS / 1000}s)")
            overlayShowing = false
        }
    }

    /**
     * Register [overlayEventReceiver] so its callbacks land on the service's
     * background thread instead of the main looper.
     *
     * onReceive does a blocking SharedPreferences.commit() and cancels
     * notifications; on the main thread of a low-end device that disk write is
     * exactly the "ANR triggered by slow IO operations" signature we see in
     * Crashlytics. Passing the service Handler as the scheduler moves the whole
     * callback off the main thread. Falls back to the default (main looper) only
     * if the background thread is not up yet.
     */
    private fun registerOverlayEventReceiver(filter: android.content.IntentFilter) {
        val scheduler = serviceHandler
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(
                overlayEventReceiver,
                filter,
                null,
                scheduler,
                Context.RECEIVER_NOT_EXPORTED
            )
        } else {
            registerReceiver(overlayEventReceiver, filter, null, scheduler)
        }
    }

    private val prefetchRunnable = Runnable {
        try {
            // Read-only prefetch to avoid consuming scheduled payload ahead of display.
            nextOverlayContent = ContentManager.getContentSnapshotForNotification(applicationContext)
            debugLog {
                "Prefetch complete: type=${nextOverlayContent?.contentType} " +
                    "(surah=${nextOverlayContent?.surahId} ayah=${nextOverlayContent?.ayahNum})"
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error prefetching content", e)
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
                ACTION_CONTENT_NOTIFICATION_CONSUMED -> {
                    Log.d(TAG, "Received ACTION_CONTENT_NOTIFICATION_CONSUMED - refreshing prefetched content")
                    nextOverlayContent = null
                    prefetchContent()
                }
                ACTION_QURAN_POSITION_MANUALLY_SET -> {
                    Log.d(TAG, "Received ACTION_QURAN_POSITION_MANUALLY_SET - invalidating stale prefetched content")
                    // Cross-process SharedPreferences may be stale in this service process.
                    // If sender provided indices, write them locally first so prefetch uses
                    // the latest manual position immediately.
                    val explicitLastDisplayed = intent.getIntExtra("last_displayed_index", -1)
                    val explicitPrefetch = intent.getIntExtra("prefetch_index", -1)
                    if (explicitLastDisplayed >= 0 && explicitPrefetch >= 0) {
                        getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putInt(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, explicitLastDisplayed)
                            .putInt(Constants.PrefKeys.CONTENT_INDEX_QURAN, explicitPrefetch)
                            .commit()
                        Log.d(
                            TAG,
                            "Applied explicit manual Quran indices in service process: last=$explicitLastDisplayed next=$explicitPrefetch"
                        )
                    }
                    nextOverlayContent = null
                    // If an old content notification is still visible, dismiss it so next one uses fresh Quran position.
                    try {
                        getSystemService(NotificationManager::class.java).cancel(CONTENT_NOTIFICATION_ID)
                        getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, false)
                            .apply()
                    } catch (e: Exception) {
                        Log.w(TAG, "Failed to clear stale content notification after manual Quran position update", e)
                    }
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
        const val KEY_OVERLAY_ENABLED = Constants.PrefKeys.OVERLAY_ENABLED
        const val KEY_SHOW_OVERLAY_DURING_USAGE = Constants.PrefKeys.SHOW_OVERLAY_DURING_USAGE
        const val DISMISS_COOLDOWN_MS = 20 * 1000L  // 20 second cooldown after dismiss
        
        // Use a dedicated low-importance channel so reminders are easy to clear from the shade.
        // New ID ensures existing installs don't keep old high-importance channel settings.
        /** Channel v2: DEFAULT importance so reminders play the system notification sound (LOW was silent). */
        const val CONTENT_NOTIFICATION_CHANNEL_ID = "hesn_content_reminder_channel_v2"
        const val CONTENT_NOTIFICATION_ID = 1002
        const val ACTION_STOP_SERVICE = "com.ahmed.hisn.STOP_MONITOR_SERVICE"
        const val ACTION_CONTENT_NOTIFICATION_TAPPED = "com.ahmed.hisn.CONTENT_NOTIFICATION_TAPPED"
        const val ACTION_CONTENT_NOTIFICATION_CONSUMED = "com.ahmed.hisn.CONTENT_NOTIFICATION_CONSUMED"
        const val ACTION_QURAN_POSITION_MANUALLY_SET = "com.ahmed.hisn.QURAN_POSITION_MANUALLY_SET"
        private const val EXTRA_STOP_REASON = "stop_reason"
        
        /** Refill flag: set to true when native content is used so Flutter refills on next open. */
        const val KEY_CONTENT_NEEDS_REFILL = "flutter.content_needs_refill"
        
        // Reliability heartbeat with reduced wake frequency to lower battery impact.
        const val HEARTBEAT_INTERVAL_MS = 30 * 60 * 1000L 
        private const val HEALTHY_FAST_PATH_MS = 20_000L
        private const val RUNNING_SERVICES_CACHE_MS = 5_000L
        private const val MIN_RESTART_ATTEMPT_INTERVAL_MS = 2 * 60 * 1000L
        private const val KEY_LAST_RESTART_ATTEMPT_AT = "service_health_last_restart_attempt_at"
        
        @Volatile var isCurrentlyRunning = false
        @Volatile private var manualStopRequested = false
        @Volatile private var lastHealthyConfirmationAt = 0L
        @Volatile private var lastRunningServicesCheckAt = 0L
        @Volatile private var lastRunningServicesResult = false

        fun markManualStopRequested() {
            manualStopRequested = true
        }

        fun requestStop(context: Context, reason: String = "manual_stop_request") {
            val intent = Intent(context, HesnMonitorService::class.java).apply {
                action = ACTION_STOP_SERVICE
                putExtra(EXTRA_STOP_REASON, reason)
            }
            try {
                context.startService(intent)
            } catch (e: Exception) {
                Log.e("HesnMonitorService", "Failed to request service stop via intent", e)
                context.stopService(Intent(context, HesnMonitorService::class.java))
            }
        }

        fun markHealthy(now: Long = System.currentTimeMillis()) {
            lastHealthyConfirmationAt = now
            lastRunningServicesCheckAt = now
            lastRunningServicesResult = true
        }

        fun clearHealthCache() {
            lastHealthyConfirmationAt = 0L
            lastRunningServicesCheckAt = 0L
            lastRunningServicesResult = false
        }

        fun shouldKeepRunning(context: Context): Boolean {
            val prefs = context.getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val blockedCount = try {
                val raw = prefs.getString(KEY_BLOCKED_APPS, "[]") ?: "[]"
                org.json.JSONArray(raw).length()
            } catch (_: Exception) {
                0
            }

            return blockedCount > 0
        }

        private fun canAttemptRestart(
            prefs: android.content.SharedPreferences,
            now: Long
        ): Boolean {
            val lastAttemptAt = prefs.getLong(KEY_LAST_RESTART_ATTEMPT_AT, 0L)
            return now - lastAttemptAt >= MIN_RESTART_ATTEMPT_INTERVAL_MS
        }

        private fun recordRestartAttempt(
            prefs: android.content.SharedPreferences,
            now: Long
        ) {
            prefs.edit().putLong(KEY_LAST_RESTART_ATTEMPT_AT, now).apply()
        }
        
        /**
         * Check if HesnMonitorService is running and restart it if not.
         * Can be called from other services (AdhanService, etc.) to ensure monitoring stays alive.
         */
        fun checkAndRestartIfNeeded(context: Context): Boolean {
            try {
                if (!shouldKeepRunning(context)) {
                    val prefs = context.getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putBoolean("service_needs_restart", false)
                        .putBoolean("health_notification_showing", false)
                        .remove(KEY_LAST_RESTART_ATTEMPT_AT)
                        .apply()
                    clearHealthCache()
                    return true
                }

                val now = System.currentTimeMillis()
                if (isCurrentlyRunning && now - lastHealthyConfirmationAt <= HEALTHY_FAST_PATH_MS) {
                    return true
                }

                val systemCheckRunning = if (now - lastRunningServicesCheckAt <= RUNNING_SERVICES_CACHE_MS) {
                    lastRunningServicesResult
                } else {
                    val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                    val running = manager.getRunningServices(Int.MAX_VALUE).any {
                        it.service.className == HesnMonitorService::class.java.name
                    }
                    lastRunningServicesCheckAt = now
                    lastRunningServicesResult = running
                    running
                }

                // Guard against stale in-process state when service died without onDestroy callback.
                if (isCurrentlyRunning && !systemCheckRunning) {
                    android.util.Log.w("HesnMonitorService", "Stale running flag detected; service missing from system list")
                    isCurrentlyRunning = false
                }

                if (isCurrentlyRunning && systemCheckRunning) {
                    markHealthy(now)
                    return true
                }

                if (systemCheckRunning) {
                    android.util.Log.w("HesnMonitorService", "System reports running while internal flag was false; syncing state")
                    isCurrentlyRunning = true
                    markHealthy(now)
                    return true
                }
                
                if (!systemCheckRunning) {
                    android.util.Log.w("HesnMonitorService", "Service not running - attempting restart")
                    val intent = Intent(context, HesnMonitorService::class.java)
                    val prefs = context.getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
                    if (!canAttemptRestart(prefs, now)) {
                        android.util.Log.w(
                            "HesnMonitorService",
                            "Restart attempt throttled; waiting before next background start"
                        )
                        // Do not set service_needs_restart when only throttled; notification
                        // should only show when startForegroundService actually failed.
                        return false
                    }
                    recordRestartAttempt(prefs, now)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            context.startForegroundService(intent)
                            markHealthy()
                            android.util.Log.d("HesnMonitorService", "Restarted from health check")
                            return true
                        } catch (e: Exception) {
                            android.util.Log.e("HesnMonitorService", "Failed to restart (background restriction?)", e)
                            // Set flag for MainActivity to restart when app comes to foreground
                            prefs.edit().putBoolean("service_needs_restart", true).apply()
                            return false
                        }
                    } else {
                        context.startService(intent)
                        markHealthy()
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
        Log.i(TAG, "onCreate - initializing monitor service")
        isCurrentlyRunning = true
        markHealthy()
        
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
        refreshRuntimeConfig(prefs)
        
        // Register broadcast receiver for overlay events
        val filter = android.content.IntentFilter().apply {
            addAction(OverlayService.ACTION_OVERLAY_DISMISSED)
            addAction(OverlayService.ACTION_OVERLAY_SHOWN)
            addAction(ACTION_CONTENT_NOTIFICATION_CONSUMED)
            addAction(ACTION_QURAN_POSITION_MANUALLY_SET)
        }
        registerOverlayEventReceiver(filter)
        Log.d(TAG, "Registered overlay event receiver")
        
        // Content is now loaded on-demand from SQLite, no preloading needed
        // OverlayService.preloadContent(applicationContext)

        // Prefetch content immediately on creation
        prefetchContent()
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        Log.i(TAG, "onStartCommand action=$action startId=$startId isRunning=$isRunning")

        if (action == ACTION_STOP_SERVICE) {
            val reason = intent.getStringExtra(EXTRA_STOP_REASON) ?: "manual_stop_request"
            stopMonitoringService(reason = reason, requestRestart = false)
            return START_NOT_STICKY
        }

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
                addAction(ACTION_CONTENT_NOTIFICATION_CONSUMED)
                addAction(ACTION_QURAN_POSITION_MANUALLY_SET)
            }
            registerOverlayEventReceiver(filter)
            Log.d(TAG, "Ensured overlay event receiver is registered")
        } catch (e: Exception) {
            // Already registered or other error - log but continue
            Log.d(TAG, "Receiver registration check: ${e.message}")
        }

        if (!shouldKeepRunning(applicationContext)) {
            stopMonitoringService(reason = "no_monitoring_workload", requestRestart = false)
            return START_NOT_STICKY
        }
        markHealthy()
        
        // If monitoring loop is already running, refresh notification and heartbeat
        if (isRunning && serviceHandler != null) {
            Log.d(TAG, "Service already active - refreshing notification and heartbeat")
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
            startInForeground()
        } catch (e: Exception) {
             if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                 e is android.app.ForegroundServiceStartNotAllowedException) {
                 Log.e(TAG, "Cannot start specialUse foreground service from background", e)
                 stopMonitoringService(
                     reason = "foreground_start_blocked",
                     requestRestart = true
                 )
              } else {
                  Log.e(TAG, "Error starting foreground service", e)
                  stopMonitoringService(
                      reason = "foreground_start_failed",
                      requestRestart = false
                  )
              }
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

    private fun startInForeground() {
        val notification = createNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                notification,
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
            Log.i(TAG, "Promoted to foreground with specialUse type")
        } else {
            startForeground(NOTIFICATION_ID, notification)
            Log.i(TAG, "Promoted to foreground with compatibility startForeground path")
        }
    }

    private fun stopMonitoringService(
        reason: String,
        requestRestart: Boolean
    ) {
        Log.i(TAG, "Stopping monitor service: reason=$reason requestRestart=$requestRestart")
        markManualStopRequested()
        isRunning = false
        overlayShowing = false
        serviceHandler?.removeCallbacks(overlayRecoveryRunnable)
        serviceHandler?.removeCallbacks(prefetchRunnable)
        serviceHandler?.removeCallbacksAndMessages(null)

        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        val shouldRestart = requestRestart && shouldKeepRunning(applicationContext)
        if (shouldRestart) {
            prefs.edit().putBoolean("service_needs_restart", true).apply()
            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            ServiceHealthWorker.schedulePeriodic(applicationContext)
            Log.w(TAG, "Deferred restart requested after stop: $reason")
        } else {
            prefs.edit()
                .putBoolean("service_needs_restart", false)
                .putBoolean("health_notification_showing", false)
                .apply()
            ServiceRestartReceiver.cancelScheduledAlarms(applicationContext)
            ServiceHealthWorker.cancelPeriodic(applicationContext)
            ContentReminderWorker.schedulePeriodic(applicationContext)
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (e: Exception) {
            Log.w(TAG, "stopForeground failed during $reason", e)
        }

        stopSelf()
    }
    
    override fun onTaskRemoved(rootIntent: Intent?) {
        Log.d(TAG, "Task removed (app swiped away) - scheduling service restart")
        super.onTaskRemoved(rootIntent)

        if (!shouldKeepRunning(applicationContext)) {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean("service_needs_restart", false).apply()
            ServiceRestartReceiver.cancelScheduledAlarms(applicationContext)
            ServiceHealthWorker.cancelPeriodic(applicationContext)
            return
        }
        
        // Set restart flag for when user reopens app
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean("service_needs_restart", true).apply()

        // Keep one recovery path: recurring heartbeat + periodic health worker.
        ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
        ServiceHealthWorker.schedulePeriodic(applicationContext)
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    override fun onDestroy() {
        val wasManualStop = manualStopRequested
        manualStopRequested = false

        super.onDestroy()
        Log.i(TAG, "onDestroy - wasManualStop=$wasManualStop")
        isCurrentlyRunning = false
        clearHealthCache()
        isRunning = false
        serviceHandler?.removeCallbacks(overlayRecoveryRunnable)
        serviceHandler?.removeCallbacks(prefetchRunnable)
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

        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        val needsRestart = shouldKeepRunning(applicationContext) &&
            prefs.getBoolean("service_needs_restart", false)

        if (!wasManualStop && shouldKeepRunning(applicationContext)) {
            prefs.edit().putBoolean("service_needs_restart", true).apply()
            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            ServiceHealthWorker.schedulePeriodic(applicationContext)
            Log.w(TAG, "Service destroyed unexpectedly - restart deferred to health chain")
        } else if (needsRestart) {
            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            ServiceHealthWorker.schedulePeriodic(applicationContext)
            Log.w(TAG, "Service destroyed after controlled stop; restart remains deferred")
        } else {
            prefs.edit()
                .putBoolean("service_needs_restart", false)
                .putBoolean("health_notification_showing", false)
                .apply()
            ServiceRestartReceiver.cancelScheduledAlarms(applicationContext)
            ServiceHealthWorker.cancelPeriodic(applicationContext)
            ContentReminderWorker.schedulePeriodic(applicationContext)
            Log.d(TAG, "Service destroyed without restart request")
        }
    }

    @androidx.annotation.RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
    override fun onTimeout(startId: Int, fgsType: Int) {
        Log.w(TAG, "Foreground service timeout reached (startId=$startId, type=$fgsType)")
        stopMonitoringService(
            reason = "fgs_timeout",
            requestRestart = shouldKeepRunning(applicationContext)
        )
    }

    /**
     * SharedPreferences notifies listeners on the main looper for apply() and on
     * the writing thread for commit(), so this callback can land on the main
     * thread. The work below parses the blocked-apps JSON and can start or stop
     * the service — too much for the main thread of a background process on a
     * low-end device. Hop to the service thread when one is available.
     */
    override fun onSharedPreferenceChanged(sharedPreferences: android.content.SharedPreferences?, key: String?) {
        val handler = serviceHandler
        if (handler != null && android.os.Looper.myLooper() != handler.looper) {
            handler.post { handlePreferenceChanged(sharedPreferences, key) }
            return
        }
        handlePreferenceChanged(sharedPreferences, key)
    }

    private fun handlePreferenceChanged(sharedPreferences: android.content.SharedPreferences?, key: String?) {
        val prefs = sharedPreferences ?: getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
        val isQuranPositionKey = key == Constants.PrefKeys.CONTENT_INDEX_QURAN ||
            key == "quran_content_index" ||
            key == Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX ||
            key == "quran_last_displayed_index"
        val isScheduledContentKey = key == Constants.PrefKeys.SCHEDULED_CONTENT ||
            key == "scheduled_content"
        val shouldHandle = key == KEY_OVERLAY_ENABLED ||
            key == KEY_BLOCKED_APPS ||
            key == "flutter.$KEY_BLOCKED_APPS" ||
            key == KEY_CONTENT_NOTIFICATION_INTERVAL ||
            key == "flutter.$KEY_CONTENT_NOTIFICATION_INTERVAL" ||
            key == KEY_ONBOARDING_COMPLETE ||
            key == "flutter.$KEY_ONBOARDING_COMPLETE" ||
            key == KEY_SHOW_OVERLAY_DURING_USAGE ||
            key == "flutter.$KEY_SHOW_OVERLAY_DURING_USAGE" ||
            key == KEY_INTERRUPTION_INTERVAL ||
            key == "flutter.$KEY_INTERRUPTION_INTERVAL"
        if (isScheduledContentKey) {
            val hasScheduledPayload = !prefs
                .getString(Constants.PrefKeys.SCHEDULED_CONTENT, null)
                .isNullOrEmpty()
            if (hasScheduledPayload) {
                Log.d(TAG, "Scheduled payload updated ($key) - refreshing in-memory prefetch")
                nextOverlayContent = null
                prefetchContent()
            } else {
                // Important: do not prefetch fallback content immediately when scheduled payload is
                // consumed/cleared; otherwise we can overwrite the just-refreshed Quran prefetch
                // with random native Hisn/Quran content before overlay display.
                Log.d(TAG, "Scheduled payload cleared ($key) - keeping current in-memory prefetch")
            }
        } else if (isQuranPositionKey) {
            Log.d(TAG, "Quran position changed ($key) - invalidating in-memory prefetch")
            nextOverlayContent = null
            prefetchContent()
        }
        if (shouldHandle) {
            loadBlockedApps()
            refreshRuntimeConfig(prefs)
            if (!runtimeHasMonitoringWorkload) {
                stopMonitoringService(
                    reason = "runtime_config_no_workload",
                    requestRestart = false
                )
            } else if (!isRunning) {
                startMonitoring()
                ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
                ServiceHealthWorker.schedulePeriodic(applicationContext)
            }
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
            if (blockedPackages.isEmpty()) {
                lastBlockedOpenPackage = null
                lastBlockedOpenWriteAt = 0L
            }
            val persistedPackage = prefs.getString("last_session_package", null)
            if (persistedPackage != null) {
                lastBlockedPackageName = persistedPackage
                overlayShownThisSession = true
            }
            refreshRuntimeConfig(prefs)
        } catch (e: Exception) {
            Log.e(TAG, "Error loading blocked apps", e)
        }
    }

    private fun readIntPrefCompat(
        prefs: android.content.SharedPreferences,
        key: String,
        defaultValue: Int
    ): Int {
        return try {
            prefs.getInt(key, defaultValue)
        } catch (_: ClassCastException) {
            prefs.getLong(key, defaultValue.toLong()).toInt()
        }
    }

    private fun isContentNotificationEnabled(prefs: android.content.SharedPreferences): Boolean {
        if (!prefs.getBoolean(KEY_ONBOARDING_COMPLETE, false)) {
            return false
        }
        return readIntPrefCompat(prefs, KEY_CONTENT_NOTIFICATION_INTERVAL, 0) > 0
    }

    private fun refreshRuntimeConfig(
        prefs: android.content.SharedPreferences = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
    ) {
        runtimeInterruptionIntervalMinutes = readIntPrefCompat(prefs, KEY_INTERRUPTION_INTERVAL, 10).coerceAtLeast(0)
        runtimeOverlayEnabled = prefs.getBoolean(KEY_OVERLAY_ENABLED, true)
        runtimeShowOverlayDuringUsage = prefs.getBoolean(KEY_SHOW_OVERLAY_DURING_USAGE, true)
        runtimeContentNotificationsEnabled = isContentNotificationEnabled(prefs)
        // Master switch: with the overlay disabled the only remaining reason to watch
        // foreground apps is content notifications. If those are off too, the service
        // stands down entirely.
        runtimeHasMonitoringWorkload = blockedPackages.isNotEmpty() &&
            (runtimeOverlayEnabled || runtimeContentNotificationsEnabled)
    }

    private fun persistLastSessionPackage(packageName: String?) {
        val editor = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE).edit()
        if (packageName.isNullOrEmpty()) {
            editor.remove("last_session_package")
        } else {
            editor.putString("last_session_package", packageName)
        }
        editor.apply()
    }

    private fun shouldUsePassiveForegroundPolling(): Boolean {
        return try {
            val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
            val isInteractive = powerManager?.isInteractive ?: true
            if (!isInteractive) {
                true
            } else {
                val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                keyguardManager?.isKeyguardLocked == true
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun nextNonBlockedDelay(streak: Int): Long {
        return when {
            streak < 2 -> NORMAL_POLL_INTERVAL_MS
            streak < 5 -> NON_BLOCKED_BACKOFF_STEP_1_MS
            streak < 10 -> NON_BLOCKED_BACKOFF_STEP_2_MS
            else -> NON_BLOCKED_BACKOFF_STEP_3_MS
        }
    }

    private inline fun debugLog(message: () -> String) {
        if (Log.isLoggable(TAG, Log.DEBUG)) {
            Log.d(TAG, message())
        }
    }

    /**
     * True if [packageName] is a known launcher. When [LAUNCHER_PACKAGES] is empty (unknown), returns true so we treat unknown as launcher and never skip overlay from "previous app" heuristic.
     */
    private fun isLauncherPackage(packageName: String): Boolean {
        if (LAUNCHER_PACKAGES.isEmpty()) return true
        return LAUNCHER_PACKAGES.contains(packageName)
    }

    private fun markBlockedAppOpen(now: Long, packageName: String) {
        val shouldWrite = packageName != lastBlockedOpenPackage ||
            now - lastBlockedOpenWriteAt >= BLOCKED_OPEN_WRITE_THROTTLE_MS
        if (!shouldWrite) return

        getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putLong(KEY_LAST_BLOCKED_APP_OPEN, now)
            .apply()
        lastBlockedOpenWriteAt = now
        lastBlockedOpenPackage = packageName
    }
    
    private fun startMonitoring() {
        refreshRuntimeConfig()
        if (!runtimeHasMonitoringWorkload && !shouldKeepRunning(applicationContext)) {
            stopMonitoringService(reason = "start_monitoring_without_workload", requestRestart = false)
            return
        }
        if (isRunning) {
             debugLog { "startMonitoring called but already running" }
             return
        }
        if (serviceHandler == null) {
            Log.e(TAG, "Cannot start monitoring: serviceHandler is null!")
            return
        }
        lastUsageQueryAnchorMs = 0L
        cachedForegroundPackage = null
        cachedLastEventType = -1
        cachedLastEventTime = 0L
        previousForegroundPackage = null
        debugLog { "Starting monitoring loop... (blockedPackages=${blockedPackages.size})" }
        isRunning = true
        
        serviceHandler?.post(object : Runnable {
            override fun run() {
                var nextDelayMs = NORMAL_POLL_INTERVAL_MS
                var foregroundApp: String? = null
                var skippedForegroundQuery = false
                try {
                    if (!isRunning) {
                         debugLog { "Monitoring loop stopped because isRunning is false" }
                         return
                    }
                    
                    val now = System.currentTimeMillis()
                    val hasBlockedTargets = blockedPackages.isNotEmpty()
                    val contentNotificationsEnabled = runtimeContentNotificationsEnabled && hasBlockedTargets

                    // Nothing to monitor, keep loop alive at very low frequency.
                    if (!hasBlockedTargets && !contentNotificationsEnabled) {
                        nonBlockedForegroundStreak = 0
                        nextDelayMs = PASSIVE_POLL_INTERVAL_MS
                        return
                    }

                    if (hasBlockedTargets || overlayShowing) {
                        if (!overlayShowing && shouldUsePassiveForegroundPolling()) {
                            nextDelayMs = PASSIVE_POLL_INTERVAL_MS
                            skippedForegroundQuery = true
                        } else {
                            foregroundApp = getForegroundApp()
                        }

                        // If SystemUI is active (Safety Suppression)
                        if (foregroundApp == "com.android.systemui" || isSystemUIPriority()) {
                            nonBlockedForegroundStreak = 0
                            nextDelayMs = IDLE_POLL_INTERVAL_MS
                            return
                        }
                    } else {
                        nonBlockedForegroundStreak = (nonBlockedForegroundStreak + 1).coerceAtMost(100)
                        nextDelayMs = nextNonBlockedDelay(nonBlockedForegroundStreak)
                    }

                    // Record when a blocked app went to background (for "short absence" heuristic: skip overlay when user returns quickly, e.g. from notification).
                    val prevFg = previousForegroundPackage  // capture mutable var for safe smart-cast
                    if (!skippedForegroundQuery && prevFg != null && foregroundApp != prevFg && blockedPackages.contains(prevFg)) {
                        lastTimeBlockedWentToBackground[prevFg] = now
                        debugLog { "Blocked app $prevFg went to background at $now" }
                    }

                    // Case 1: User is in a blocked app
                    if (hasBlockedTargets && foregroundApp != null && blockedPackages.contains(foregroundApp)) {
                        nonBlockedForegroundStreak = 0
                        nextDelayMs = FAST_POLL_INTERVAL_MS
                        markBlockedAppOpen(now, foregroundApp)

                        // Session Logic: Did we already show for THIS specific app session?
                        val sameSession = overlayShownThisSession && (lastBlockedPackageName == foregroundApp)

                        // Show overlay on app enter: not already showing AND not already shown for this session
                        if (!overlayShowing && !sameSession) {
                            val wentToBackgroundAt = lastTimeBlockedWentToBackground[foregroundApp]
                            val isShortAbsence = wentToBackgroundAt != null && (now - wentToBackgroundAt) < SHORT_ABSENCE_THRESHOLD_MS
                            // Skip when previous foreground was a normal (non-launcher) app → likely opened from notification. Treat unknown as launcher (isLauncherPackage returns true when list empty).
                            val previousWasNormalApp = prevFg != null &&
                                !blockedPackages.contains(prevFg) &&
                                !isLauncherPackage(prevFg)
                            val shouldSkipAsLikelyNotification = isShortAbsence || previousWasNormalApp
                            if (shouldSkipAsLikelyNotification) {
                                val reason = when {
                                    isShortAbsence && previousWasNormalApp -> "short absence and previous was normal app"
                                    isShortAbsence -> "short absence ${now - (wentToBackgroundAt ?: 0)}ms"
                                    else -> "previous app was normal (not launcher), likely notification"
                                }
                                debugLog { "Skipping overlay for $foregroundApp ($reason)" }
                                lastBlockedPackageName = foregroundApp
                                persistLastSessionPackage(foregroundApp)
                            } else {
                                debugLog { "Triggering overlay for: $foregroundApp" }
                                showOverlay(isNewAppTransition = true)
                                lastBlockedPackageName = foregroundApp
                                persistLastSessionPackage(foregroundApp)
                            }
                        } else if (!overlayShowing && sameSession) {
                            if (runtimeShowOverlayDuringUsage && shouldShowOverlay(isNewAppTransition = false)) {
                                debugLog { "Triggering overlay during usage for: $foregroundApp" }
                                // Reset session flag so dismissal can set it again, enabling next cycle
                                overlayShownThisSession = false
                                showOverlay(isNewAppTransition = false)
                            }
                        }
                    }
                    // Case 2: Overlay is showing and user switched apps - keep overlay visible
                    else if (foregroundApp != null && overlayShowing) {
                        nonBlockedForegroundStreak = 0
                        nextDelayMs = FAST_POLL_INTERVAL_MS
                        if (foregroundApp == packageName) {
                            return
                        }
                    }
                    // Case 3: User left blocked apps - reset session flag
                    else if (hasBlockedTargets && foregroundApp != null && !blockedPackages.contains(foregroundApp)) {
                        nonBlockedForegroundStreak = (nonBlockedForegroundStreak + 1).coerceAtMost(100)
                        nextDelayMs = nextNonBlockedDelay(nonBlockedForegroundStreak)
                        if (overlayShownThisSession || lastBlockedPackageName != null) {
                            overlayShownThisSession = false
                            lastBlockedPackageName = null
                            persistLastSessionPackage(null)
                        }
                    } else if (hasBlockedTargets && foregroundApp == null && !overlayShowing && !skippedForegroundQuery) {
                        nonBlockedForegroundStreak = (nonBlockedForegroundStreak + 1).coerceAtMost(100)
                        nextDelayMs = nextNonBlockedDelay(nonBlockedForegroundStreak)
                    }
                    
                    // Content notification: only when foreground is not a blocked app (Situation A).
                    // If we skipped usage query but last known foreground was blocked (e.g. keyguard), do not notify.
                    val foregroundIsBlocked =
                        foregroundApp != null && blockedPackages.contains(foregroundApp)
                    val likelyBlockedWhileSkipped =
                        skippedForegroundQuery && hasBlockedTargets &&
                            previousForegroundPackage != null &&
                            blockedPackages.contains(previousForegroundPackage)
                    val allowPassiveContentNotification =
                        !foregroundIsBlocked && !likelyBlockedWhileSkipped
                    if (contentNotificationsEnabled && now - lastContentCheckTime > CONTENT_CHECK_INTERVAL_MS) {
                        lastContentCheckTime = now
                        if (allowPassiveContentNotification && shouldShowContentNotification()) {
                            showContentNotification()
                        }
                    }
                    
                    // Periodic health self-check: Every ~5 minutes, verify we're still running properly
                    // This helps detect if the loop stopped unexpectedly
                    if (now - lastHealthCheckTime > 5 * 60 * 1000L) { // 5 minutes
                        lastHealthCheckTime = now
                        markHealthy(now) // Update global companion health timestamp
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
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error in monitoring loop", e)
                } finally {
                    // Update previous foreground for next iteration (for short-absence heuristic).
                    if (!skippedForegroundQuery) {
                        previousForegroundPackage = foregroundApp
                    }
                    // Continue monitoring even if there is an error.
                    if (isRunning) {
                        serviceHandler?.postDelayed(this, nextDelayMs)
                    }
                }
            }
        })
    }
    
    private fun getForegroundApp(): String? {
        try {
            val usageStatsManager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val endTime = System.currentTimeMillis()
            val startTime = if (lastUsageQueryAnchorMs > 0L) {
                (lastUsageQueryAnchorMs - USAGE_QUERY_LOOKBACK_BUFFER_MS)
                    .coerceAtLeast(endTime - MAX_USAGE_QUERY_WINDOW_MS)
            } else {
                endTime - INITIAL_FOREGROUND_QUERY_WINDOW_MS
            }
            
            val usageEvents = usageStatsManager.queryEvents(startTime, endTime)
            val event = android.app.usage.UsageEvents.Event()

            var sawEvent = false
            while (usageEvents.hasNextEvent()) {
                usageEvents.getNextEvent(event)
                if (event.timeStamp < cachedLastEventTime) {
                    continue
                }

                if (event.eventType == android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED ||
                    event.eventType == 1) { // 1 is MOVE_TO_FOREGROUND
                    cachedForegroundPackage = event.packageName
                }
                cachedLastEventType = event.eventType
                cachedLastEventTime = event.timeStamp
                sawEvent = true
            }
            lastUsageQueryAnchorMs = endTime

            if (!sawEvent && cachedLastEventTime == 0L) {
                return null
            }
            
            // If the very last event was a "PAUSE" or "MOVE_TO_BACKGROUND", 
            // and it happened recently, we consider ourselves NOT in the app anymore.
            // This helps distinguish between "I pulled the shade" (PAUSE) and "I am in the app".
            if (cachedLastEventType == android.app.usage.UsageEvents.Event.ACTIVITY_PAUSED || 
                cachedLastEventType == 2) { // 2 is MOVE_TO_BACKGROUND
                if (endTime - cachedLastEventTime < PAUSE_SUPPRESSION_WINDOW_MS) {
                     Log.v(TAG, "Detected recent PAUSE/BACKGROUND event for $cachedForegroundPackage - suppressing show")
                     return null 
                }
            }
            
            return cachedForegroundPackage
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
        // Block overlay while the content notification is still visible.
        // Cooldown window start time must begin on user dismiss/tap, not on notification posting.
        if (prefs.getBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, false)) {
            val isActiveNotification = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val nm = getSystemService(NotificationManager::class.java)
                    nm.activeNotifications.any { it.id == CONTENT_NOTIFICATION_ID }
                } else {
                    true // Best-effort for older OS: treat the "showing" flag as active.
                }
            } catch (_: Exception) {
                true // Best-effort: if we can't verify, be conservative and block overlay.
            }

            if (isActiveNotification) {
                debugLog { "Overlay suppressed: content notification is still visible" }
                return false
            } else {
                // Stale flag safety: if notification isn't active anymore, clear the showing flag.
                prefs.edit().putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, false).apply()
            }
        }

        val crossTypeCooldownMs = getCrossTypeCooldownMs(prefs)
        if (crossTypeCooldownMs > 0L) {
            val lastNotificationShown = prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_SHOW, 0L)
            if (lastNotificationShown > 0L) {
                // Start cooldown from dismiss/tap time.
                val lastDismiss = prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_DISMISS, 0L)
                if (lastDismiss > 0L && currentTime - lastDismiss < crossTypeCooldownMs) {
                    val now = System.currentTimeMillis()
                    if (now - lastThrottleLogTime > 30_000L) {
                        debugLog { "Overlay suppressed by notification dismiss cooldown" }
                        lastThrottleLogTime = now
                    }
                    return false
                }
            }
        }
        
        // Get dynamic interval from prefs (default 10 min)
        val intervalMinutes = runtimeInterruptionIntervalMinutes
        
        // Enforce a minimum 20-second interval - BUT bypass for new app transitions
        // When user opens a DIFFERENT blocked app, should always show overlay
        val minIntervalMs = 20 * 1000L
        if (!isNewAppTransition && timeSinceLastShown < minIntervalMs) {
            val now = System.currentTimeMillis()
            if (now - lastThrottleLogTime > 30_000L) {
                debugLog { "Overlay suppressed by minimum interval" }
                lastThrottleLogTime = now
            }
            return false
        }

        // If interval is 0, it means "Every time"
        if (intervalMinutes == 0) {
            return true
        }
        
        val throttleMs = intervalMinutes * 60 * 1000L
        
        val shouldShow = timeSinceLastShown >= throttleMs
        if (!shouldShow) {
            val now = System.currentTimeMillis()
            if (now - lastThrottleLogTime > 30_000L) {
                 debugLog { "Overlay throttled by interval" }
                 lastThrottleLogTime = now
            }
        }
        
        return shouldShow
    }

    private fun getCrossTypeCooldownMs(prefs: SharedPreferences): Long {
        val overlayMinutes = runtimeInterruptionIntervalMinutes
        val notificationMinutes = readIntPrefCompat(prefs, KEY_CONTENT_NOTIFICATION_INTERVAL, 0)
        val minMinutes = when {
            overlayMinutes <= 0 || notificationMinutes <= 0 -> 0
            else -> minOf(overlayMinutes, notificationMinutes)
        }
        return minMinutes * 60 * 1000L
    }
    
    // Log throttling helper
    private var lastThrottleLogTime = 0L

    private fun showOverlay(isNewAppTransition: Boolean = false) {
        // [GUARD] Master switch: user turned the reminder overlay off in settings.
        if (!runtimeOverlayEnabled) {
            Log.d(TAG, "Overlay disabled by user setting, ignoring request")
            return
        }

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
    
    private fun getOverlayPrayerTime(
        prefs: SharedPreferences,
        todayKey: String,
        fallbackKey: String
    ): Long {
        val todayTime = prefs.getLong(todayKey, 0L)
        return if (todayTime > 0L) todayTime else prefs.getLong(fallbackKey, 0L)
    }

    private fun checkForIncompletePrayers(): List<Pair<String, Long>> {
        val missedPrayers = mutableListOf<Pair<String, Long>>()
        try {
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val today = java.time.LocalDate.now().toString()
            
            // Read prayer times
            val prayerTimes = mapOf(
                "Fajr" to getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_FAJR,
                    Constants.PrayerKeys.FAJR
                ),
                "Dhuhr" to getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_DHUHR,
                    Constants.PrayerKeys.DHUHR
                ),
                "Asr" to getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_ASR,
                    Constants.PrayerKeys.ASR
                ),
                "Maghrib" to getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_MAGHRIB,
                    Constants.PrayerKeys.MAGHRIB
                ),
                "Isha" to getOverlayPrayerTime(
                    prefs,
                    Constants.PrayerKeys.TODAY_ISHA,
                    Constants.PrayerKeys.ISHA
                )
            )
            
            val now = System.currentTimeMillis()
            
            // Iterate through prayers to find ALL prayers where adhan time has been reached (not completed)
            // Show checkbox as soon as adhan time arrives (now >= prayerTime), not after prayer time passes
            
            // Filter prayers where adhan time has been reached (now >= prayerTime)
            val prayersWithAdhanReached = prayerTimes.filter { it.value > 0 && now >= it.value }
            
            // Sort by time ascending (earliest first)
            val sortedPrayers = prayersWithAdhanReached.entries.sortedBy { it.value }
            
        debugLog { "Checking prayers with adhan reached: ${sortedPrayers.size} prayers, now=$now" }
            
            for ((name, time) in sortedPrayers) {
                // Check if time matches today
                val timeDate = java.time.Instant.ofEpochMilli(time)
                    .atZone(java.time.ZoneId.systemDefault())
                    .toLocalDate()
                    .toString()
                
                if (timeDate != today) {
                    debugLog { "Skipping $name because date $timeDate != $today" }
                    continue
                }

                // Check if completed
                val completionKey = Constants.PrayerKeys.getCompletedKey(today, name)
                val isCompleted = prefs.getBoolean(completionKey, false)
                
                debugLog { "Prayer $name: adhanTime=$time, now=$now, completed=$isCompleted" }
                
                if (!isCompleted) {
                    missedPrayers.add(Pair(name, time))
                    debugLog { "Added missed prayer: $name (adhan time reached but not completed)" }
                }
            }
            
            debugLog { "Total missed prayers: ${missedPrayers.size}" }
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
     * Load next content asynchronously so overlay display stays instant.
     * Small delay gives Flutter time to persist freshly scheduled content.
     */
    private fun prefetchContent() {
        val handler = serviceHandler
        if (handler == null) {
            // Fallback if handler thread is temporarily unavailable.
            Thread(prefetchRunnable, "hesn-prefetch-fallback").start()
            return
        }
        handler.removeCallbacks(prefetchRunnable)
        handler.postDelayed(prefetchRunnable, PREFETCH_DELAY_MS)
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
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description =
                    "Verse or dhikr reminders; plays your default notification sound (adjust in system settings)"
                enableLights(false)
                enableVibration(false)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
    
    private fun shouldShowContentNotification(): Boolean {
        val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)

        if (overlayShowing) {
            debugLog { "Content notification suppressed: overlay active" }
            return false
        }
        
        // 0. Check Onboarding
        if (!prefs.getBoolean(KEY_ONBOARDING_COMPLETE, false)) {
            // Log.d(TAG, "Content notification suppressed: Onboarding in progress")
            return false
        }
        
        // 1. Check Interval
        val intervalMinutes = readIntPrefCompat(prefs, KEY_CONTENT_NOTIFICATION_INTERVAL, 0)
        
        if (intervalMinutes <= 0) {
            return false
        }

        val now = System.currentTimeMillis()
        val intervalMs = intervalMinutes * 60 * 1000L
        val crossTypeCooldownMs = getCrossTypeCooldownMs(prefs)
        if (crossTypeCooldownMs > 0L) {
            val lastOverlayShown = prefs.getLong(KEY_LAST_OVERLAY_SHOWN, 0L)
            if (lastOverlayShown > 0L && now - lastOverlayShown < crossTypeCooldownMs) {
                debugLog { "Content notification suppressed: cross-type cooldown active" }
                return false
            }
        }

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
                debugLog { "Content notification suppressed: Already showing" }
                return false
            }
        }
        
        // 3.5 Check time since last show (Shown-time cooldown)
        val lastShown = prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_SHOW, 0L)
        if (now - lastShown < intervalMs) {
             val remaining = (intervalMs - (now - lastShown)) / 1000 / 60
             debugLog { "Content notification suppressed: Cooldown active (Last shown: ${remaining}m ago)" }
             return false
        }

        // 3. Check time since last dismiss
        val lastDismiss = prefs.getLong(KEY_LAST_CONTENT_NOTIFICATION_DISMISS, 0L)
        
        if (now - lastDismiss < intervalMs) {
            val remaining = (intervalMs - (now - lastDismiss)) / 1000 / 60
            debugLog { "Content notification suppressed: Cooldown active (Remaining: ${remaining}m)" }
            return false
        }
        
        // 4. Check blocked app usage (Don't annoy if user is already being interrupted by overlay)
        if (blockedPackages.isNotEmpty()) {
            val lastBlockedOpen = prefs.getLong(KEY_LAST_BLOCKED_APP_OPEN, 0L)
            if (lastBlockedOpen > 0 && now - lastBlockedOpen < intervalMs) {
                // If user opened a blocked app recently, we count that as an "interaction" 
                // and delay the passive notification to avoid double-interrupting.
                 val remaining = (intervalMs - (now - lastBlockedOpen)) / 1000 / 60
                 debugLog { "Content notification suppressed: Recent blocked app usage (Remaining: ${remaining}m)" }
                return false
            }
        }
        
        debugLog { "Content notification allowed! (Interval: ${intervalMinutes}m)" }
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
            
            val eventId = ContentProgressCoordinator.newEventId(
                ContentProgressCoordinator.CHANNEL_NOTIFICATION_POSTED
            )
            val content = ContentManager.getContentWithMetadata(applicationContext)
            val sessionId = StatsRecorder.newNotificationSessionId()
            
            val now = System.currentTimeMillis()
            val deleteIntent = Intent(this, ContentNotificationDismissReceiver::class.java).apply {
                putExtra("sessionId", sessionId)
                putExtra("contentType", content.contentType)
                if (content.contentType == "quran") {
                    putExtra("surahId", content.surahId)
                    putExtra("ayahNum", content.lastAyahNum.takeIf { it > 0 } ?: content.ayahNum)
                } else {
                    putExtra("adhkarId", content.adhkarId)
                    putExtra("categoryName", content.categoryName)
                }
            }
            val deletePending = PendingIntent.getBroadcast(
                this,
                CONTENT_NOTIFICATION_ID,
                deleteIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val openIntent = Intent(this, MainActivity::class.java).apply {
                action = ACTION_CONTENT_NOTIFICATION_TAPPED
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("sessionId", sessionId)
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
                .setDefaults(NotificationCompat.DEFAULT_SOUND)
                .build()
            val prefs = getSharedPreferences(SHARED_PREFS_NAME, Context.MODE_PRIVATE)
            val persisted = prefs.edit()
                .putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, true)
                .putLong(KEY_CONTENT_NOTIFICATION_SHOWN_AT, now)
                .putLong(KEY_LAST_CONTENT_NOTIFICATION_SHOW, now)
                .putString(Constants.PrefKeys.CONTENT_NOTIFICATION_SESSION_ID, sessionId)
                .commit()
            if (!persisted) {
                Log.e(TAG, "Failed to persist content-notification state before notify()")
                return
            }

            try {
                getSystemService(NotificationManager::class.java)
                    .notify(CONTENT_NOTIFICATION_ID, notification)
            } catch (notifyError: Exception) {
                prefs.edit().putBoolean(KEY_CONTENT_NOTIFICATION_SHOWING, false).apply()
                throw notifyError
            }

            ContentProgressCoordinator.consumeProvidedContent(
                context = applicationContext,
                channel = ContentProgressCoordinator.CHANNEL_NOTIFICATION_POSTED,
                eventId = eventId,
                content = content
            )

            StatsRecorder.recordNotificationShown(
                context = applicationContext,
                sessionId = sessionId,
                contentType = content.contentType,
                surahId = content.surahId.takeIf { it > 0 },
                ayahNum = content.ayahNum.takeIf { it > 0 },
                endSurahId = content.lastSurahId.takeIf { it > 0 } ?: content.surahId.takeIf { it > 0 },
                endAyahNum = (content.lastAyahNum.takeIf { it > 0 } ?: content.ayahNum).takeIf { it > 0 },
                categoryName = content.categoryName,
                adhkarId = content.adhkarId.takeIf { it > 0 }
            )
            val logDetails = if (content.contentType == "quran") {
                "surah=${content.surahId} ayah=${content.ayahNum}"
            } else {
                "category=${content.categoryName}"
            }
            Log.d(TAG, "✅ Content notification shown: ${content.contentType} ($logDetails)")
            
            // Refill Check: If scheduled content is now empty, set flag for Flutter
            try {
                val scheduled = prefs.getString(Constants.PrefKeys.SCHEDULED_CONTENT, null)
                if (scheduled.isNullOrEmpty()) {
                    prefs.edit().putBoolean(KEY_CONTENT_NEEDS_REFILL, true).apply()
                    Log.d(TAG, "Scheduled content empty - set KEY_CONTENT_NEEDS_REFILL=true")
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error checking refill status", e)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error showing content notification", e)
        }
    }

    /** Foreground notification: minimal and low-profile. Required for background monitoring. */
    private fun createNotification(): Notification {
        // Update notification periodically to keep service alive (Android may kill stale notifications)
        // This is called every heartbeat, so the notification stays fresh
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
