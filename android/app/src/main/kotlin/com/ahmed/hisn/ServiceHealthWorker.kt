package com.ahmed.hisn

import android.content.Context
import android.util.Log
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/**
 * Fallback health checker that runs periodically when alarms/FCM are delayed.
 */
class ServiceHealthWorker(
    appContext: Context,
    workerParams: WorkerParameters
) : CoroutineWorker(appContext, workerParams) {

    companion object {
        private const val TAG = "ServiceHealthWorker"
        private const val UNIQUE_WORK_NAME = "service_health_periodic"
        private const val SCHEDULE_DEBOUNCE_MS = 60_000L
        private const val KEY_LAST_PERIODIC_ENQUEUE_MS = "service_health_worker_last_enqueue_ms"
        @Volatile private var lastScheduleAttemptAt = 0L

        fun schedulePeriodic(context: Context, force: Boolean = false) {
            if (!HesnMonitorService.shouldKeepRunning(context)) {
                cancelPeriodic(context)
                return
            }
            val now = System.currentTimeMillis()
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val lastPersistedAttemptAt = prefs.getLong(KEY_LAST_PERIODIC_ENQUEUE_MS, 0L)
            if (!force &&
                (now - lastScheduleAttemptAt < SCHEDULE_DEBOUNCE_MS ||
                    now - lastPersistedAttemptAt < SCHEDULE_DEBOUNCE_MS)
            ) {
                return
            }

            val constraints = Constraints.Builder()
                .setRequiredNetworkType(NetworkType.NOT_REQUIRED)
                .build()

            val request = PeriodicWorkRequestBuilder<ServiceHealthWorker>(15, TimeUnit.MINUTES)
                .setConstraints(constraints)
                .build()

            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                UNIQUE_WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                request
            )
            lastScheduleAttemptAt = now
            prefs.edit().putLong(KEY_LAST_PERIODIC_ENQUEUE_MS, now).apply()
        }

        fun cancelPeriodic(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(UNIQUE_WORK_NAME)
            lastScheduleAttemptAt = 0L
            context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_LAST_PERIODIC_ENQUEUE_MS)
                .apply()
        }
    }

    override suspend fun doWork(): Result {
        return try {
            if (!HesnMonitorService.shouldKeepRunning(applicationContext)) {
                val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("service_needs_restart", false)
                    .putBoolean("health_notification_showing", false)
                    .apply()
                cancelPeriodic(applicationContext)
                ServiceHealthAnalytics.record("worker", applicationContext, success = true)
                Log.d(TAG, "Worker skipped (monitoring disabled)")
                return Result.success()
            }

            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            val restarted = HesnMonitorService.checkAndRestartIfNeeded(applicationContext)

            val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            if (restarted) {
                prefs.edit()
                    .putBoolean("service_needs_restart", false)
                    .putBoolean("health_notification_showing", false)
                    .apply()
                ServiceHealthAnalytics.record("worker", applicationContext, success = true)
                Log.d(TAG, "Health worker confirmed service is running")
            } else {
                prefs.edit().putBoolean("service_needs_restart", true).apply()
                ServiceHealthAnalytics.record("worker", applicationContext, success = false)
                Log.w(TAG, "Health worker could not restart service from background")
            }

            Result.success()
        } catch (e: Exception) {
            ServiceHealthAnalytics.record("worker", applicationContext, success = false)
            Log.e(TAG, "Health worker failed", e)
            Result.retry()
        }
    }
}
