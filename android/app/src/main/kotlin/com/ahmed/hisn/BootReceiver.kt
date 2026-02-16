package com.ahmed.hisn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager

/**
 * Re-establishes background scheduling after reboot or app package replacement.
 */
class BootReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "HesnBootReceiver"
        private const val UNIQUE_BOOT_INIT_WORK = "boot_init_once"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action
        val supportedAction = action == Intent.ACTION_BOOT_COMPLETED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED

        if (!supportedAction) {
            return
        }

        Log.d(TAG, "Received $action - enqueueing boot init worker")

        val workRequest = OneTimeWorkRequestBuilder<BootWorker>().build()
        WorkManager.getInstance(context).enqueueUniqueWork(
            UNIQUE_BOOT_INIT_WORK,
            ExistingWorkPolicy.REPLACE,
            workRequest
        )
    }
}
