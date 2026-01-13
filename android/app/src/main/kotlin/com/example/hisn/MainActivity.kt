package com.example.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.hesn.app/monitor"
    private val PRAYER_CHANNEL = "com.hesn.app/prayer"
    private val STATS_CHANNEL = "com.hesn.app/stats"
    private val OVERLAY_CHANNEL = "com.example.hisn/overlay"
    private var methodChannel: MethodChannel? = null
    private var prayerMethodChannel: MethodChannel? = null
    private var statsMethodChannel: MethodChannel? = null
    private var overlayMethodChannel: MethodChannel? = null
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
            
            android.util.Log.d("MainActivity", "navigateToContent received: type=$type, cat=$cat, surah=$surah")
            

            
            val args = mapOf(
                "contentType" to type,
                "surahId" to surah,
                "ayahNum" to intent.getIntExtra("ayahNum", -1),
                "categoryName" to cat
            )
            
            // Always store as pending for cold start retrieval
            pendingNavigationArgs = args
            
            // If it's a new intent (app running), push immediately
            if (isNewIntent && methodChannel != null) {
                android.util.Log.d("MainActivity", "Pushing navigation event to Flutter")
                methodChannel?.invokeMethod("navigateToContent", args)
                pendingNavigationArgs = null 
            }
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
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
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
                else -> result.notImplemented()
            }
        }
        
        // Setup stats method channel
        statsMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, STATS_CHANNEL)
        
        // Setup overlay method channel
        overlayMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OVERLAY_CHANNEL)
        overlayMethodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getBlockedPackage" -> {
                    // This is called during app startup to check if we're in overlay mode
                    // For normal app launch, return null
                    // The overlay is handled by OverlayService separately
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        
        // Initialize location client
        fusedLocationClient = com.google.android.gms.location.LocationServices.getFusedLocationProviderClient(this)
        
        // Handle initial intent (Cold Start) - pass isNewIntent=false
        handleIntent(intent, false)
    }
    
    // ... existing onResume/onPause ...

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        android.util.Log.d("MainActivity", "onNewIntent received: ${intent.action}")
        // Handle new intent (Warm Start) - pass isNewIntent=true
        handleIntent(intent, true)
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val am = getSystemService(android.content.Context.ACCESSIBILITY_SERVICE) as android.view.accessibility.AccessibilityManager
        val enabledServices = am.getEnabledAccessibilityServiceList(android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
        for (service in enabledServices) {
            if (service.id.contains(packageName) && service.id.contains("HesnAccessibilityService")) {
                return true
            }
        }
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
}
