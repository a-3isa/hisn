package com.example.hisn

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class FlutterOverlayActivity : FlutterActivity() {
    
    companion object {
        private const val TAG = "FlutterOverlayActivity"
        private const val CHANNEL = "com.example.hisn/overlay"
        const val ENGINE_ID = "intervention_engine"
        
        // Store the blocked package so it can be accessed by the method channel
        private var currentBlockedPackage: String? = null
        
        // Pre-warm the Flutter engine with the intervention entrypoint
        fun prewarmEngine(context: Context, blockedPackage: String? = null) {
            Log.d(TAG, "prewarmEngine called with blockedPackage: $blockedPackage")
            
            // Store the blocked package for later retrieval
            currentBlockedPackage = blockedPackage
            
            // Check if engine already exists in cache
            val existing = FlutterEngineCache.getInstance().get(ENGINE_ID)
            if (existing != null) {
                Log.d(TAG, "Engine already exists in cache, updating method channel")
                // Set up method channel on existing engine
                setupMethodChannel(existing, context)
                return
            }
            
            Log.d(TAG, "Creating NEW FlutterEngine for intervention overlay")
            val engine = FlutterEngine(context.applicationContext)
            
            // Set up method channel BEFORE executing Dart code
            setupMethodChannel(engine, context)
            
            // Execute the interventionMain entrypoint
            Log.d(TAG, "Executing interventionMain entrypoint")
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault().let { 
                    DartExecutor.DartEntrypoint(
                        it.pathToBundle,
                        "interventionMain"
                    )
                }
            )
            
            // Cache it for the activity to use
            FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
            Log.d(TAG, "FlutterEngine created and cached with ID: $ENGINE_ID")
        }
        
        private fun setupMethodChannel(engine: FlutterEngine, context: Context) {
            Log.d(TAG, "Setting up MethodChannel '$CHANNEL'")
            MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
                .setMethodCallHandler { call, result ->
                    Log.d(TAG, "MethodCall received: ${call.method}")
                    when (call.method) {
                        "closeApp" -> {
                            Log.d(TAG, "Handling closeApp request")
                            // Dismiss the overlay service first
                            OverlayService.dismiss(context)
                            
                            val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                                addCategory(Intent.CATEGORY_HOME)
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                            }
                            Log.d(TAG, "Starting home activity")
                            context.startActivity(homeIntent)
                            result.success(true)
                        }
                        "continueToApp" -> {
                            Log.d(TAG, "Handling continueToApp request")
                            // Dismiss the overlay service
                            OverlayService.dismiss(context)
                            result.success(true)
                        }
                        "getBlockedPackage" -> {
                            Log.d(TAG, "Handling getBlockedPackage request, returning: $currentBlockedPackage")
                            result.success(currentBlockedPackage)
                        }
                        "navigateToContent" -> {
                            Log.d(TAG, "Handling navigateToContent request")
                            // 1. Dismiss overlay service
                            OverlayService.dismiss(context)

                            // 2. Prepare intent for MainActivity
                            val homeIntent = Intent(context, MainActivity::class.java).apply {
                                action = "navigateToContent"
                                addCategory(Intent.CATEGORY_LAUNCHER)
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                                
                                // 3. Add extras from arguments
                                val args = call.arguments as? Map<String, Any>
                                if (args != null) {
                                    args["contentType"]?.let { putExtra("contentType", it as String) }
                                    args["surahId"]?.let { putExtra("surahId", it as Int) }
                                    args["ayahNum"]?.let { putExtra("ayahNum", it as Int) }
                                    args["categoryName"]?.let { putExtra("categoryName", it as String) }
                                }
                            }

                            // 4. Start activity
                            Log.d(TAG, "Starting MainActivity with navigation extras")
                            context.startActivity(homeIntent)
                            result.success(true)
                        }
                        else -> {
                            Log.d(TAG, "Unimplemented method: ${call.method}")
                            result.notImplemented()
                        }
                    }
                }
            Log.d(TAG, "MethodChannel setup complete")
        }
        
        fun destroyEngine() {
            Log.d(TAG, "destroyEngine called")
            FlutterEngineCache.getInstance().get(ENGINE_ID)?.destroy()
            FlutterEngineCache.getInstance().remove(ENGINE_ID)
            currentBlockedPackage = null
        }
    }
    
    // Track timing
    private var activityStartTime = 0L
    private var blockedPackage: String? = null
    
    private fun log(message: String) {
        val timestamp = SimpleDateFormat("HH:mm:ss.SSS", Locale.US).format(Date())
        val stackTrace = Thread.currentThread().stackTrace
        // Index 3 is usually the caller
        val lineNumber = if (stackTrace.size > 3) stackTrace[3].lineNumber else 0
        // Calculate time since activity start
        val timeSinceStart = if (activityStartTime > 0) " (+${System.currentTimeMillis() - activityStartTime}ms)" else ""
        Log.d(TAG, "[$timestamp] [Line $lineNumber]$timeSinceStart $message")
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        activityStartTime = System.currentTimeMillis()
        log("onCreate called - Activity starting")
        super.onCreate(savedInstanceState)
        log("super.onCreate returned")
        
        // DEBUG: Add a native view to verify window visibility
        try {
            val textView = android.widget.TextView(this)
            textView.text = "TEST OVERLAY - IF YOU SEE THIS, NATIVE WINDOW WORKS"
            textView.setTextColor(android.graphics.Color.WHITE)
            textView.setBackgroundColor(android.graphics.Color.RED)
            textView.textSize = 24f
            textView.gravity = android.view.Gravity.CENTER
            
            val params = android.widget.FrameLayout.LayoutParams(
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                300 // Height
            )
            params.gravity = android.view.Gravity.CENTER
            
            addContentView(textView, params)
            log("Added native test view to window")
        } catch (e: Exception) {
            Log.e(TAG, "Error adding test view", e)
        }
        
        blockedPackage = intent.getStringExtra("blocked_package")
        log("Blocked package from intent: $blockedPackage")
        
        // Update the companion object's blocked package
        currentBlockedPackage = blockedPackage
        
        // Configure window to show over other apps
        try {
            log("Configuring window flags...")
            window.apply {
                // Clear any existing flags that might hide the window
                clearFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE)
                clearFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE)
                
                // Key flags for overlay visibility
                addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED)
                addFlags(WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD)
                addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                addFlags(WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
                addFlags(WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS)
                
                // Try to set as overlay type (requires SYSTEM_ALERT_WINDOW permission)
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                    log("Setting TYPE_APPLICATION_OVERLAY")
                    try {
                        setType(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY)
                    } catch (e: Exception) {
                        Log.e(TAG, "Could not set TYPE_APPLICATION_OVERLAY", e)
                    }
                }
                
                // Make it cover the entire screen
                attributes = attributes.apply {
                    width = WindowManager.LayoutParams.MATCH_PARENT
                    height = WindowManager.LayoutParams.MATCH_PARENT
                }
                
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O_MR1) {
                    log("Setting O_MR1 specific flags")
                    setShowWhenLocked(true)
                    setTurnScreenOn(true)
                }
                
                // Ensure window is visible
                decorView.visibility = android.view.View.VISIBLE
                decorView.alpha = 1.0f
                log("Window decorView set to VISIBLE")
            }
            log("Window flags configured successfully")
            
            // Post to ensure window is shown after layout
            window.decorView.post {
                try {
                    log("Post-layout: Ensuring window is visible")
                    window.decorView.requestFocus()
                    window.decorView.bringToFront()
                    // Force invalidate to ensure rendering
                    window.decorView.invalidate()
                } catch (e: Exception) {
                    Log.e(TAG, "Error in post-layout visibility", e)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error configuring window flags", e)
        }
    }
    
    override fun onNewIntent(intent: Intent) {
        log("onNewIntent called")
        super.onNewIntent(intent)
        // Update blocked package if a new intent comes in
        val newPackage = intent.getStringExtra("blocked_package")
        log("onNewIntent - old package: $blockedPackage, new package: $newPackage")
        blockedPackage = newPackage
        currentBlockedPackage = newPackage
    }
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        log("configureFlutterEngine called")
        super.configureFlutterEngine(flutterEngine)
        log("super.configureFlutterEngine returned")
        
        // Method channel is already set up during pre-warming, so just log
        log("Method channel already configured during pre-warming")
        log("Flutter engine configuration complete")
    }
    
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        log("onWindowFocusChanged: hasFocus=$hasFocus")
        
        if (hasFocus) {
            // Hide system UI for full immersion when we have focus
            window.decorView.systemUiVisibility = (
                android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                or android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                or android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                or android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                or android.view.View.SYSTEM_UI_FLAG_FULLSCREEN
                or android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
            )
            log("System UI hidden for immersive mode")
        }
    }
    
    override fun onResume() {
        super.onResume()
        log("onResume called")
        
        try {
            // Ensure the window is fully visible
            window.decorView.visibility = android.view.View.VISIBLE
            window.decorView.requestFocus()
            
            // Make sure window is interactive
            log("Ensuring window is focusable and interactive")
            window.clearFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE)
            window.clearFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL)
            
            log("Window setup in onResume complete")
        } catch (e: Exception) {
            Log.e(TAG, "Error in onResume window setup", e)
        }
    }
    
    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // Allow back button to dismiss overlay as escape mechanism
        log("Back button pressed - dismissing overlay")
        OverlayService.dismiss(this)
        finish()
    }
    
    override fun onPause() {
        log("onPause called")
        super.onPause()
        log("super.onPause returned")
    }
    
    override fun onDestroy() {
        log("onDestroy called")
        super.onDestroy()
        log("super.onDestroy returned")
    }


    override fun shouldDestroyEngineWithHost(): Boolean {
        log("shouldDestroyEngineWithHost called - returning false to keep engine alive")
        return false // Keep the engine alive for reuse
    }
    
    // Tell FlutterActivity to use our cached engine
    override fun getCachedEngineId(): String {
        log("getCachedEngineId called - returning '$ENGINE_ID'")
        return ENGINE_ID
    }
}

