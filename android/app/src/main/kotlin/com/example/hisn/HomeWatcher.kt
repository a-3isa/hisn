package com.example.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.util.Log

/**
 * HomeWatcher detects when the user presses the home button.
 * This allows us to properly dismiss overlays when the user leaves.
 */
class HomeWatcher(private val context: Context) {
    
    companion object {
        private const val TAG = "HomeWatcher"
    }
    
    private var receiver: InnerReceiver? = null
    private var listener: OnHomePressedListener? = null
    
    interface OnHomePressedListener {
        fun onHomePressed()
        fun onHomeLongPressed()
    }
    
    fun setOnHomePressedListener(listener: OnHomePressedListener) {
        this.listener = listener
    }
    
    fun startWatch() {
        if (receiver != null) {
            return
        }
        receiver = InnerReceiver()
        val filter = IntentFilter(Intent.ACTION_CLOSE_SYSTEM_DIALOGS)
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter)
        }
        Log.d(TAG, "HomeWatcher started")
    }
    
    fun stopWatch() {
        if (receiver != null) {
            try {
                context.unregisterReceiver(receiver)
            } catch (e: Exception) {
                Log.e(TAG, "Error unregistering receiver", e)
            }
            receiver = null
            Log.d(TAG, "HomeWatcher stopped")
        }
    }
    
    inner class InnerReceiver : BroadcastReceiver() {
        private val SYSTEM_DIALOG_REASON_KEY = "reason"
        private val SYSTEM_DIALOG_REASON_HOME_KEY = "homekey"
        private val SYSTEM_DIALOG_REASON_RECENT_APPS = "recentapps"
        
        override fun onReceive(context: Context, intent: Intent) {
            val action = intent.action
            if (action == Intent.ACTION_CLOSE_SYSTEM_DIALOGS) {
                val reason = intent.getStringExtra(SYSTEM_DIALOG_REASON_KEY)
                Log.d(TAG, "Received system dialog reason: $reason")
                
                when (reason) {
                    SYSTEM_DIALOG_REASON_HOME_KEY -> {
                        listener?.onHomePressed()
                    }
                    SYSTEM_DIALOG_REASON_RECENT_APPS -> {
                        listener?.onHomeLongPressed()
                    }
                }
            }
        }
    }
}
