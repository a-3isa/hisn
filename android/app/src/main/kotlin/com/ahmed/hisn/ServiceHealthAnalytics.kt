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
    private const val KEY_CONSECUTIVE_FAILURES = "service_health_consecutive_failures"
    private const val KEY_FIRST_CONSECUTIVE_FAILURE_MS = "service_health_first_consecutive_failure_ms"
    private const val KEY_LAST_REVIVE_SIGNAL_MS = "service_health_last_revive_signal_ms"
    private const val APP_FAILURE_THRESHOLD = 3
    private const val APP_FAILURE_WINDOW_SECONDS = 5 * 60
    private const val REVIVE_SIGNAL_COOLDOWN_MS = 5 * 60 * 1000L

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
            editor.putInt(KEY_CONSECUTIVE_FAILURES, 0)
            editor.putLong(KEY_FIRST_CONSECUTIVE_FAILURE_MS, 0L)
        } else {
            editor.putLong(KEY_LAST_FAILURE_MS, now)
            val previousCount = prefs.getInt(KEY_CONSECUTIVE_FAILURES, 0)
            val nextCount = previousCount + 1
            val firstFailureMs = prefs.getLong(KEY_FIRST_CONSECUTIVE_FAILURE_MS, 0L)
            val effectiveFirstFailureMs = if (firstFailureMs <= 0L || nextCount == 1) now else firstFailureMs
            editor.putInt(KEY_CONSECUTIVE_FAILURES, nextCount)
            editor.putLong(KEY_FIRST_CONSECUTIVE_FAILURE_MS, effectiveFirstFailureMs)
            maybeEmitReviveSignal(
                context = context,
                consecutiveFailures = nextCount,
                firstFailureMs = effectiveFirstFailureMs,
                source = source,
                now = now
            )
        }
        editor.apply()
    }

    private fun maybeEmitReviveSignal(
        context: Context,
        consecutiveFailures: Int,
        firstFailureMs: Long,
        source: String,
        now: Long
    ) {
        if (consecutiveFailures < APP_FAILURE_THRESHOLD || firstFailureMs <= 0L) {
            return
        }

        val elapsedSeconds = ((now - firstFailureMs) / 1000L).toInt()
        if (elapsedSeconds > APP_FAILURE_WINDOW_SECONDS) {
            // Window exceeded: reset to current failure as the new sequence root.
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putInt(KEY_CONSECUTIVE_FAILURES, 1)
                .putLong(KEY_FIRST_CONSECUTIVE_FAILURE_MS, now)
                .apply()
            return
        }

        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val lastSignalMs = prefs.getLong(KEY_LAST_REVIVE_SIGNAL_MS, 0L)
        if (lastSignalMs > 0L && now - lastSignalMs < REVIVE_SIGNAL_COOLDOWN_MS) {
            return
        }

        prefs.edit().putLong(KEY_LAST_REVIVE_SIGNAL_MS, now).apply()
        ReviveSignalReporter.reportAppFailureThreshold(
            context = context,
            consecutiveFailures = consecutiveFailures,
            failureWindowSeconds = elapsedSeconds.coerceAtLeast(1),
            source = source
        )
    }

    private fun increment(
        editor: android.content.SharedPreferences.Editor,
        prefs: android.content.SharedPreferences,
        key: String
    ) {
        editor.putInt(key, prefs.getInt(key, 0) + 1)
    }
}
