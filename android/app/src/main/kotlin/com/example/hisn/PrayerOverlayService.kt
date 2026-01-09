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
import android.widget.CheckBox
import androidx.core.app.NotificationCompat

class PrayerOverlayService : Service() {

    companion object {
        private const val TAG = "PrayerOverlayService"
        private const val CHANNEL_ID = "prayer_overlay_channel"
        private const val NOTIFICATION_ID = 3001
        
        fun show(context: Context, prayerName: String, prayerTime: Long) {
            val intent = Intent(context, PrayerOverlayService::class.java).apply {
                putExtra("prayer_name", prayerName)
                putExtra("prayer_time", prayerTime)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
        
        fun dismiss(context: Context) {
            context.stopService(Intent(context, PrayerOverlayService::class.java))
        }
    }

    private var windowManager: WindowManager? = null
    private var overlayView: android.view.View? = null
    private var prayerName: String = "Fajr"
    private var prayerTime: Long = 0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, createNotification())
        
        prayerName = intent?.getStringExtra("prayer_name") ?: "Fajr"
        prayerTime = intent?.getLongExtra("prayer_time", 0) ?: 0
        
        showOverlay()
        
        return START_NOT_STICKY
    }

    private fun showOverlay() {
        if (overlayView != null) return
        
        // Check if prayer already completed today
        val prefs = applicationContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val today = java.time.LocalDate.now().toString()
        val completionKey = "flutter.prayer_completed_${today}_${prayerName.lowercase()}"
        val isAlreadyCompleted = prefs.getBoolean(completionKey, false)
        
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
            // Prayer-specific gradient colors
            val colors = getPrayerColors(prayerName)
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    android.graphics.Color.parseColor(colors.first),
                    android.graphics.Color.parseColor(colors.second)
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
        
        // Prayer icon
        content.addView(android.widget.ImageView(applicationContext).apply {
            setImageResource(R.drawable.ic_overlay_moon) // Using moon icon for now
            layoutParams = android.widget.LinearLayout.LayoutParams(120, 120).apply {
                gravity = Gravity.CENTER
                bottomMargin = 24
                topMargin = 16
            }
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
        })
        
        // Prayer name in Arabic
        val arabicName = getPrayerArabicName(prayerName)
        content.addView(android.widget.TextView(applicationContext).apply {
            text = arabicName
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = 32f
            gravity = Gravity.CENTER
            textDirection = android.view.View.TEXT_DIRECTION_RTL
            typeface = android.graphics.Typeface.SERIF
            setPadding(24, 0, 24, 12)
        })
        
        // Prayer name in English
        content.addView(android.widget.TextView(applicationContext).apply {
            text = "$prayerName Prayer"
            setTextColor(android.graphics.Color.parseColor("#E0E0E0"))
            textSize = 24f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 24)
            typeface = android.graphics.Typeface.create(typeface, android.graphics.Typeface.BOLD)
        })
        
        // Prayer time
        val timeText = formatPrayerTime(prayerTime)
        content.addView(android.widget.TextView(applicationContext).apply {
            text = "Prayer time: $timeText"
            setTextColor(android.graphics.Color.parseColor("#B0B0B0"))
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 32)
        })
        
        // Separator line
        content.addView(android.view.View(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                2
            ).apply {
                setMargins(32, 0, 32, 24)
            }
            setBackgroundColor(android.graphics.Color.parseColor("#40FFFFFF"))
        })
        
        // Checkbox with label
        val checkboxContainer = android.widget.LinearLayout(applicationContext).apply {
            orientation = android.widget.LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(24, 16, 24, 16)
        }
        
        val checkbox = CheckBox(applicationContext).apply {
            isChecked = isAlreadyCompleted
            buttonTintList = android.content.res.ColorStateList.valueOf(
                android.graphics.Color.parseColor("#4CAF50")
            )
            scaleX = 1.3f
            scaleY = 1.3f
        }
        
        val checkboxLabel = android.widget.TextView(applicationContext).apply {
            text = "I prayed $prayerName"
            setTextColor(android.graphics.Color.parseColor("#F5F5F5"))
            textSize = 18f
            setPadding(16, 0, 0, 0)
        }
        
        checkboxContainer.addView(checkbox)
        checkboxContainer.addView(checkboxLabel)
        content.addView(checkboxContainer)
        
        // Checkbox change listener
        checkbox.setOnCheckedChangeListener { _, isChecked ->
            if (isChecked) {
                // Mark prayer as completed in SharedPreferences
                prefs.edit().putBoolean(completionKey, true).apply()
                
                // Also mark in the native key format
                val nativeKey = "prayer_completed_${today}_${prayerName.lowercase()}" 
                prefs.edit().putBoolean(nativeKey, true).apply()
                
                Log.d(TAG, "Prayer marked as completed: $prayerName")
                
                // Auto-dismiss after 1 second
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                    dismiss()
                }, 1000)
            } else {
                // Unmark if unchecked
                prefs.edit().putBoolean(completionKey, false).apply()
                prefs.edit().putBoolean("prayer_completed_${today}_${prayerName.lowercase()}", false).apply()
            }
        }
        
        // Spacer
        content.addView(android.widget.Space(applicationContext).apply {
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT, 24
            )
        })
        
        // Dismiss button
        content.addView(android.widget.Button(applicationContext).apply {
            text = "Dismiss"
            setTextColor(android.graphics.Color.parseColor("#E0F2F1"))
            textSize = 15f
            isAllCaps = false
            layoutParams = android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                120
            )
            
            val colors = getPrayerColors(prayerName)
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(android.graphics.Color.parseColor("${colors.first}CC")) 
                cornerRadius = 100f
                setStroke(2, android.graphics.Color.parseColor("#1AFFFFFF"))
            }
            
            setOnClickListener {
                dismiss()
            }
        })
        
        container.addView(content)
        
        // Window parameters
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            0,
            PixelFormat.TRANSLUCENT
        )
        
        overlayView = container
        windowManager?.addView(container, params)
        
        // Request focus after adding
        container.post {
            container.requestFocus()
        }
        
        Log.d(TAG, "Prayer overlay shown for: $prayerName")
    }

    private fun getPrayerColors(prayerName: String): Pair<String, String> {
        return when (prayerName.lowercase()) {
            "fajr" -> Pair("#1A237E", "#3949AB")      // Deep blue for dawn
            "dhuhr" -> Pair("#F57F17", "#FBC02D")     // Golden for noon
            "asr" -> Pair("#E65100", "#FF6F00")      // Orange for afternoon
            "maghrib" -> Pair("#4A148C", "#7B1FA2")  // Purple for sunset
            "isha" -> Pair("#0D47A1", "#1976D2")     // Dark blue for night
            else -> Pair("#004D40", "#26A69A")        // Default teal
        }
    }

    private fun getPrayerArabicName(prayerName: String): String {
        return when (prayerName.lowercase()) {
            "fajr" -> "الفجر"
            "dhuhr" -> "الظهر"
            "asr" -> "العصر"
            "maghrib" -> "المغرب"
            "isha" -> "العشاء"
            else -> "الصلاة"
        }
    }

    private fun formatPrayerTime(timeMillis: Long): String {
        if (timeMillis == 0L) return "Unknown"
        
        return try {
            val dateFormat = java.text.SimpleDateFormat("h:mm a", java.util.Locale.getDefault())
            dateFormat.format(java.util.Date(timeMillis))
        } catch (e: Exception) {
            "Unknown"
        }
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
                "Prayer Tracking",
                NotificationManager.IMPORTANCE_LOW
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Prayer Reminder")
            .setContentText("Time for $prayerName prayer")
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
