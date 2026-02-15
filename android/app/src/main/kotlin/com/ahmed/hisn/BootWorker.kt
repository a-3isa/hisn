package com.ahmed.hisn

import android.content.Context
import android.util.Log
import androidx.work.Worker
import androidx.work.WorkerParameters

/**
 * Worker to handle boot-time initialization safely.
 * Replaces the old behavior of starting services directly from BootReceiver.
 */
class BootWorker(context: Context, workerParams: WorkerParameters) : Worker(context, workerParams) {

    companion object {
        private const val TAG = "BootWorker"
    }

    override fun doWork(): Result {
        Log.d(TAG, "BootWorker started. Scheduling prayer alarms...")
        
        // Schedule alarms
        schedulePrayerAlarms(applicationContext)
        
        // Re-establish heartbeat alarm chain after reboot
        ServiceRestartReceiver.scheduleHeartbeatAlarm(applicationContext)
        
        // T043: Attempt to restart HesnMonitorService and related services on failure.
        // On Android 12+/15+ this may fail from background; then MainActivity restarts when user opens app.
        val restarted = HesnMonitorService.checkAndRestartIfNeeded(applicationContext)
        if (!restarted) {
            val prefs = applicationContext.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean("service_needs_restart", true).apply()
            Log.d(TAG, "Service restart deferred - MainActivity will restart when user opens app")
        }
        
        Log.d(TAG, "BootWorker finished successfully.")
        return Result.success()
    }

    private fun schedulePrayerAlarms(context: Context) {
        try {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val prayerTimes = mapOf(
                "Fajr" to prefs.getLong(Constants.PrayerKeys.FAJR, 0L),
                "Dhuhr" to prefs.getLong(Constants.PrayerKeys.DHUHR, 0L),
                "Asr" to prefs.getLong(Constants.PrayerKeys.ASR, 0L),
                "Maghrib" to prefs.getLong(Constants.PrayerKeys.MAGHRIB, 0L),
                "Isha" to prefs.getLong(Constants.PrayerKeys.ISHA, 0L)
            )

            val now = System.currentTimeMillis()
            var scheduledCount = 0

            // We need a way to call the scheduling method. 
            // Since PrayerSchedulerService has it as private, we should ideally move it to a public helper.
            // But to avoid changing too many files at once, I will duplicate the simple scheduling logic here
            // OR - better - I will modify PrayerSchedulerService to have a public static helper method.
            
            // Let's rely on the helper method I will create in PrayerSchedulerService (refactoring next).
            PrayerSchedulerService.scheduleAlarms(context)
            
        } catch (e: Exception) {
            Log.e(TAG, "Error in BootWorker", e)
            return
        }
    }
}
