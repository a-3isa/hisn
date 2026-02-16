package com.ahmed.hisn

import android.content.Context

/**
 * Lightweight persistence for service-health telemetry in SharedPreferences.
 */
object ServiceHealthAnalytics {
    private const val KEY_LAST_HEARTBEAT_MS = "service_health_last_heartbeat_ms"
    private const val KEY_LAST_WORKER_MS = "service_health_last_worker_ms"
    private const val KEY_LAST_FCM_MS = "service_health_last_fcm_ms"
    private const val KEY_LAST_SUCCESS_MS = "service_health_last_success_ms"
    private const val KEY_LAST_FAILURE_MS = "service_health_last_failure_ms"
    private const val KEY_LAST_SOURCE = "service_health_last_source"
    private const val KEY_HEARTBEAT_SUCCESS_COUNT = "service_health_heartbeat_success_count"
    private const val KEY_HEARTBEAT_FAILURE_COUNT = "service_health_heartbeat_failure_count"
    private const val KEY_WORKER_SUCCESS_COUNT = "service_health_worker_success_count"
    private const val KEY_WORKER_FAILURE_COUNT = "service_health_worker_failure_count"
    private const val KEY_FCM_SUCCESS_COUNT = "service_health_fcm_success_count"
    private const val KEY_FCM_FAILURE_COUNT = "service_health_fcm_failure_count"

    fun record(source: String, context: Context, success: Boolean) {
        val now = System.currentTimeMillis()
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val editor = prefs.edit()

        when (source) {
            "heartbeat" -> {
                editor.putLong(KEY_LAST_HEARTBEAT_MS, now)
                increment(editor, prefs, if (success) KEY_HEARTBEAT_SUCCESS_COUNT else KEY_HEARTBEAT_FAILURE_COUNT)
            }
            "worker" -> {
                editor.putLong(KEY_LAST_WORKER_MS, now)
                increment(editor, prefs, if (success) KEY_WORKER_SUCCESS_COUNT else KEY_WORKER_FAILURE_COUNT)
            }
            "fcm" -> {
                editor.putLong(KEY_LAST_FCM_MS, now)
                increment(editor, prefs, if (success) KEY_FCM_SUCCESS_COUNT else KEY_FCM_FAILURE_COUNT)
            }
        }

        editor.putString(KEY_LAST_SOURCE, source)
        if (success) {
            editor.putLong(KEY_LAST_SUCCESS_MS, now)
        } else {
            editor.putLong(KEY_LAST_FAILURE_MS, now)
        }
        editor.apply()
    }

    private fun increment(
        editor: android.content.SharedPreferences.Editor,
        prefs: android.content.SharedPreferences,
        key: String
    ) {
        editor.putInt(key, prefs.getInt(key, 0) + 1)
    }
}
