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
import androidx.core.app.NotificationCompat
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Edge-to-edge for Android 15+ compatibility and consistent display on all devices
        WindowCompat.setDecorFitsSystemWindows(window, false)
        super.onCreate(savedInstanceState)
        // Register overlay dismiss receiver so we receive when app is in background (user in WhatsApp, overlay dismissed)
        val overlayFilter = IntentFilter(OverlayService.ACTION_OVERLAY_DISMISSED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(overlayDismissReceiver, overlayFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(overlayDismissReceiver, overlayFilter)
        }
        // When overlay is shown, ask Flutter to schedule next content so next prefetch gets new content (Quran/Adhkar)
        val overlayShownFilter = IntentFilter(OverlayService.ACTION_OVERLAY_SHOWN)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(overlayShownReceiver, overlayShownFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(overlayShownReceiver, overlayShownFilter)
        }
        // Register last read update receiver so home screen can refresh when overlay updates last displayed index
        val lastReadFilter = IntentFilter("com.ahmed.app.LAST_READ_UPDATED")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(lastReadUpdateReceiver, lastReadFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(lastReadUpdateReceiver, lastReadFilter)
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
    
    private var fusedLocationClient: com.google.android.gms.location.FusedLocationProviderClient? = null
    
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

    // When native overlay is dismissed, ask Flutter to schedule next content (50/50 Quran/Adhkar)
    private val overlayDismissReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == OverlayService.ACTION_OVERLAY_DISMISSED) {
                android.util.Log.d("MainActivity", "Overlay dismissed - requesting Flutter to schedule next content")
                mainHandler.post {
                    methodChannel?.invokeMethod("scheduleNextOverlayContent", null, object : MethodChannel.Result {
                        override fun success(result: Any?) {
                            android.util.Log.d("MainActivity", "scheduleNextOverlayContent completed")
                        }
                        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {}
                        override fun notImplemented() {}
                    })
                }
            }
        }
    }

    // When overlay is SHOWN, ask Flutter to schedule NEXT content so next prefetch gets Quran/Adhkar variety
    private val overlayShownReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == OverlayService.ACTION_OVERLAY_SHOWN) {
                android.util.Log.d("MainActivity", "Overlay shown - requesting Flutter to schedule next content for prefetch")
                mainHandler.post {
                    methodChannel?.invokeMethod("scheduleNextOverlayContent", null, object : MethodChannel.Result {
                        override fun success(result: Any?) {
                            android.util.Log.d("MainActivity", "scheduleNextOverlayContent (after show) completed")
                        }
                        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {}
                        override fun notImplemented() {}
                    })
                }
            }
        }
    }

    private fun handleIntent(intent: Intent, isNewIntent: Boolean) {
        android.util.Log.d("MainActivity", "handleIntent: action=${intent.action}, isNewIntent=$isNewIntent")
        
        if (intent.action == "INTERRUPT") {
             android.util.Log.d("MainActivity", "INTERRUPT action received")
             // ... handling for interrupt ...
             if (isNewIntent && methodChannel != null) {
                 methodChannel?.invokeMethod("showInterruptionOverlay", null)
             } else {
                 pendingInterruptAction = true
             }
        } else if (intent.action == "navigateToContent") {
            val type = intent.getStringExtra("contentType")
            val cat = intent.getStringExtra("categoryName")
            val surah = intent.getIntExtra("surahId", -1)
            val ayah = intent.getIntExtra("ayahNum", -1)
            val adhkarId = intent.getIntExtra("adhkarId", -1)
            
            android.util.Log.d("MainActivity", "navigateToContent received: type=$type, cat=$cat, surah=$surah, ayah=$ayah, adhkarId=$adhkarId")
            
            val args = mapOf(
                "contentType" to type,
                "surahId" to surah,
                "ayahNum" to ayah,
                "categoryName" to cat,
                "adhkarId" to adhkarId
            )
            
            // Always store as pending navigation
            pendingNavigationArgs = args
            
            // For warm starts (app already running), we need to manually trigger the check
            // because checkPendingNavigation only runs on initial app load
            if (isNewIntent && methodChannel != null) {
                android.util.Log.d("MainActivity", "App is warm - triggering navigation callback")
                // Notify Flutter that there's new navigation to handle
                // Use a small delay to ensure UI is ready
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                    methodChannel?.invokeMethod("navigateToContent", args)
                    pendingNavigationArgs = null // Clear after pushing
                }, 100)
            } else {
                android.util.Log.d("MainActivity", "App is cold - navigation will be checked on startup")
            }
        } else if (intent.action == "CLEAR_HEALTH_NOTIFICATION") {
            // User tapped health notification - clear the flag so new notifications can be sent
            android.util.Log.d("MainActivity", "Clearing health notification flag")
            val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean("health_notification_showing", false).apply()
            
            // Also dismiss the notification
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            notificationManager.cancel(9999)
        } else if (intent.action == HesnMonitorService.ACTION_CONTENT_NOTIFICATION_TAPPED) {
            // User tapped content notification: dismiss, navigate to content, allow next after interval
            android.util.Log.d("MainActivity", "Content notification tapped")
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            notificationManager.cancel(HesnMonitorService.CONTENT_NOTIFICATION_ID)
            val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            prefs.edit()
                .putLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME, now)
                .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
                .apply()
            // T008: Pass intent extras to Flutter for navigation (contentType, surahId, ayahNum, adhkarId, categoryName)
            val navArgs = mutableMapOf<String, Any?>()
            intent.getStringExtra("contentType")?.let { navArgs["contentType"] = it }
            if (intent.hasExtra("surahId")) navArgs["surahId"] = intent.getIntExtra("surahId", 0)
            if (intent.hasExtra("ayahNum")) navArgs["ayahNum"] = intent.getIntExtra("ayahNum", 0)
            if (intent.hasExtra("adhkarId")) navArgs["adhkarId"] = intent.getIntExtra("adhkarId", 0)
            intent.getStringExtra("categoryName")?.let { navArgs["categoryName"] = it }

            val contentType = intent.getStringExtra("contentType")
            val surahId = if (intent.hasExtra("surahId")) intent.getIntExtra("surahId", 0) else null
            val ayahNum = if (intent.hasExtra("ayahNum")) intent.getIntExtra("ayahNum", 0) else null
            val adhkarId = if (intent.hasExtra("adhkarId")) intent.getIntExtra("adhkarId", 0) else null
            val categoryName = intent.getStringExtra("categoryName")
            val sessionId = intent.getStringExtra("sessionId")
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

            contentNotificationMethodChannel?.invokeMethod("contentNotificationDismissed", if (navArgs.isNotEmpty()) navArgs else null)
            android.util.Log.d("MainActivity", "Content notification dismissed (tap); Flutter will navigate")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPendingNavigation" -> {
                    // Flutter calls this on startup
                    val args = pendingNavigationArgs
                    pendingNavigationArgs = null // Clear after reading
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
                    // Sync last-read ayah index from Flutter so overlay and home "last read" match
                    val index = (call.arguments as? Number)?.toInt() ?: 0
                    val nextPrefetch = (index + 1) % 6236 // Total Quran verses
                    android.util.Log.d("MainActivity", "📌 setQuranContentIndex: Current=$index -> NextPrefetch=$nextPrefetch (manual update from Flutter)")
                    getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                        .edit()
                        .putLong(Constants.PrefKeys.CONTENT_INDEX_QURAN, nextPrefetch.toLong())
                        .putInt(Constants.PrefKeys.QURAN_LAST_DISPLAYED_INDEX, index)
                        .remove(Constants.PrefKeys.SCHEDULED_CONTENT) // flush stale pre-scheduled content
                        .apply()
                    clearStaleContentNotificationState("manual_quran_position_update")
                    // Invalidate service in-memory prefetch so overlay uses fresh position.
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
                    result.success(checkLocationPermission())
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
        
        // Handle initial intent (Cold Start) - pass isNewIntent=false
        handleIntent(intent, false)
    }

    private fun ensureContentNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                HesnMonitorService.CONTENT_NOTIFICATION_CHANNEL_ID,
                "Content reminder",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Verse or dhikr when you haven't opened a blocked app for a while"
                enableLights(true)
                enableVibration(true)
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
            .remove(Constants.PrefKeys.SCHEDULED_CONTENT)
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
            .setPriority(NotificationCompat.PRIORITY_HIGH)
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

        // Advance index so overlay/last-read and next notification stay in sync
        // When triggered from Flutter, we must manually advance the index here
        if (contentType == "quran") {
             android.util.Log.d("MainActivity", "ðŸ”” showContentNotificationFromFlutter: Type=quran, invoking advanceQuranIndexAfterDisplay with $surahId:$endAyahNum")
             // Use endAyahNum as the 'lastAya' to ensure we skip the whole chunk
             val lastAya = endAyahNum ?: ayahNum
             if (surahId != null && lastAya != null) {
                 ContentManager.advanceQuranIndexAfterDisplay(this, surahId, lastAya)
             } else {
                 ContentManager.advanceQuranIndexAfterDisplay(this)
             }
        } else if (contentType == "hisn") {
             android.util.Log.d("MainActivity", "ðŸ”” showContentNotificationFromFlutter: Type=hisn, invoking advanceHisnIndexAfterDisplay")
             ContentManager.advanceHisnIndexAfterDisplay(this)
        } else {
             android.util.Log.w("MainActivity", "âš ï¸ showContentNotificationFromFlutter: Unknown/Missing type ($contentType), index not advanced")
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
        if (shouldRunMonitorService(prefs)) {
            // Keep fallback health mechanisms alive when monitoring is actually needed.
            val now = System.currentTimeMillis()
            if (now - lastHealthChainScheduleAt >= HEALTH_CHAIN_SCHEDULE_DEBOUNCE_MS) {
                ServiceHealthWorker.schedulePeriodic(applicationContext)
                ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
                lastHealthChainScheduleAt = now
            }

            // Always check service health when app comes to foreground
            val isServiceRunning = isServiceRunning(HesnMonitorService::class.java)
            if (!isServiceRunning) {
                android.util.Log.w("MainActivity", "HesnMonitorService not running on resume - restarting")
                try {
                    startMonitorService()
                    android.util.Log.d("MainActivity", "Restarted HesnMonitorService on resume")
                } catch (e: Exception) {
                    android.util.Log.e("MainActivity", "Failed to restart HesnMonitorService on resume", e)
                }
            }

            // Check if service needs to be restarted after background restriction
            val needsRestart = prefs.getBoolean("service_needs_restart", false)
            if (needsRestart) {
                android.util.Log.d("MainActivity", "Service needs restart - attempting to restart HesnMonitorService")
                // Clear the flag first
                prefs.edit()
                    .putBoolean("service_needs_restart", false)
                    .putBoolean("health_notification_showing", false) // Clear notification flag
                    .apply()

                // Try to restart the service (app is now in foreground, so it should work)
                try {
                    startMonitorService()
                    android.util.Log.d("MainActivity", "Successfully restarted HesnMonitorService")
                } catch (e: Exception) {
                    android.util.Log.e("MainActivity", "Failed to restart HesnMonitorService", e)
                }
            }
        } else {
            prefs.edit().putBoolean("service_needs_restart", false).apply()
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
            unregisterReceiver(overlayDismissReceiver)
        } catch (e: Exception) {
            // Already unregistered or never registered
        }
        try {
            unregisterReceiver(overlayShownReceiver)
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
            android.util.Log.d("MainActivity", "Started HesnMonitorService")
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
        HesnMonitorService.markManualStopRequested()
        val intent = Intent(this, HesnMonitorService::class.java)
        stopService(intent)
        android.util.Log.d("MainActivity", "Stopped HesnMonitorService")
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

        val contentIntervalMinutes = try {
            prefs.getInt(Constants.PrefKeys.CONTENT_NOTIFICATION_INTERVAL_MINUTES, 0)
        } catch (_: ClassCastException) {
            prefs.getLong(Constants.PrefKeys.CONTENT_NOTIFICATION_INTERVAL_MINUTES, 0L).toInt()
        }
        val onboardingComplete = prefs.getBoolean(Constants.PrefKeys.ONBOARDING_COMPLETE, false)
        val contentNotificationsEnabled = onboardingComplete && contentIntervalMinutes > 0

        return blockedAppsCount > 0 || contentNotificationsEnabled
    }
    
    private fun checkLocationPermission(): Boolean {
        return checkSelfPermission(android.Manifest.permission.ACCESS_FINE_LOCATION) == 
            android.content.pm.PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(android.Manifest.permission.ACCESS_COARSE_LOCATION) == 
            android.content.pm.PackageManager.PERMISSION_GRANTED
    }
    
    private fun getCurrentLocation(callback: (Double?, Double?) -> Unit) {
        if (!checkLocationPermission()) {
            android.util.Log.e("MainActivity", "Location permission not granted")
            callback(null, null)
            return
        }
        
        try {
            fusedLocationClient?.lastLocation?.addOnSuccessListener { location ->
                if (location != null) {
                    android.util.Log.d("MainActivity", "Location: ${location.latitude}, ${location.longitude}")
                    callback(location.latitude, location.longitude)
                } else {
                    android.util.Log.e("MainActivity", "Location is null")
                    callback(null, null)
                }
            }?.addOnFailureListener { e ->
                android.util.Log.e("MainActivity", "Failed to get location: ${e.message}")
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

