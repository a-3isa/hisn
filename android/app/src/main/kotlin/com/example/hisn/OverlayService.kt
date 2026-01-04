package com.example.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.util.Log
import android.view.Gravity
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class OverlayService : Service() {

    companion object {
        private const val TAG = "OverlayService"
        const val EXTRA_PACKAGE_NAME = "package_name"
        private const val CHANNEL_ID = "overlay_service_channel"
        private const val NOTIFICATION_ID = 2001
        const val ACTION_DISMISS = "com.example.hisn.DISMISS_OVERLAY"
        const val ENGINE_ID = "intervention_engine"
        private const val METHOD_CHANNEL = "com.example.hisn/overlay"
        
        fun show(context: Context, packageName: String) {
            Log.d(TAG, "show() called for package: $packageName")
            val intent = Intent(context, OverlayService::class.java).apply {
                putExtra(EXTRA_PACKAGE_NAME, packageName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
        
        fun dismiss(context: Context) {
            Log.d(TAG, "dismiss() called")
            val intent = Intent(ACTION_DISMISS)
            context.sendBroadcast(intent)
            context.stopService(Intent(context, OverlayService::class.java))
        }
    }

    private var windowManager: WindowManager? = null
    private var flutterView: FlutterView? = null
    private var flutterEngine: FlutterEngine? = null
    private var containerView: android.view.View? = null

    private fun log(message: String) {
        val timestamp = SimpleDateFormat("HH:mm:ss.SSS", Locale.US).format(Date())
        Log.d(TAG, "[$timestamp] $message")
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        log("onCreate called")
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        
        // Initialize engine if not already done (normally pre-warmed, but just in case)
        initializeEngine()
    }

    private fun initializeEngine() {
        // Check cache first
        flutterEngine = FlutterEngineCache.getInstance().get(ENGINE_ID)
        
        if (flutterEngine == null) {
            log("Creating new FlutterEngine")
            flutterEngine = FlutterEngine(applicationContext)
            
            // Setup MethodChannel
            setupMethodChannel(flutterEngine!!)
            
            // Execute Dart - Use DEFAULT entrypoint (main) since custom entrypoints
            // have issues in debug mode. main() checks for overlay mode internally.
            log("Executing default Dart entrypoint (main)")
            flutterEngine!!.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault()
            )
            
            FlutterEngineCache.getInstance().put(ENGINE_ID, flutterEngine)
        } else {
            log("Using cached FlutterEngine")
            setupMethodChannel(flutterEngine!!)
        }
    }
    
    private fun setupMethodChannel(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "closeApp" -> {
                        log("closeApp requested")
                        // Implementation: Go to home screen
                        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                            addCategory(Intent.CATEGORY_HOME)
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(homeIntent)
                        dismiss()
                        result.success(true)
                    }
                    "continueToApp" -> {
                        log("continueToApp requested")
                        dismiss()
                        result.success(true)
                    }
                    "getBlockedPackage" -> {
                        // We need to store this somewhere if we want to return it
                        result.success(currentPackageName)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private var currentPackageName: String? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        log("onStartCommand called")
        startForeground(NOTIFICATION_ID, createNotification())
        
        val packageName = intent?.getStringExtra(EXTRA_PACKAGE_NAME)
        if (packageName != null) {
            currentPackageName = packageName
            showOverlay(packageName)
        }
        
        return START_NOT_STICKY
    }

    private fun showOverlay(packageName: String) {
        if (containerView != null) {
            log("Overlay already showing")
            return
        }
        
        try {
            log("Creating beautiful Islamic-themed overlay")
            
            // Main container with gradient background
            val container = android.widget.FrameLayout(applicationContext).apply {
                // Create gradient background
                val gradientDrawable = android.graphics.drawable.GradientDrawable(
                    android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                    intArrayOf(
                        android.graphics.Color.parseColor("#0D7C66"), // Emerald top
                        android.graphics.Color.parseColor("#0A5347"), // Darker emerald
                        android.graphics.Color.parseColor("#0A1128")  // Navy bottom
                    )
                )
                background = gradientDrawable
                isClickable = true
                setOnClickListener {
                    log("Background tapped - dismissing overlay")
                    dismiss()
                }
            }
            
            // Main content scroll view
            val scrollView = android.widget.ScrollView(applicationContext)
            
            // Content layout
            val contentLayout = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                gravity = android.view.Gravity.CENTER
                setPadding(48, 80, 48, 80)
            }
            
            // Header icon (in circle)
            val headerIcon = android.widget.TextView(applicationContext).apply {
                text = "☪️"
                textSize = 32f
                gravity = android.view.Gravity.CENTER
                val size = (64 * resources.displayMetrics.density).toInt()
                val params = android.widget.LinearLayout.LayoutParams(size, size)
                params.setMargins(0, 0, 0, 16)
                layoutParams = params
                
                // Circular background
                val circle = android.graphics.drawable.GradientDrawable()
                circle.shape = android.graphics.drawable.GradientDrawable.OVAL
                circle.setColor(android.graphics.Color.parseColor("#33FFFFFF"))
                background = circle
            }
            contentLayout.addView(headerIcon)
            
            // App title
            val appTitle = android.widget.TextView(applicationContext).apply {
                text = "HESN - Your Spiritual Fortress"
                setTextColor(android.graphics.Color.parseColor("#E6FFFFFF"))
                textSize = 12f
                gravity = android.view.Gravity.CENTER
                letterSpacing = 0.1f
                setPadding(0, 0, 0, 48)
            }
            contentLayout.addView(appTitle)
            
            // Content type header
            val contentHeader = android.widget.TextView(applicationContext).apply {
                text = "☪️ QURAN - Al-Fatiha (1:1)"
                setTextColor(android.graphics.Color.WHITE)
                textSize = 18f
                gravity = android.view.Gravity.CENTER
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, 0, 0, 32)
            }
            contentLayout.addView(contentHeader)
            
            // Arabic text (large, RTL)
            val arabicText = android.widget.TextView(applicationContext).apply {
                text = "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"
                setTextColor(android.graphics.Color.WHITE)
                textSize = 36f
                gravity = android.view.Gravity.CENTER
                // RTL for Arabic
                textDirection = android.view.View.TEXT_DIRECTION_RTL
                typeface = android.graphics.Typeface.SERIF
                setPadding(32, 0, 32, 24)
                // Text shadow
                setShadowLayer(10f, 0f, 2f, android.graphics.Color.parseColor("#80000000"))
            }
            contentLayout.addView(arabicText)
            
            // Transliteration
            val transliteration = android.widget.TextView(applicationContext).apply {
                text = "Bismillah ir-Rahman ir-Rahim"
                setTextColor(android.graphics.Color.parseColor("#CCFFFFFF"))
                textSize = 16f
                gravity = android.view.Gravity.CENTER
                typeface = android.graphics.Typeface.create(android.graphics.Typeface.DEFAULT, android.graphics.Typeface.ITALIC)
                setPadding(48, 0, 48, 24)
            }
            contentLayout.addView(transliteration)
            
            // Translation (in card)
            val translationCard = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                setPadding(48, 40, 48, 40)
                val params = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                )
                params.setMargins(32, 0, 32, 32)
                layoutParams = params
                
                // Translucent card background
                val cardBg = android.graphics.drawable.GradientDrawable()
                cardBg.setColor(android.graphics.Color.parseColor("#33FFFFFF"))
                cardBg.cornerRadius = 32f
                cardBg.setStroke(2, android.graphics.Color.parseColor("#33FFFFFF"))
                background = cardBg
            }
            
            val translation = android.widget.TextView(applicationContext).apply {
                text = "\"In the name of Allah, the Most Gracious, the Most Merciful.\""
                setTextColor(android.graphics.Color.WHITE)
                textSize = 18f
                gravity = android.view.Gravity.CENTER
                lineHeight = (28 * resources.displayMetrics.density).toInt()
            }
            translationCard.addView(translation)
            contentLayout.addView(translationCard)
            
            // Badge
            val badge = android.widget.TextView(applicationContext).apply {
                text = "🌙 Morning Dhikr"
                setTextColor(android.graphics.Color.WHITE)
                textSize = 14f
                gravity = android.view.Gravity.CENTER
                setPadding(48, 20, 48, 20)
                val params = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                )
                params.setMargins(0, 0, 0, 48)
                layoutParams = params
                
                val badgeBg = android.graphics.drawable.GradientDrawable()
                badgeBg.setColor(android.graphics.Color.parseColor("#33FFFFFF"))
                badgeBg.cornerRadius = 100f
                badgeBg.setStroke(2, android.graphics.Color.parseColor("#33FFFFFF"))
                background = badgeBg
            }
            contentLayout.addView(badge)
            
            // Buttons container
            val buttonsContainer = android.widget.LinearLayout(applicationContext).apply {
                orientation = android.widget.LinearLayout.HORIZONTAL
                gravity = android.view.Gravity.CENTER
                val params = android.widget.LinearLayout.LayoutParams(
                    android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
                )
                params.setMargins(32, 32, 32, 0)
                layoutParams = params
            }
            
            // Close App button (emerald green)
            val closeButton = android.widget.Button(applicationContext).apply {
                text = "🏠 Close App"
                setTextColor(android.graphics.Color.WHITE)
                textSize = 16f
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, 40, 0, 40)
                isAllCaps = false
                
                val params = android.widget.LinearLayout.LayoutParams(
                    0,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                    1f
                )
                params.setMargins(0, 0, 12, 0)
                layoutParams = params
                
                val buttonBg = android.graphics.drawable.GradientDrawable()
                buttonBg.setColor(android.graphics.Color.parseColor("#10b981"))
                buttonBg.cornerRadius = 32f
                background = buttonBg
                stateListAnimator = null
                
                setOnClickListener {
                    log("Close App button clicked")
                    val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                        addCategory(Intent.CATEGORY_HOME)
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                    startActivity(homeIntent)
                    dismiss()
                }
            }
            buttonsContainer.addView(closeButton)
            
            // Continue button (gray)
            val continueButton = android.widget.Button(applicationContext).apply {
                text = "➡️ Continue"
                setTextColor(android.graphics.Color.WHITE)
                textSize = 16f
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, 40, 0, 40)
                isAllCaps = false
                
                val params = android.widget.LinearLayout.LayoutParams(
                    0,
                    android.widget.LinearLayout.LayoutParams.WRAP_CONTENT,
                    1f
                )
                params.setMargins(12, 0, 0, 0)
                layoutParams = params
                
                val buttonBg = android.graphics.drawable.GradientDrawable()
                buttonBg.setColor(android.graphics.Color.parseColor("#6B7280"))
                buttonBg.cornerRadius = 32f
                background = buttonBg
                stateListAnimator = null
                
                setOnClickListener {
                    log("Continue button clicked")
                    dismiss()
                }
            }
            buttonsContainer.addView(continueButton)
            
            contentLayout.addView(buttonsContainer)
            
            // Add content to scroll view
            scrollView.addView(contentLayout)
            container.addView(scrollView, android.widget.FrameLayout.LayoutParams(
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT,
                android.widget.FrameLayout.LayoutParams.MATCH_PARENT
            ))
            
            // Window parameters
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                else
                    WindowManager.LayoutParams.TYPE_PHONE,
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
                PixelFormat.TRANSLUCENT
            )
            
            containerView = container
            windowManager?.addView(container, params)
            log("✅ Added beautiful Islamic overlay")
            
            // Auto-dismiss after 60 seconds
            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                if (containerView != null) {
                    log("⚠️ Auto-dismiss after 60s")
                    dismiss()
                }
            }, 60000)
            
        } catch (e: Exception) {
            Log.e(TAG, "❌ Failed to add overlay: ${e.message}", e)
            stopSelf()
        }
    }
    
    // ... Notifications methods (createNotificationChannel, createNotification) ...
    // Re-implementing them here to be self-contained within the replacement
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Overlay Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows intervention overlay"
                setShowBadge(false)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Hisn Protection")
            .setContentText("Intervention active")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private fun dismiss() {
        log("dismiss() called internal")
        stopSelf()
    }

    override fun onDestroy() {
        log("onDestroy called")
        super.onDestroy()
        
        // Remove container view (which contains FlutterView + dismiss button)
        try {
            flutterView?.detachFromFlutterEngine()
            if (containerView != null) {
                windowManager?.removeView(containerView)
                containerView = null
                log("Container removed")
            } else if (flutterView != null) {
                windowManager?.removeView(flutterView)
                log("FlutterView removed (legacy)")
            }
            flutterView = null
        } catch (e: Exception) {
            Log.e(TAG, "Error removing view", e)
        }
        
        // We do NOT destroy the engine here if we want to cache it, 
        // but typically if the service dies properly we might want to clean up.
        // For now, let's keep it alive in cache for faster re-launch
    }
}
