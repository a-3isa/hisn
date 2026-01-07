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
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.app.NotificationCompat

class OverlayService : Service() {

    companion object {
        private const val TAG = "OverlayService"
        private const val CHANNEL_ID = "overlay_channel"
        private const val NOTIFICATION_ID = 2001
        
        fun show(context: Context, packageName: String) {
            val intent = Intent(context, OverlayService::class.java).apply {
                putExtra("package_name", packageName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
        
        fun dismiss(context: Context) {
            context.stopService(Intent(context, OverlayService::class.java))
        }
    }

    private var windowManager: WindowManager? = null
    private var overlayView: android.view.View? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, createNotification())
        
        val packageName = intent?.getStringExtra("package_name")
        if (packageName != null) {
            showOverlay()
        }
        
        return START_NOT_STICKY
    }

    private fun showOverlay() {
        if (overlayView != null) return
        
        // Simple container with back button handling
        val container = object : android.widget.FrameLayout(applicationContext) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
                    Log.d(TAG, "Back button pressed - dismissing")
                    dismiss()
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            // Gradient background
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    android.graphics.Color.parseColor("#004D40"),
                    android.graphics.Color.parseColor("#26A69A")
                )
            )
            
            isFocusable = true
            isFocusableInTouchMode = true
        }
        
        // Content layout
        val content = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(48, 48, 48, 48)
        }
        
        // Icon
        content.addView(android.widget.TextView(applicationContext).apply {
            text = "☾"
            textSize = 24f
            gravity = Gravity.CENTER
            setTextColor(android.graphics.Color.parseColor("#4DE0F2F1"))
            setPadding(0, 48, 0, 48)
        })
        
        // Get content from storage
        val contentData = getContentFromStorage()
        val arabicText = contentData.first
        val referenceText = contentData.second
        
        // Arabic text (from stored content)
        content.addView(android.widget.TextView(applicationContext).apply {
            text = arabicText
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = 28f
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(16, 0, 16, 16)
        })
        
        // Reference text (category/source)
        content.addView(android.widget.TextView(applicationContext).apply {
            text = referenceText
            setTextColor(android.graphics.Color.parseColor("#80FFFFFF"))
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(0, 8, 0, 48)
        })
        
        // Close button
        content.addView(android.widget.Button(applicationContext).apply {
            text = "Close and return to calm"
            setTextColor(android.graphics.Color.parseColor("#E0F2F1"))
            textSize = 16f
            isAllCaps = false
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                150
            )
            
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor("#CC004D40"))
                cornerRadius = 100f
                setStroke(2, android.graphics.Color.parseColor("#1AFFFFFF"))
            }
            
            setOnClickListener {
                val homeIntent = Intent(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_HOME)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
                startActivity(homeIntent)
                dismiss()
            }
        })
        
        // Spacer
        content.addView(android.widget.Space(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, 32
            )
        })
        
        // Continue button
        content.addView(android.widget.TextView(applicationContext).apply {
            text = "Continue anyway"
            setTextColor(android.graphics.Color.parseColor("#66FFFFFF"))
            textSize = 14f
            gravity = Gravity.CENTER
            isClickable = true
            setPadding(32, 16, 32, 16)
            setOnClickListener { dismiss() }
        })
        
        container.addView(content)
        
        // Window parameters - SIMPLE and CORRECT
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            0, // No special flags - just let it work normally
            PixelFormat.TRANSLUCENT
        )
        
        overlayView = container
        windowManager?.addView(container, params)
        
        // Request focus after adding
        container.post {
            container.requestFocus()
        }
        
        Log.d(TAG, "Overlay shown")
    }

    /**
     * Read content from Flutter's SharedPreferences (scheduled_content).
     * Returns Pair(arabicText, reference)
     */
    private fun getContentFromStorage(): Pair<String, String> {
        try {
            // Flutter SharedPreferences are stored with "flutter." prefix
            val prefs = applicationContext.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            
            // Read the scheduled content JSON
            val contentJson = prefs.getString("flutter.scheduled_content", null)
            Log.d(TAG, "Scheduled content: $contentJson")
            
            if (contentJson != null) {
                // Parse JSON manually (simple approach without external library)
                val arabicMatch = Regex("\"arabic\"\\s*:\\s*\"([^\"]+)\"").find(contentJson)
                val referenceMatch = Regex("\"reference\"\\s*:\\s*\"([^\"]+)\"").find(contentJson)
                
                val arabic = arabicMatch?.groupValues?.get(1) ?: "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ"
                val reference = referenceMatch?.groupValues?.get(1) ?: "Fallback"
                
                // Increment content index for next time
                val currentIndex = prefs.getLong("flutter.content_index", 0L)
                prefs.edit().putLong("flutter.content_index", currentIndex + 1).apply()
                Log.d(TAG, "Content index incremented: $currentIndex -> ${currentIndex + 1}")
                
                return Pair(arabic, reference)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error reading content from storage", e)
        }
        
        // Fallback content
        return Pair("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ", "In the name of Allah")
    }

    private fun dismiss() {
        try {
            if (overlayView != null) {
                windowManager?.removeView(overlayView)
                overlayView = null
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error removing overlay", e)
        }
        stopSelf()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Overlay Service",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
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

    override fun onDestroy() {
        super.onDestroy()
        try {
            if (overlayView != null) {
                windowManager?.removeView(overlayView)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in cleanup", e)
        }
    }
}