package com.ahmed.hisn

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity: AudioServiceActivity() {
    companion object {
        // True once configureFlutterEngine has completed in this process.
        // Survives activity recreation when the process is kept alive by
        // HesnMonitorService. Used to distinguish true cold starts (new Dart
        // isolate) from engine-reuse starts (Dart already running).
        private var enginePreviouslyConfigured = false
        const val ENGINE_ID = "hisn_main_engine"
        private const val LOCATION_PERMISSION_REQUEST_CODE = 9001
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Use recommended edge-to-edge API (replaces deprecated setDecorFitsSystemWindows)
        WindowCompat.enableEdgeToEdge(window)
        super.onCreate(savedInstanceState)
        // Register last read update receiver so home screen can refresh when overlay updates last displayed index
        val lastReadFilter = IntentFilter("com.ahmed.app.LAST_READ_UPDATED")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(lastReadUpdateReceiver, lastReadFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(lastReadUpdateReceiver, lastReadFilter)
        }
        // Native progression coordinator requests Flutter to refill scheduled payload.
        val refillFilter = IntentFilter(ContentProgressCoordinator.ACTION_REQUEST_FLUTTER_REFILL)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(refillRequestReceiver, refillFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(refillRequestReceiver, refillFilter)
        }
    }

    private val CHANNEL = "com.ahmed.app/monitor"
    private val PRAYER_CHANNEL = "com.ahmed.app/prayer"
    private val STATS_CHANNEL = "com.ahmed.app/stats"
    private val CONTENT_NOTIFICATION_CHANNEL = "com.ahmed.app/content_notification"

    private var methodChannel: MethodChannel? = null
    private var prayerMethodChannel: MethodChannel? = null
    private var statsMethodChannel: MethodChannel? = null
    private var contentNotificationMethodChannel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingContentNotificationRunnable: Runnable? = null
    private var lastHealthChainScheduleAt = 0L
    private val HEALTH_CHAIN_SCHEDULE_DEBOUNCE_MS = 45_000L

    private var pendingInterruptAction = false
    private var pendingNavigationArgs: Map<String, Any?>? = null
    private var startupTraceToken: String = "unset"
    
    private var fusedLocationClient: com.google.android.gms.location.FusedLocationProviderClient? = null
    // Holds the Flutter result callback while awaiting the OS permission dialog.
    private var pendingLocationPermissionResult: MethodChannel.Result? = null

    // BroadcastReceiver for statistics updates from OverlayService
    private val statsUpdateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.ahmed.app.STATS_UPDATED") {
                android.util.Log.d("MainActivity", "Stats update broadcast received")
                // Notify Flutter to refresh stats UI
                statsMethodChannel?.invokeMethod("onStatsUpdated", null)
            }
        }
    }
    
    // BroadcastReceiver for last read position updates from ContentManager
    private val lastReadUpdateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.ahmed.app.LAST_READ_UPDATED") {
                android.util.Log.d("MainActivity", "Last read position updated broadcast received")
                // Notify Flutter to refresh last read verse in home screen
                mainHandler.post {
                    statsMethodChannel?.invokeMethod("onLastReadUpdated", null)
                }
            }
        }
    }

    private val refillRequestReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != ContentProgressCoordinator.ACTION_REQUEST_FLUTTER_REFILL) return
            val reason = intent.getStringExtra("channel") ?: "unknown"
            android.util.Log.d("MainActivity", "Refill requested by native coordinator ($reason)")
            invokeFlutterScheduleNext("native_refill_$reason")
        }
    }

    private fun invokeFlutterScheduleNext(reason: String) {
        mainHandler.post {
            methodChannel?.invokeMethod("scheduleNextOverlayContent", null, object : MethodChannel.Result {
                override fun success(result: Any?) {
                    android.util.Log.d("MainActivity", "scheduleNextOverlayContent completed ($reason)")
                }
                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    android.util.Log.w("MainActivity", "scheduleNextOverlayContent failed ($reason): $errorMessage")
                }
                override fun notImplemented() {
                    android.util.Log.w("MainActivity", "scheduleNextOverlayContent not implemented ($reason)")
                }
            })
        }
    }

    private fun launcherIntent(): Intent =
        Intent(Intent.ACTION_MAIN).apply { addCategory(Intent.CATEGORY_LAUNCHER) }

    private fun startIntentTrace(action: String?, isNewIntent: Boolean): String {
        val token = "${if (isNewIntent) "warm" else "cold"}_${UUID.randomUUID().toString().take(8)}"
        startupTraceToken = token
        android.util.Log.d(
            "MainActivity",
            "[StartupTrace:$token] handleIntent action=$action isNewIntent=$isNewIntent engineConfigured=$enginePreviouslyConfigured"
        )
        return token
    }

    private fun queuePendingNavigation(
        args: Map<String, Any?>,
        reason: String,
        traceToken: String
    ) {
        val payload = args.toMutableMap()
        if (!payload.containsKey("startupTraceToken")) {
            payload["startupTraceToken"] = traceToken
        }
        pendingNavigationArgs = payload
        android.util.Log.d(
            "MainActivity",
            "[StartupTrace:$traceToken] queued pending navigation ($reason): $pendingNavigationArgs"
        )
    }

    private fun consumePendingNavigationForTrace(
        traceToken: String,
        reason: String
    ) {
        val currentToken = pendingNavigationArgs?.get("startupTraceToken")?.toString()
        if (currentToken == traceToken) {
            pendingNavigationArgs = null
            android.util.Log.d(
                "MainActivity",
                "[StartupTrace:$traceToken] consumed pending navigation ($reason)"
            )
            return
        }
        android.util.Log.d(
            "MainActivity",
            "[StartupTrace:$traceToken] pending navigation not consumed ($reason): currentToken=$currentToken"
        )
    }

    /**
     * Tell Flutter to pop back to home. Safe for both cold and warm starts:
     * - Cold start: Flutter handler may not be ready yet → silently fails;
     *   MaterialApp.home already shows HomeScreen.
     * - Engine reuse (process survived swipe-away): Flutter is running with
     *   stale nav stack → pops to root.
     * - Onboarding: Flutter-side guard skips the pop.
     */
    private fun openHomeFromLauncher(traceToken: String = startupTraceToken) {
        val payload = mapOf<String, Any?>(
            "contentType" to "home",
            "startupTraceToken" to traceToken
        )
        android.util.Log.d(
            "MainActivity",
            "[StartupTrace:$traceToken] openHomeFromLauncher: dispatching compatibility callback"
        )
        mainHandler.postDelayed({
            methodChannel?.invokeMethod("openHomeFromLauncher", payload, object : MethodChannel.Result {
                override fun success(result: Any?) {
                    consumePendingNavigationForTrace(
                        traceToken = traceToken,
                        reason = "open_home_callback_success"
                    )
                    android.util.Log.d("MainActivity", "[StartupTrace:$traceToken] openHomeFromLauncher completed")
                }
                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    android.util.Log.w(
                        "MainActivity",
                        "[StartupTrace:$traceToken] openHomeFromLauncher error (pending kept): $errorMessage"
                    )
                }
                override fun notImplemented() {
                    android.util.Log.w(
                        "MainActivity",
                        "[StartupTrace:$traceToken] openHomeFromLauncher not implemented (pending kept)"
                    )
                }
            })
        }, 200)
    }

    private fun clearPotentialStaleOverlay(reason: String) {
        try {
            if (!isServiceRunning(OverlayService::class.java)) return
            android.util.Log.w("MainActivity", "OverlayService is active during $reason - requesting dismissal")
            OverlayService.dismiss(this)
            sendBroadcast(Intent(OverlayService.ACTION_OVERLAY_DISMISSED).setPackage(packageName))
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "Failed to clear potential stale overlay ($reason)", e)
        }
    }

    private fun extractNavigationArgs(i: Intent): Map<String, Any?> {
        val args = mutableMapOf<String, Any?>()
        val explicitType = i.getStringExtra("contentType")
        val inferredType = when {
            !explicitType.isNullOrBlank() -> explicitType
            i.hasExtra("surahId") || i.hasExtra("ayahNum") -> "quran"
            i.hasExtra("adhkarId") || i.hasExtra("categoryName") -> "hisn"
            else -> null
        }
        inferredType?.let { args["contentType"] = it }
        if (i.hasExtra("surahId")) args["surahId"] = i.getIntExtra("surahId", 0)
        if (i.hasExtra("ayahNum")) args["ayahNum"] = i.getIntExtra("ayahNum", 0)
        if (i.hasExtra("endSurahNum")) args["endSurahNum"] = i.getIntExtra("endSurahNum", 0)
        if (i.hasExtra("endAyahNum")) args["endAyahNum"] = i.getIntExtra("endAyahNum", 0)
        if (i.getBooleanExtra("markAsRead", false)) args["markAsRead"] = true
        if (i.hasExtra("adhkarId")) args["adhkarId"] = i.getIntExtra("adhkarId", 0)
        i.getStringExtra("categoryName")?.let { args["categoryName"] = it }
        return args
    }

    /**
     * @param delayMs Use longer delay (e.g. 400) when called from new Activity (isNewIntent=false)
     *               so a new Dart isolate has time to register the method channel handler.
     */
    private fun dispatchNavigateToContentForWarmStart(
        args: Map<String, Any?>,
        traceToken: String,
        delayMs: Long = 0L
    ) {
        if (methodChannel == null) return
        mainHandler.postDelayed({
            methodChannel?.invokeMethod("navigateToContent", args, object : MethodChannel.Result {
                override fun success(result: Any?) {
                    consumePendingNavigationForTrace(
                        traceToken = traceToken,
                        reason = "warm_navigate_callback_success"
                    )
                    android.util.Log.d(
                        "MainActivity",
                        "[StartupTrace:$traceToken] navigateToContent dispatched successfully"
                    )
                }

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    android.util.Log.w(
                        "MainActivity",
                        "[StartupTrace:$traceToken] navigateToContent callback error (pending kept): $errorMessage"
                    )
                }

                override fun notImplemented() {
                    android.util.Log.w(
                        "MainActivity",
                        "[StartupTrace:$traceToken] navigateToContent callback not implemented (pending kept)"
                    )
                }
            })
        }, delayMs)
    }

    private fun handleIntent(intent: Intent?, isNewIntent: Boolean) {
        val i = intent
        val action = i?.action
        val traceToken = startIntentTrace(action, isNewIntent)
        // Reliable Dart-running detection:
        //   onNewIntent → activity (and engine) was already alive → true
        //   configureFlutterEngine → check companion flag set on previous config
        val dartRunning = isNewIntent || enginePreviouslyConfigured

        android.util.Log.d("MainActivity",
            "[StartupTrace:$traceToken] handleIntent computed dartRunning=$dartRunning")

        // ── LAUNCHER / NULL / EMPTY ─────────────────────────────────
        if (i == null || action == Intent.ACTION_MAIN || action.isNullOrEmpty()) {

            // ── Announcement deepLink fast-path ──────────────────────
            // FCM sends announcement data fields as Intent extras when the user
            // taps the notification. Intercept here — before Flutter draws a
            // single frame — so the external URL opens directly without the
            // user ever seeing the app UI.
            val announcementType = i?.getStringExtra("type")
            val announcementDeepLink = i?.getStringExtra("deepLink")
            val announcementTypes = setOf("review_request", "event", "general")
            if (announcementType != null
                && announcementTypes.contains(announcementType)
                && !announcementDeepLink.isNullOrEmpty()) {
                android.util.Log.d(
                    "MainActivity",
                    "[Announcements] deepLink tap: type=$announcementType url=$announcementDeepLink"
                )
                try {
                    val uri = android.net.Uri.parse(announcementDeepLink)
                    startActivity(Intent(Intent.ACTION_VIEW, uri).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    })
                    // Write a flag into Flutter's SharedPreferences file so the
                    // Dart-side getInitialMessage() handler skips the duplicate launch.
                    try {
                        getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                            .edit()
                            .putBoolean("flutter.announcement_deeplink_handled", true)
                            .apply()
                    } catch (prefEx: Exception) {
                        android.util.Log.w("MainActivity", "[Announcements] Could not write deeplink_handled flag", prefEx)
                    }
                    moveTaskToBack(true) // Send Hisn to background; browser comes to front
                    setIntent(launcherIntent()) // Clear FCM extras to prevent re-handling on resume
                    android.util.Log.d("MainActivity", "[Announcements] deepLink launched, app backgrounded")
                    return
                } catch (e: Exception) {
                    android.util.Log.e("MainActivity", "[Announcements] Failed to launch deepLink: $announcementDeepLink", e)
                    // Fall through to normal launcher handling
                    setIntent(launcherIntent())
                }
            }
            // ─────────────────────────────────────────────────────────

            clearPotentialStaleOverlay("launcher_open")
            queuePendingNavigation(
                args = mapOf("contentType" to "home"),
                reason = "launcher_open",
                traceToken = traceToken
            )
            if (dartRunning && methodChannel != null) {
                openHomeFromLauncher(traceToken)
            }
            setIntent(launcherIntent())
            android.util.Log.d("MainActivity", "[StartupTrace:$traceToken] launcher intent normalized to ACTION_MAIN")
            return
        }

        // ── INTERRUPT ───────────────────────────────────────────────
        if (action == "INTERRUPT") {
            android.util.Log.d("MainActivity", "INTERRUPT action received (dartRunning=$dartRunning)")
            if (dartRunning && methodChannel != null) {
                methodChannel?.invokeMethod("showInterruptionOverlay", null)
            } else {
                pendingInterruptAction = true
            }
            return
        }

        // ── OVERLAY "KEEP READING" / CONTENT TAP ────────────────────
        if (action == "navigateToContent") {
            clearPotentialStaleOverlay("navigate_to_content")
            val args = extractNavigationArgs(i).toMutableMap()
            args["startupTraceToken"] = traceToken
            android.util.Log.d("MainActivity", "[StartupTrace:$traceToken] navigateToContent: $args dartRunning=$dartRunning isNewIntent=$isNewIntent")
            if (dartRunning && methodChannel != null) {
                queuePendingNavigation(
                    args = args,
                    reason = "navigate_to_content_warm_fallback",
                    traceToken = traceToken
                )
                // New activity (isNewIntent=false) may have new engine: give isolate time to register handler
                val delayMs = if (isNewIntent) 0L else 120L
                dispatchNavigateToContentForWarmStart(args, traceToken, delayMs)
                setIntent(launcherIntent())
            } else {
                queuePendingNavigation(
                    args = args,
                    reason = "navigate_to_content_cold",
                    traceToken = traceToken
                )
            }
            return
        }

        // ── CLEAR HEALTH NOTIFICATION ───────────────────────────────
        if (action == "CLEAR_HEALTH_NOTIFICATION") {
            android.util.Log.d("MainActivity", "Clearing health notification flag")
            val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean("health_notification_showing", false).apply()
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            notificationManager.cancel(9999)
            queuePendingNavigation(
                args = mapOf("contentType" to "home"),
                reason = "clear_health_notification",
                traceToken = traceToken
            )
            if (dartRunning && methodChannel != null) {
                openHomeFromLauncher(traceToken)
            }
            setIntent(launcherIntent())
            return
        }

        // ── CONTENT NOTIFICATION TAPPED ─────────────────────────────
        if (action == HesnMonitorService.ACTION_CONTENT_NOTIFICATION_TAPPED) {
            clearPotentialStaleOverlay("content_notification_tap")
            android.util.Log.d("MainActivity", "Content notification tapped (dartRunning=$dartRunning)")
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            notificationManager.cancel(HesnMonitorService.CONTENT_NOTIFICATION_ID)
            val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME, System.currentTimeMillis())
                .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
                .apply()

            val navArgs = extractNavigationArgs(i).toMutableMap()

            val contentType = i.getStringExtra("contentType")
            val surahId = if (i.hasExtra("surahId")) i.getIntExtra("surahId", 0) else null
            val ayahNum = if (i.hasExtra("ayahNum")) i.getIntExtra("ayahNum", 0) else null
            val adhkarId = if (i.hasExtra("adhkarId")) i.getIntExtra("adhkarId", 0) else null
            val categoryName = i.getStringExtra("categoryName")
            val sessionId = i.getStringExtra("sessionId")
            StatsRecorder.recordNotificationDecision(
                context = this,
                closedApp = true,
                sessionId = sessionId,
                contentType = contentType,
                surahId = surahId,
                ayahNum = ayahNum,
                categoryName = categoryName,
                adhkarId = adhkarId
            )

            if (dartRunning) {
                val payload = if (navArgs.isNotEmpty()) navArgs else null
                val delayMs = if (isNewIntent) 0L else 120L
                if (delayMs == 0L) {
                    contentNotificationMethodChannel?.invokeMethod("contentNotificationTapped", payload)
                    setIntent(launcherIntent())
                } else {
                    mainHandler.postDelayed({
                        contentNotificationMethodChannel?.invokeMethod("contentNotificationTapped", payload)
                        setIntent(launcherIntent())
                    }, delayMs)
                }
            } else if (navArgs.isNotEmpty()) {
                queuePendingNavigation(
                    args = navArgs,
                    reason = "content_notification_tap",
                    traceToken = traceToken
                )
            }
            android.util.Log.d("MainActivity", "Content notification handled")
            return
        }

        // ── UNKNOWN ACTION ──────────────────────────────────────────
        android.util.Log.d("MainActivity", "[StartupTrace:$traceToken] Unknown action=$action, defaulting to home")
        queuePendingNavigation(
            args = mapOf("contentType" to "home"),
            reason = "unknown_action",
            traceToken = traceToken
        )
        if (dartRunning && methodChannel != null) {
            openHomeFromLauncher(traceToken)
        }
        setIntent(launcherIntent())
    }

    // Reuse a known cached engine when one exists. Otherwise defer to
    // AudioServiceActivity so Flutter can create and attach a normal engine.
    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        return FlutterEngineCache.getInstance().get(ENGINE_ID) ?: super.provideFlutterEngine(context)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FlutterEngineCache.getInstance().put(ENGINE_ID, flutterEngine)
        // Start with no pending nav so launcher open never uses stale state
        pendingNavigationArgs = null
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPendingNavigation" -> {
                    val currentAction = intent?.action
                    var args = pendingNavigationArgs?.toMutableMap()
                    if (args != null && !args.containsKey("startupTraceToken")) {
                        args["startupTraceToken"] = startupTraceToken
                    }
                    pendingNavigationArgs = null
                    android.util.Log.d(
                        "MainActivity",
                        "[StartupTrace:$startupTraceToken] checkPendingNavigation action=$currentAction returning=$args"
                    )
                    if (args != null) {
                        mainHandler.post { setIntent(launcherIntent()) }
                    }
                    result.success(args)
                }
                "checkPendingInterrupt" -> {
                    val hasPending = pendingInterruptAction
                    pendingInterruptAction = false
                    result.success(hasPending)
                }
                "isAccessibilityServiceEnabled" -> {
                    result.success(isAccessibilityServiceEnabled())
                }
                "openAccessibilitySettings" -> {
                    openAccessibilitySettings()
                    result.success(true)
                }
                "canDrawOverlays" -> {
                    result.success(android.provider.Settings.canDrawOverlays(this))
                }
                "requestOverlayPermission" -> {
                    requestOverlayPermission()
                    result.success(true)
                }
                "hasUsageStatsPermission" -> {
                    result.success(hasUsageStatsPermission())
                }
                "requestUsageStatsPermission" -> {
                    requestUsageStatsPermission()
                    result.success(true)
                }
                "startMonitorService" -> {
                    startMonitorService()
                    result.success(true)
                }
                "stopMonitorService" -> {
                    stopMonitorService()
                    result.success(true)
                }
                "startMonitoring" -> {
                    // Flutter's AppMonitorService calls this - map to startMonitorService
                    startMonitorService()
                    result.success(true)
                }
                "stopMonitoring" -> {
                    // Flutter's AppMonitorService calls this - map to stopMonitorService
                    stopMonitorService()
                    result.success(true)
                }
                "isMonitorServiceRunning" -> {
                    result.success(isServiceRunning(HesnMonitorService::class.java))
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
                }
                "getServiceHealthMetrics" -> {
                    val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                    result.success(
                        mapOf(
                            "lastHeartbeatMs" to prefs.getLong("service_health_last_heartbeat_ms", 0L),
                            "lastWorkerMs" to prefs.getLong("service_health_last_worker_ms", 0L),
                            "lastFcmMs" to prefs.getLong("service_health_last_fcm_ms", 0L),
                            "lastSuccessMs" to prefs.getLong("service_health_last_success_ms", 0L),
                            "lastFailureMs" to prefs.getLong("service_health_last_failure_ms", 0L),
                            "lastSource" to prefs.getString("service_health_last_source", ""),
                            "heartbeatSuccessCount" to prefs.getInt("service_health_heartbeat_success_count", 0),
                            "heartbeatFailureCount" to prefs.getInt("service_health_heartbeat_failure_count", 0),
                            "workerSuccessCount" to prefs.getInt("service_health_worker_success_count", 0),
                            "workerFailureCount" to prefs.getInt("service_health_worker_failure_count", 0),
                            "fcmSuccessCount" to prefs.getInt("service_health_fcm_success_count", 0),
                            "fcmFailureCount" to prefs.getInt("service_health_fcm_failure_count", 0),
                        )
                    )
                }
                "triggerInterruptionOverlay" -> {
                    // Cold start: Flutter detected pending INTERRUPT; show overlay now
                    if (android.provider.Settings.canDrawOverlays(this)) {
                        com.ahmed.hisn.OverlayService.show(this, packageName)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                "setQuranContentIndex" -> {
                    val index = (call.arguments as? Number)?.toInt() ?: 0
                    val nextPrefetch = (index + 1) % 6236
                    val syncOk = ContentProgressCoordinator.resetManualLastRead(
                        context = this,
                        lastDisplayedIndex = index,
                        nextPrefetchIndex = nextPrefetch
                    )
                    clearStaleContentNotificationState("manual_quran_position_update")
                    result.success(syncOk)
                }
                "set_manual_last_read" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                    val explicitLastDisplayed = (args["lastDisplayedIndex"] as? Number)?.toInt()
                    val explicitPrefetch = (args["nextPrefetchIndex"] as? Number)?.toInt()
                    val surah = (args["surah"] as? Number)?.toInt() ?: 0
                    val ayah = (args["ayah"] as? Number)?.toInt() ?: 0

                    val resolvedFromVerse = if (explicitLastDisplayed == null) {
                        ContentManager.resolveQuranLinearIndex(this, surah, ayah)
                    } else {
                        null
                    }
                    val lastDisplayed = explicitLastDisplayed ?: resolvedFromVerse
                    if (lastDisplayed == null) {
                        result.error(
                            "INVALID_ARGS",
                            "set_manual_last_read requires valid index or surah/ayah",
                            null
                        )
                        return@setMethodCallHandler
                    }
                    val nextPrefetch = explicitPrefetch ?: ((lastDisplayed + 1) % 6236)

                    val syncOk = ContentProgressCoordinator.resetManualLastRead(
                        context = this,
                        lastDisplayedIndex = lastDisplayed,
                        nextPrefetchIndex = nextPrefetch
                    )
                    clearStaleContentNotificationState("manual_quran_position_update")
                    result.success(syncOk)
                }
                "notifyQuranPositionUpdated" -> {
                    // Ask monitor service to invalidate/prefetch again after Flutter
                    // schedules fresh content (post-manual-set sync point).
                    sendBroadcast(Intent(HesnMonitorService.ACTION_QURAN_POSITION_MANUALLY_SET))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        
        prayerMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRAYER_CHANNEL)
        prayerMethodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "startPrayerScheduler" -> {
                    PrayerSchedulerService.start(this)
                    result.success(true)
                }
                "stopPrayerScheduler" -> {
                    PrayerSchedulerService.stop(this)
                    result.success(true)
                }
                "requestLocationPermission" -> {
                    if (checkLocationPermission()) {
                        result.success(true)
                    } else {
                        // Store result — resolved in onRequestPermissionsResult.
                        pendingLocationPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(
                                android.Manifest.permission.ACCESS_FINE_LOCATION,
                                android.Manifest.permission.ACCESS_COARSE_LOCATION,
                            ),
                            LOCATION_PERMISSION_REQUEST_CODE,
                        )
                    }
                }
                "getCurrentLocation" -> {
                    getCurrentLocation { latitude, longitude ->
                        if (latitude != null && longitude != null) {
                            result.success(mapOf(
                                "latitude" to latitude,
                                "longitude" to longitude
                            ))
                        } else {
                            result.error("LOCATION_ERROR", "Failed to get location", null)
                        }
                    }
                }
                "isPrayerServiceRunning" -> {
                    val intent = Intent(this, PrayerAlarmReceiver::class.java).apply {
                        action = "com.ahmed.hisn.ACTION_PRAYER_TIME"
                    }
                    // Check if FAJR alarm exists (Request code 1001)
                    val pendingIntent = PendingIntent.getBroadcast(
                        this,
                        1001,
                        intent,
                        PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                    )
                    result.success(pendingIntent != null)
                }
                "testAdhan" -> {
                    com.ahmed.hisn.AdhanService.start(this, "Test Prayer")
                    result.success(true)
                }
                "refreshPrayerWidget" -> {
                    PrayerTimesWidgetProvider.updateAllWidgets(this)
                    result.success(true)
                }
                "syncWidgetData" -> {
                    // Times are already in SharedPreferences; redraw and re-arm the refresh alarms.
                    PrayerTimesWidgetProvider.updateAllWidgets(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        
        // Setup stats method channel
        statsMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, STATS_CHANNEL)

        // Content notification channel (Flutter schedules verse/dhikr notification with delay)
        contentNotificationMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CONTENT_NOTIFICATION_CHANNEL)
        contentNotificationMethodChannel?.setMethodCallHandler { call, result ->
            if (call.method == "scheduleContentNotification") {
                @Suppress("UNCHECKED_CAST")
                val args = call.arguments as? Map<String, Any?>
                    ?: run {
                        result.error("INVALID_ARGS", "title, body, delaySeconds required", null)
                        return@setMethodCallHandler
                    }
                val title = args["title"] as? String ?: run {
                    result.error("INVALID_ARGS", "title required", null)
                    return@setMethodCallHandler
                }
                val body = args["body"] as? String ?: run {
                    result.error("INVALID_ARGS", "body required", null)
                    return@setMethodCallHandler
                }
                val delaySeconds = (args["delaySeconds"] as? Number)?.toInt() ?: 3
                val contentType = args["contentType"] as? String
                val surahId = (args["surahId"] as? Number)?.toInt()
                val ayahNum = (args["ayahNum"] as? Number)?.toInt()
                val endAyahNum = (args["endAyahNum"] as? Number)?.toInt()
                val adhkarId = (args["adhkarId"] as? Number)?.toInt()
                val categoryName = args["categoryName"] as? String
                
                ensureContentNotificationChannel()
                cancelPendingContentNotification("reschedule")
                val runnable = Runnable {
                    pendingContentNotificationRunnable = null
                    showContentNotificationFromFlutter(title, body, contentType, surahId, ayahNum, endAyahNum, adhkarId, categoryName)
                }
                pendingContentNotificationRunnable = runnable
                mainHandler.postDelayed(runnable, (delaySeconds * 1000L).coerceAtLeast(1000L))
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        
        // Initialize location client
        fusedLocationClient = com.google.android.gms.location.LocationServices.getFusedLocationProviderClient(this)
        
        handleIntent(intent, false)
        enginePreviouslyConfigured = true
    }

    private fun ensureContentNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                HesnMonitorService.CONTENT_NOTIFICATION_CHANNEL_ID,
                "Content reminder",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description =
                    "Verse or dhikr reminders; plays your default notification sound (adjust in system settings)"
                enableLights(false)
                enableVibration(false)
            }
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(channel)
        }
    }

    private fun cancelPendingContentNotification(reason: String) {
        val runnable = pendingContentNotificationRunnable ?: return
        mainHandler.removeCallbacks(runnable)
        pendingContentNotificationRunnable = null
        android.util.Log.d("MainActivity", "Canceled pending content notification ($reason)")
    }

    private fun clearStaleContentNotificationState(reason: String) {
        cancelPendingContentNotification(reason)
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(HesnMonitorService.CONTENT_NOTIFICATION_ID)
        getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
            .apply()
    }

    private fun showContentNotificationFromFlutter(
        title: String, 
        body: String, 
        contentType: String?, 
        surahId: Int?, 
        ayahNum: Int?,
        endAyahNum: Int?,
        adhkarId: Int? = null,
        categoryName: String? = null
    ) {
        val sessionId = StatsRecorder.newNotificationSessionId()
        val deleteIntent = Intent(this, ContentNotificationDismissReceiver::class.java).apply {
            putExtra("sessionId", sessionId)
            putExtra("contentType", contentType ?: "quran")
            surahId?.let { putExtra("surahId", it) }
            (endAyahNum ?: ayahNum)?.let { putExtra("ayahNum", it) }
            adhkarId?.let { putExtra("adhkarId", it) }
            categoryName?.let { putExtra("categoryName", it) }
        }
        val deletePending = PendingIntent.getBroadcast(
            this,
            HesnMonitorService.CONTENT_NOTIFICATION_ID,
            deleteIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val openIntent = Intent(this, MainActivity::class.java).apply {
            action = HesnMonitorService.ACTION_CONTENT_NOTIFICATION_TAPPED
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("sessionId", sessionId)
            // T007: Pass content extras for navigation when user taps notification
            putExtra("contentType", contentType ?: "quran")
            if (contentType == "quran" && surahId != null) {
                putExtra("surahId", surahId)
                putExtra("ayahNum", endAyahNum ?: ayahNum ?: 1)
            } else if (contentType == "hisn" || contentType == "supplication" || contentType == "adhkar") {
                adhkarId?.let { putExtra("adhkarId", it) }
                categoryName?.let { putExtra("categoryName", it) }
            }
        }
        val contentPending = PendingIntent.getActivity(
            this,
            HesnMonitorService.CONTENT_NOTIFICATION_ID,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // Remove parentheses from notification text
        val sanitizedTitle = title.replace("(", "").replace(")", "")
        val sanitizedBody = body.replace("(", "").replace(")", "")
        val notification = NotificationCompat.Builder(this, HesnMonitorService.CONTENT_NOTIFICATION_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setContentTitle(sanitizedTitle)
            .setContentText(sanitizedBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(sanitizedBody))
            .setContentIntent(contentPending)
            .setDeleteIntent(deletePending)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setDefaults(NotificationCompat.DEFAULT_SOUND)
            .build()
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .notify(HesnMonitorService.CONTENT_NOTIFICATION_ID, notification)

        StatsRecorder.recordNotificationShown(
            context = this,
            sessionId = sessionId,
            contentType = contentType,
            surahId = surahId,
            ayahNum = ayahNum,
            endSurahId = surahId,
            endAyahNum = endAyahNum ?: ayahNum,
            categoryName = categoryName,
            adhkarId = adhkarId
        )
        val normalizedType = when (contentType?.lowercase()) {
            "quran" -> "quran"
            "hisn", "supplication", "adhkar" -> "hisn"
            else -> null
        }
        if (normalizedType != null) {
            val lastAya = endAyahNum ?: ayahNum ?: 0
            val providedContent = ContentWithMetadata(
                arabicText = body,
                reference = "",
                contentType = normalizedType,
                surahId = surahId ?: 0,
                ayahNum = ayahNum ?: 0,
                lastSurahId = surahId ?: 0,
                lastAyahNum = lastAya,
                categoryName = categoryName ?: "",
                adhkarId = adhkarId ?: 0
            )
            val eventId = ContentProgressCoordinator.newEventId(
                ContentProgressCoordinator.CHANNEL_NOTIFICATION_POSTED
            )
            ContentProgressCoordinator.consumeProvidedContent(
                context = this,
                channel = ContentProgressCoordinator.CHANNEL_NOTIFICATION_POSTED,
                eventId = eventId,
                content = providedContent
            )
        } else {
            android.util.Log.w(
                "MainActivity",
                "showContentNotificationFromFlutter: Missing content type, progress not advanced"
            )
        }

        getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, true)
            .putString(Constants.PrefKeys.CONTENT_NOTIFICATION_SESSION_ID, sessionId)
            .apply()
    }
    
    override fun onResume() {
        super.onResume()

        val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        // Content reminders now run via lightweight periodic worker when no blocked apps are monitored.
        ContentReminderWorker.schedulePeriodic(applicationContext)
        if (shouldRunMonitorService(prefs)) {
            // Keep fallback health mechanisms alive when monitoring is actually needed.
            val now = System.currentTimeMillis()
            if (now - lastHealthChainScheduleAt >= HEALTH_CHAIN_SCHEDULE_DEBOUNCE_MS) {
                ServiceHealthWorker.schedulePeriodic(applicationContext)
                ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
                lastHealthChainScheduleAt = now
            }

            var startAttempted = false
            // Always check service health when app comes to foreground
            val isServiceRunning = isServiceRunning(HesnMonitorService::class.java)
            if (!isServiceRunning) {
                android.util.Log.w("MainActivity", "HesnMonitorService not running on resume - restarting")
                try {
                    startMonitorService()
                    startAttempted = true
                    android.util.Log.d("MainActivity", "Restarted HesnMonitorService on resume")
                } catch (e: Exception) {
                    android.util.Log.e("MainActivity", "Failed to restart HesnMonitorService on resume", e)
                }
            }

            // Check if service needs to be restarted after background restriction
            val needsRestart = prefs.getBoolean("service_needs_restart", false)
            if (needsRestart) {
                android.util.Log.d("MainActivity", "Service needs restart - attempting to restart HesnMonitorService")
                if (!startAttempted) {
                    // Try to restart the service (app is now in foreground, so it should work)
                    try {
                        startMonitorService()
                        startAttempted = true
                        android.util.Log.d("MainActivity", "Successfully restarted HesnMonitorService")
                    } catch (e: Exception) {
                        android.util.Log.e("MainActivity", "Failed to restart HesnMonitorService", e)
                    }
                }
                // Clear restart-notification flags after foreground recovery attempt.
                prefs.edit()
                    .putBoolean("service_needs_restart", false)
                    .putBoolean("health_notification_showing", false)
                    .apply()
            }
        } else {
            prefs.edit().putBoolean("service_needs_restart", false).apply()
            ServiceRestartReceiver.cancelScheduledAlarms(applicationContext)
            ServiceHealthWorker.cancelPeriodic(applicationContext)
            if (isServiceRunning(HesnMonitorService::class.java)) {
                android.util.Log.d("MainActivity", "Monitoring not needed right now; stopping HesnMonitorService")
                stopMonitorService()
            }
        }
        
        // Register stats update receiver
        val filter = IntentFilter("com.ahmed.app.STATS_UPDATED")
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(statsUpdateReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(statsUpdateReceiver, filter)
        }
    }
    
    override fun onPause() {
        super.onPause()
        // Unregister stats receiver
        try {
            unregisterReceiver(statsUpdateReceiver)
        } catch (e: Exception) {
            // Already unregistered or never registered
        }
    }

    override fun onDestroy() {
        cancelPendingContentNotification("activity_destroy")
        try {
            unregisterReceiver(refillRequestReceiver)
        } catch (e: Exception) {
            // Already unregistered or never registered
        }
        try {
            unregisterReceiver(lastReadUpdateReceiver)
        } catch (e: Exception) {
            // Already unregistered or never registered
        }
        super.onDestroy()
    }
    
    

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        android.util.Log.d("MainActivity", "onNewIntent received: ${intent.action}")
        // Handle new intent (Warm Start) - pass isNewIntent=true
        handleIntent(intent, true)
    }


    private fun isAccessibilityServiceEnabled(): Boolean {
        // Service removed, always return false
        return false
    }

    private fun openAccessibilitySettings() {
        val intent = Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS)
        startActivity(intent)
    }

    private fun requestOverlayPermission() {
        val intent = Intent(
            android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
            android.net.Uri.parse("package:$packageName")
        )
        startActivity(intent)
    }
    
    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(android.content.Context.APP_OPS_SERVICE) as android.app.AppOpsManager
        val mode = appOps.checkOpNoThrow(
            android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            packageName
        )
        return mode == android.app.AppOpsManager.MODE_ALLOWED
    }
    
    private fun requestUsageStatsPermission() {
        val intent = Intent(android.provider.Settings.ACTION_USAGE_ACCESS_SETTINGS)
        startActivity(intent)
    }
    
    private fun startMonitorService() {
        try {
            val intent = Intent(this, HesnMonitorService::class.java)
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            android.util.Log.d("MainActivity", "Started HesnMonitorService (specialUse on Android 14+)")
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "Failed to start HesnMonitorService", e)
            // If we can't start from background (Android 12+), set flag for retry when app comes to foreground
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.S &&
                e is android.app.ForegroundServiceStartNotAllowedException) {
                val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit().putBoolean("service_needs_restart", true).apply()
                android.util.Log.d("MainActivity", "Service start blocked (background), will retry on resume")
            }
        }
    }
    
    private fun stopMonitorService() {
        HesnMonitorService.requestStop(this, "main_activity_stop")
        android.util.Log.d("MainActivity", "Requested HesnMonitorService stop")
    }
    
    private fun requestIgnoreBatteryOptimizations() {
        val intent = Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
        intent.data = android.net.Uri.parse("package:$packageName")
        startActivity(intent)
    }

    private fun shouldRunMonitorService(
        prefs: android.content.SharedPreferences = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
    ): Boolean {
        val blockedAppsCount = try {
            val raw = prefs.getString(Constants.PrefKeys.BLOCKED_APPS_LIST, "[]") ?: "[]"
            org.json.JSONArray(raw).length()
        } catch (_: Exception) {
            0
        }
        return blockedAppsCount > 0
    }
    
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == LOCATION_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.any { it == android.content.pm.PackageManager.PERMISSION_GRANTED }
            pendingLocationPermissionResult?.success(granted)
            pendingLocationPermissionResult = null
        }
    }

    private fun checkLocationPermission(): Boolean {
        return ContextCompat.checkSelfPermission(this, android.Manifest.permission.ACCESS_FINE_LOCATION) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, android.Manifest.permission.ACCESS_COARSE_LOCATION) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED
    }

    private fun getCurrentLocation(callback: (Double?, Double?) -> Unit) {
        if (!checkLocationPermission()) {
            android.util.Log.e("MainActivity", "Location permission not granted")
            callback(null, null)
            return
        }

        val client = fusedLocationClient
        if (client == null) {
            android.util.Log.e("MainActivity", "FusedLocationClient not initialised")
            callback(null, null)
            return
        }

        try {
            // Try a fresh fix first (API 21+); fall back to cached lastLocation.
            val cancellationSource = com.google.android.gms.tasks.CancellationTokenSource()
            client.getCurrentLocation(
                com.google.android.gms.location.Priority.PRIORITY_BALANCED_POWER_ACCURACY,
                cancellationSource.token,
            ).addOnSuccessListener { location ->
                if (location != null) {
                    android.util.Log.d("MainActivity", "Fresh location: ${location.latitude}, ${location.longitude}")
                    callback(location.latitude, location.longitude)
                } else {
                    // Fresh fix unavailable — fall back to last known position.
                    android.util.Log.w("MainActivity", "Fresh location null, trying lastLocation")
                    client.lastLocation.addOnSuccessListener { last ->
                        if (last != null) {
                            android.util.Log.d("MainActivity", "LastLocation: ${last.latitude}, ${last.longitude}")
                            callback(last.latitude, last.longitude)
                        } else {
                            android.util.Log.e("MainActivity", "Both fresh and last location are null")
                            callback(null, null)
                        }
                    }.addOnFailureListener { e ->
                        android.util.Log.e("MainActivity", "lastLocation failed: ${e.message}")
                        callback(null, null)
                    }
                }
            }.addOnFailureListener { e ->
                android.util.Log.e("MainActivity", "getCurrentLocation failed: ${e.message}")
                callback(null, null)
            }
        } catch (e: SecurityException) {
            android.util.Log.e("MainActivity", "Security exception: ${e.message}")
            callback(null, null)
        }
    }

    @SuppressWarnings("deprecation")
    private fun isServiceRunning(serviceClass: Class<*>): Boolean {
        val manager = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
        for (service in manager.getRunningServices(Int.MAX_VALUE)) {
            if (serviceClass.name == service.service.className) {
                return true
            }
        }
        return false
    }
}
