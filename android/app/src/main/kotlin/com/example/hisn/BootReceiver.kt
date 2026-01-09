package com.example.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Boot receiver to restart the Hesn monitoring service after device reboot.
 */
class BootReceiver : BroadcastReceiver() {
    
    private val TAG = "HesnBootReceiver"
    
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == "android.intent.action.QUICKBOOT_POWERON") {
            Log.d(TAG, "Device booted, starting services...")
            
            // Start the foreground monitoring service
            val hesnIntent = Intent(context, HesnMonitorService::class.java)
            context.startForegroundService(hesnIntent)
            
            // Start the prayer scheduler service
            PrayerSchedulerService.start(context)
        }
    }
}
