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
        Log.d(TAG, "Heartbeat alarm received - attempting to resurrect service")
        
        try {
            val serviceIntent = Intent(context, HesnMonitorService::class.java)
            
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                // On Android 8+, must use startForegroundService
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to restart service from alarm", e)
        }
    }
}
