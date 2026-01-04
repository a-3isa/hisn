package com.example.hisn

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import android.view.WindowManager.LayoutParams.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * InterventionActivity displays the intervention overlay on top of blocked apps.
 * 
 * This activity is launched by HesnAccessibilityService when a blocked app is detected.
 * It uses Flutter to render the content display screen with a separate dart entrypoint.
 */
class InterventionActivity : FlutterActivity() {
    
    companion object {
        private const val CHANNEL = "com.hesn.app/intervention"
        private const val TAG = "InterventionActivity"
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Configure window to appear as an overlay over other apps
        window.apply {
            // Show over lockscreen and keep screen on
            addFlags(FLAG_SHOW_WHEN_LOCKED)
            addFlags(FLAG_DISMISS_KEYGUARD)
            addFlags(FLAG_KEEP_SCREEN_ON)
            addFlags(FLAG_TURN_SCREEN_ON)
            
            // Make it fullscreen
            addFlags(FLAG_FULLSCREEN)
            
            // Set window type to appear over other apps
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                setType(TYPE_APPLICATION_OVERLAY)
            } else {
                @Suppress("DEPRECATION")
                setType(TYPE_SYSTEM_ALERT)
            }
            
            // Make it cover the entire screen
            attributes = attributes.apply {
                width = MATCH_PARENT
                height = MATCH_PARENT
            }
        }
        
        // Get the blocked package name and log
        val blockedPackage = intent.getStringExtra("blocked_package") ?: "unknown"
        Log.d(TAG, "Showing intervention for: $blockedPackage")
    }
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "closeApp" -> {
                        Log.d(TAG, "User chose to close app - returning to home")
                        // Close this activity and return to home
                        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                            addCategory(Intent.CATEGORY_HOME)
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(homeIntent)
                        finish()
                        result.success(true)
                    }
                    "continueToApp" -> {
                        Log.d(TAG, "User chose to continue - dismissing overlay")
                        // Just close this activity, blocked app will resume
                        finish()
                        result.success(true)
                    }
                    "getBlockedPackage" -> {
                        val pkg = intent.getStringExtra("blocked_package") ?: ""
                        result.success(pkg)
                    }
                    else -> result.notImplemented()
                }
            }
    }
    
    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // Prevent back button from dismissing during timer
        // Flutter side will handle proper dismissal after timer completes
        Log.d(TAG, "Back button pressed - ignoring during intervention")
    }
    
    override fun getDartEntrypointFunctionName(): String {
        return "interventionMain"
    }
}
