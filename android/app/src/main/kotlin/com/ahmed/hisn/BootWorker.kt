package com.ahmed.hisn

import android.content.Context
import android.util.Log
import androidx.work.Worker
import androidx.work.WorkerParameters

/**
 * Boot-time initialization that safely restores schedulers.
 */
class BootWorker(context: Context, workerParams: WorkerParameters) : Worker(context, workerParams) {

    companion object {
        private const val TAG = "BootWorker"
    }

    override fun doWork(): Result {
        return try {
            Log.d(TAG, "BootWorker started - restoring alarms and health checks")

            PrayerSchedulerService.scheduleAlarms(applicationContext)
            ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
            ServiceHealthWorker.schedulePeriodic(applicationContext)

            val restarted = HesnMonitorService.checkAndRestartIfNeeded(applicationContext)
            if (!restarted) {
                val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit().putBoolean("service_needs_restart", true).apply()
                Log.d(TAG, "Service restart deferred; app foreground launch will complete it")
            }

            Log.d(TAG, "BootWorker completed")
            Result.success()
        } catch (e: Exception) {
            Log.e(TAG, "BootWorker failed", e)
            Result.retry()
        }
    }
}
