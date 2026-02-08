package com.ahmed.hisn

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Enable edge-to-edge for Android 15+ compatibility and consistent display on all devices
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        PeriodicReminderReceiver.schedule(this)
    }

    private val CHANNEL = "com.hesn.app/monitor"
    private val PRAYER_CHANNEL = "com.hesn.app/prayer"
    private val STATS_CHANNEL = "com.hesn.app/stats"

    private var methodChannel: MethodChannel? = null
    private var prayerMethodChannel: MethodChannel? = null
    private var statsMethodChannel: MethodChannel? = null

    private var pendingInterruptAction = false
    private var pendingNavigationArgs: Map<String, Any?>? = null
    
    private var fusedLocationClient: com.google.android.gms.location.FusedLocationProviderClient? = null
    
    // BroadcastReceiver for statistics updates from OverlayService
    private val statsUpdateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.hesn.app.STATS_UPDATED") {
                android.util.Log.d("MainActivity", "Stats update broadcast received")
                // Notify Flutter to refresh stats UI
                statsMethodChannel?.invokeMethod("onStatsUpdated", null)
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
            // User tapped content notification: dismiss, advance progress, allow next after interval
            android.util.Log.d("MainActivity", "Content notification tapped")
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
            notificationManager.cancel(HesnMonitorService.CONTENT_NOTIFICATION_ID)
            val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            prefs.edit()
                .putLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME, now)
                .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
                .apply()
            ContentManager.getContentWithMetadata(this)
            android.util.Log.d("MainActivity", "Content notification dismissed (tap); progress advanced")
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
                "triggerInterruptionOverlay" -> {
                    // Cold start: Flutter detected pending INTERRUPT; show overlay now
                    if (android.provider.Settings.canDrawOverlays(this)) {
                        com.ahmed.hisn.OverlayService.show(this, packageName)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
        
        // Setup prayer method channel... (omitted for brevity, unchanged)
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
        
        // Initialize location client
        fusedLocationClient = com.google.android.gms.location.LocationServices.getFusedLocationProviderClient(this)
        
        // Handle initial intent (Cold Start) - pass isNewIntent=false
        handleIntent(intent, false)
    }
    
    override fun onResume() {
        super.onResume()
        
        // Check if service needs to be restarted after background restriction
        val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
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
        
        // Schedule periodic health check for service monitoring
        // Schedules health check every 45 minutes to detect if service has stopped
        scheduleServiceHealthCheck()
        
        // Register stats update receiver
        val filter = IntentFilter("com.hesn.app.STATS_UPDATED")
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
        val intent = Intent(this, HesnMonitorService::class.java)
        startForegroundService(intent)
        android.util.Log.d("MainActivity", "Started HesnMonitorService")
    }
    
    private fun stopMonitorService() {
        val intent = Intent(this, HesnMonitorService::class.java)
        stopService(intent)
        android.util.Log.d("MainActivity", "Stopped HesnMonitorService")
    }
    
    private fun requestIgnoreBatteryOptimizations() {
        val intent = Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
        intent.data = android.net.Uri.parse("package:$packageName")
        startActivity(intent)
    }
    
    private fun scheduleServiceHealthCheck() {
        try {
            // Periodic health check every 45 minutes (reduces notification frequency; monitoring still reliable)
            val healthCheckRequest = androidx.work.PeriodicWorkRequestBuilder<ServiceHealthWorker>(
                45, java.util.concurrent.TimeUnit.MINUTES
            ).setConstraints(
                androidx.work.Constraints.Builder()
                    .setRequiresBatteryNotLow(false) // Run even when battery is low
                    .build()
            ).build()
            
            // Enqueue with KEEP policy to avoid duplicates
            androidx.work.WorkManager.getInstance(this).enqueueUniquePeriodicWork(
                "service_health_check",
                androidx.work.ExistingPeriodicWorkPolicy.KEEP,
                healthCheckRequest
            )
            
            android.util.Log.d("MainActivity", "Scheduled service health check worker")
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "Failed to schedule health check", e)
        }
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
