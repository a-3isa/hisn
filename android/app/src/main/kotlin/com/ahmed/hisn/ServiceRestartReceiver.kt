package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * Receiver to restart HesnMonitorService after task removal.
 * Triggered by alarm set in HesnMonitorService.onTaskRemoved()
 */
class ServiceRestartReceiver : BroadcastReceiver() {
    
    companion object {
        private const val TAG = "ServiceRestartReceiver"
    }
    
    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "Attempting to restart HesnMonitorService...")
        
        try {
            val serviceIntent = Intent(context, HesnMonitorService::class.java)
            
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                // Try to start as foreground service
                // This might still fail if app is in background, but worth trying
                try {
                    context.startForegroundService(serviceIntent)
                    Log.d(TAG, "Started service successfully")
                } catch (e: Exception) {
                    Log.w(TAG, "Could not start foreground service from receiver", e)
                    // Set flag for MainActivity
                    val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().putBoolean("service_needs_restart", true).apply()
                }
            } else {
                context.startService(serviceIntent)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error restarting service", e)
        }
    }
}
