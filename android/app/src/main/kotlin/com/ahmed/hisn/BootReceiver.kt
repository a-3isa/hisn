package com.ahmed.hisn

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
            Log.d(TAG, "Device booted, scheduling BootWorker...")
            
            // Safe boot: Use WorkManager to schedule initialization
            // This avoids "Background start not allowed" exceptions on Android 12+ and 15+
            val workRequest = androidx.work.OneTimeWorkRequest.Builder(BootWorker::class.java).build()
            androidx.work.WorkManager.getInstance(context).enqueue(workRequest)
            
            // Note: HesnMonitorService (foreground service) is NOT started here immediately.
            // It requires a visible UI or user interaction to start on Android 15+.
            // It will be started when the user next opens the app.
        }
    }
}
