package com.ahmed.hisn

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.util.Log
import android.view.accessibility.AccessibilityEvent

class HesnAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "HesnAccessibilityService"
        
        @Volatile
        private var isSystemUIActive = false
        
        const val ACTION_SUPPRESS_OVERLAY = "com.ahmed.hisn.ACTION_SUPPRESS_OVERLAY"

        @Volatile
        private var lastNotificationTime = 0L
        private const val NOTIFICATION_SUPPRESSION_MS = 10000L // Increased to 10s

        /**
         * Checks if the overlay should be suppressed based on Accessibility state.
         * Suppress if:
         * 1. Notification shade/SystemUI is visible/active.
         * 2. A notification was recently received (within 10 seconds).
         * 3. The device is locked (lock screen/keyguard is active).
         */
        fun shouldSuppressOverlay(context: android.content.Context): Boolean {
            val now = System.currentTimeMillis()
            val recentlyNotified = (now - lastNotificationTime) < NOTIFICATION_SUPPRESSION_MS
            
            // Check Keyguard (Lock Screen)
            val km = context.getSystemService(android.content.Context.KEYGUARD_SERVICE) as? android.app.KeyguardManager
            val isLocked = km?.isKeyguardLocked == true
            
            if (isLocked) {
                Log.d(TAG, "Suppression active: Keyguard (Lock Screen) is active")
                return true
            }
            if (isSystemUIActive) {
                Log.d(TAG, "Suppression active: SystemUI (Shade/Notification bar) is active")
                return true
            }
            if (recentlyNotified) {
                Log.d(TAG, "Suppression active: Recent notification observed (${(now - lastNotificationTime) / 1000}s ago)")
                return true
            }
            return false
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED,
            AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED,
            AccessibilityEvent.TYPE_WINDOWS_CHANGED -> {
                val packageName = event.packageName?.toString() ?: ""
                
                if (packageName == "com.android.systemui") {
                    if (!isSystemUIActive) {
                        isSystemUIActive = true
                        applicationContext.sendBroadcast(Intent(ACTION_SUPPRESS_OVERLAY))
                        Log.d(TAG, "SystemUI interaction start broadcast")
                    }
                } else if (packageName.isNotEmpty() && packageName != "com.ahmed.hisn") {
                    // Broader set of apps usually means we are back in a normal context
                    if (isSystemUIActive) {
                        isSystemUIActive = false
                        Log.d(TAG, "SystemUI interaction ended - focus returned to $packageName")
                    }
                }
            }
            AccessibilityEvent.TYPE_NOTIFICATION_STATE_CHANGED -> {
                val packageName = event.packageName?.toString() ?: ""
                // Logic: If a blocked app sends a notification, we want to suppress the overlay for a bit
                // so the user can actually read/decide on the notification.
                lastNotificationTime = System.currentTimeMillis()
                Log.d(TAG, "Notification received from: $packageName")
            }
        }
    }

    override fun onInterrupt() {
        Log.d(TAG, "Accessibility Service Interrupted")
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        Log.d(TAG, "HesnAccessibilityService Connected")
    }
    
    override fun onUnbind(intent: Intent?): Boolean {
        isSystemUIActive = false
        return super.onUnbind(intent)
    }
}
