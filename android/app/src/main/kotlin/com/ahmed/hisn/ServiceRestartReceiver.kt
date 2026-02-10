package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * BroadcastReceiver responsible for "resurrecting" the HesnMonitorService
 * when triggered by the AlarmManager heartbeat.
 */
class ServiceRestartReceiver : BroadcastReceiver() {
    
    companion object {
        private const val TAG = "HesnRestartReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        Log.d(TAG, "Heartbeat alarm received - checking service health")
        
        try {
            // Check if service is actually running before attempting restart
            val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
            val isRunning = manager.getRunningServices(Int.MAX_VALUE).any { 
                it.service.className == HesnMonitorService::class.java.name 
            }
            
            if (!isRunning) {
                Log.w(TAG, "Service not running - attempting restart from heartbeat")
                HesnMonitorService.checkAndRestartIfNeeded(context)
            } else {
                Log.d(TAG, "Service is running - heartbeat OK")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error in heartbeat receiver", e)
            // Try to restart anyway as fallback
            try {
                val serviceIntent = Intent(context, HesnMonitorService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(serviceIntent)
                } else {
                    context.startService(serviceIntent)
                }
            } catch (e2: Exception) {
                Log.e(TAG, "Failed to restart service from alarm", e2)
            }
        }
    }
}
