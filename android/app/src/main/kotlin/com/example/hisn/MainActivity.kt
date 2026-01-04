package com.example.hisn

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.hesn.app/monitor"
    private var methodChannel: MethodChannel? = null
    private var pendingInterruptAction = false

    private fun handleIntent(intent: Intent) {
        android.util.Log.d("MainActivity", "handleIntent: action=${intent.action}")
        if (intent.action == "INTERRUPT") {
            android.util.Log.d("MainActivity", "INTERRUPT action received")
            if (methodChannel != null) {
                // Add a small delay to ensure Flutter is ready to receive the call
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                    android.util.Log.d("MainActivity", "Invoking showInterruptionOverlay on Flutter")
                    methodChannel?.invokeMethod("showInterruptionOverlay", null)
                }, 500)
            } else {
                android.util.Log.d("MainActivity", "Method channel not ready, setting pending action")
                pendingInterruptAction = true
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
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
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        
        // Handle initial intent if app was launched by service
        handleIntent(intent)
        
        // Handle pending action if Flutter engine was configured after intent was received
        if (pendingInterruptAction) {
            android.util.Log.d("MainActivity", "Processing pending interrupt action")
            pendingInterruptAction = false
            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                methodChannel?.invokeMethod("showInterruptionOverlay", null)
            }, 1000)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        android.util.Log.d("MainActivity", "onNewIntent received: ${intent.action}")
        handleIntent(intent)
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
}
