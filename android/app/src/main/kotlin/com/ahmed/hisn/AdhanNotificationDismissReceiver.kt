package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class AdhanNotificationDismissReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        Log.d(TAG, "Adhan notification dismissed")
        val stopIntent = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_DISMISS
        }
        try {
            context.startService(stopIntent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to forward adhan dismiss to service", e)
        }
    }

    companion object {
        private const val TAG = "AdhanDismissReceiver"
    }
}
