package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Called when the user dismisses the content notification (e.g. swipes it away).
 * Advances content progress and records dismiss time so the next notification can be shown after the interval.
 */
class ContentNotificationDismissReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "ContentNotificationDismiss"
    }

    override fun onReceive(context: Context?, intent: Intent?) {
        if (context == null) return
        try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            prefs.edit()
                .putLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME, now)
                .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
                .apply()
            // Do NOT call getContentWithMetadata - content was already advanced when notification was scheduled
            Log.d(TAG, "Content notification dismissed (swipe)")
        } catch (e: Exception) {
            Log.e(TAG, "Error on content notification dismiss", e)
        }
    }
}
