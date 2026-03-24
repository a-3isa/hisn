package com.ahmed.hisn

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import org.json.JSONArray
import java.util.concurrent.TimeUnit

/**
 * Lightweight reminder pipeline used when monitor service is disabled
 * (no blocked apps configured).
 */
class ContentReminderWorker(
    appContext: Context,
    workerParams: WorkerParameters
) : CoroutineWorker(appContext, workerParams) {

    companion object {
        private const val TAG = "ContentReminderWorker"
        private const val UNIQUE_WORK_NAME = "content_reminder_periodic"
        private const val SCHEDULE_DEBOUNCE_MS = 60_000L
        private const val KEY_LAST_PERIODIC_ENQUEUE_MS = "content_reminder_last_enqueue_ms"
        @Volatile private var lastScheduleAttemptAt = 0L

        fun schedulePeriodic(context: Context, force: Boolean = false) {
            if (!shouldRunStandalone(context)) {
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

            val request = PeriodicWorkRequestBuilder<ContentReminderWorker>(15, TimeUnit.MINUTES)
                .setConstraints(constraints)
                .build()

            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                UNIQUE_WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                request
            )
            lastScheduleAttemptAt = now
            prefs.edit().putLong(KEY_LAST_PERIODIC_ENQUEUE_MS, now).apply()
            Log.d(TAG, "Scheduled standalone content reminder worker")
        }

        fun cancelPeriodic(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(UNIQUE_WORK_NAME)
            lastScheduleAttemptAt = 0L
            context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_LAST_PERIODIC_ENQUEUE_MS)
                .apply()
        }

        /**
         * Returns true when this worker should show content notifications.
         * Now also returns true as a safety-net when HesnMonitorService SHOULD
         * be running (blocked apps configured) but ISN'T — so content
         * notifications keep flowing even when the OS kills the service.
         */
        private fun shouldRunStandalone(context: Context): Boolean {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val intervalMinutes = readIntPrefCompat(
                prefs,
                Constants.PrefKeys.CONTENT_NOTIFICATION_INTERVAL_MINUTES,
                0
            )
            val onboardingComplete = prefs.getBoolean(Constants.PrefKeys.ONBOARDING_COMPLETE, false)
            val remindersEnabled = onboardingComplete && intervalMinutes > 0
            if (!remindersEnabled) return false

            // Always run as a safety net — even when blocked apps exist.
            // If HesnMonitorService is alive its own loop handles notifications;
            // this worker becomes a harmless no-op because
            // shouldShowContentNotification will return false (cooldowns).
            return true
        }

        private fun readIntPrefCompat(
            prefs: android.content.SharedPreferences,
            key: String,
            defaultValue: Int
        ): Int {
            return try {
                prefs.getInt(key, defaultValue)
            } catch (_: ClassCastException) {
                prefs.getLong(key, defaultValue.toLong()).toInt()
            }
        }

        /** True when user has configured at least one blocked app (same JSON key as HesnMonitorService). */
        private fun hasBlockedAppsConfigured(prefs: android.content.SharedPreferences): Boolean {
            val json = prefs.getString(Constants.PrefKeys.BLOCKED_APPS_LIST, "[]") ?: "[]"
            return try {
                JSONArray(json).length() > 0
            } catch (_: Exception) {
                false
            }
        }

        private fun ensureContentNotificationChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    HesnMonitorService.CONTENT_NOTIFICATION_CHANNEL_ID,
                    "Content reminder",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description =
                        "Verse or dhikr reminders; plays your default notification sound (adjust in system settings)"
                    enableLights(false)
                    enableVibration(false)
                }
                context.getSystemService(NotificationManager::class.java)
                    .createNotificationChannel(channel)
            }
        }

        private fun shouldShowContentNotification(
            context: Context,
            prefs: android.content.SharedPreferences,
            now: Long
        ): Boolean {
            val intervalMinutes = readIntPrefCompat(
                prefs,
                Constants.PrefKeys.CONTENT_NOTIFICATION_INTERVAL_MINUTES,
                0
            )
            if (intervalMinutes <= 0) {
                return false
            }
            if (!prefs.getBoolean(Constants.PrefKeys.ONBOARDING_COMPLETE, false)) {
                return false
            }

            val intervalMs = intervalMinutes * 60 * 1000L
            val overlayIntervalMinutes = readIntPrefCompat(
                prefs,
                Constants.PrefKeys.INTERRUPTION_INTERVAL_MINUTES,
                0
            )
            val crossTypeMinutes = when {
                overlayIntervalMinutes <= 0 || intervalMinutes <= 0 -> 0
                else -> minOf(overlayIntervalMinutes, intervalMinutes)
            }
            if (crossTypeMinutes > 0) {
                val crossTypeCooldownMs = crossTypeMinutes * 60 * 1000L
                val lastOverlayShown = prefs.getLong(Constants.PrefKeys.LAST_OVERLAY_SHOWN_TIME, 0L)
                if (lastOverlayShown > 0L && now - lastOverlayShown < crossTypeCooldownMs) {
                    return false
                }
            }

            // Parity with HesnMonitorService: no passive reminder while user is in / recently used a blocked app.
            if (hasBlockedAppsConfigured(prefs)) {
                val lastBlockedOpen = prefs.getLong(Constants.PrefKeys.LAST_BLOCKED_APP_OPEN_TIME, 0L)
                if (lastBlockedOpen > 0L && now - lastBlockedOpen < intervalMs) {
                    return false
                }
            }

            val lastDismiss = prefs.getLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME, 0L)
            if (lastDismiss == 0L) {
                // First run waits one full interval before showing a reminder.
                prefs.edit()
                    .putLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_DISMISS_TIME, now)
                    .apply()
                return false
            }

            val showing = prefs.getBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
            if (showing) {
                var isStale = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    try {
                        val nm = context.getSystemService(NotificationManager::class.java)
                        val isActive = nm.activeNotifications.any {
                            it.id == HesnMonitorService.CONTENT_NOTIFICATION_ID
                        }
                        if (!isActive) {
                            val shownAt = prefs.getLong(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWN_AT, 0L)
                            if (shownAt > 0L && now - shownAt > 60_000L) {
                                isStale = true
                            }
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "Failed checking active content notification", e)
                    }
                }
                if (isStale) {
                    prefs.edit()
                        .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false)
                        .apply()
                } else {
                    return false
                }
            }

            val lastShown = prefs.getLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_SHOW_TIME, 0L)
            if (now - lastShown < intervalMs) {
                return false
            }

            if (now - lastDismiss < intervalMs) {
                return false
            }

            return true
        }

        private fun maybeShowContentNotification(context: Context): Boolean {
            val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            if (!shouldShowContentNotification(context, prefs, now)) {
                return false
            }

            return try {
                ensureContentNotificationChannel(context)

                val eventId = ContentProgressCoordinator.newEventId(
                    ContentProgressCoordinator.CHANNEL_NOTIFICATION_POSTED
                )
                val content = ContentManager.getContentWithMetadata(context)
                val sessionId = StatsRecorder.newNotificationSessionId()

                val deleteIntent = Intent(context, ContentNotificationDismissReceiver::class.java).apply {
                    putExtra("sessionId", sessionId)
                    putExtra("contentType", content.contentType)
                    if (content.contentType == "quran") {
                        putExtra("surahId", content.surahId)
                        putExtra("ayahNum", content.lastAyahNum.takeIf { it > 0 } ?: content.ayahNum)
                    } else {
                        putExtra("adhkarId", content.adhkarId)
                        putExtra("categoryName", content.categoryName)
                    }
                }
                val deletePending = PendingIntent.getBroadcast(
                    context,
                    HesnMonitorService.CONTENT_NOTIFICATION_ID,
                    deleteIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val openIntent = Intent(context, MainActivity::class.java).apply {
                    action = HesnMonitorService.ACTION_CONTENT_NOTIFICATION_TAPPED
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    putExtra("sessionId", sessionId)
                    putExtra("contentType", content.contentType)
                    if (content.contentType == "quran") {
                        putExtra("surahId", content.surahId)
                        putExtra("ayahNum", content.lastAyahNum.takeIf { it > 0 } ?: content.ayahNum)
                    } else {
                        putExtra("adhkarId", content.adhkarId)
                        putExtra("categoryName", content.categoryName)
                    }
                }
                val contentPending = PendingIntent.getActivity(
                    context,
                    HesnMonitorService.CONTENT_NOTIFICATION_ID,
                    openIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                val localizedContext = ContentManager.getLocalizedContext(context)
                val title = if (content.contentType == "quran") {
                    localizedContext.getString(R.string.quran_kareem)
                } else {
                    localizedContext.getString(R.string.hisn_ul_muslim)
                }
                val sanitizedText = if (content.contentType == "quran") {
                    content.arabicText
                } else {
                    content.arabicText.replace("(", "").replace(")", "")
                }

                val notification = NotificationCompat.Builder(
                    context,
                    HesnMonitorService.CONTENT_NOTIFICATION_CHANNEL_ID
                )
                    .setSmallIcon(R.drawable.ic_notification_shield)
                    .setContentTitle(title)
                    .setContentText(sanitizedText)
                    .setStyle(
                        NotificationCompat.BigTextStyle()
                            .bigText(sanitizedText)
                            .setSummaryText(content.reference)
                    )
                    .setContentIntent(contentPending)
                    .setDeleteIntent(deletePending)
                    .setAutoCancel(true)
                    .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                    .setDefaults(NotificationCompat.DEFAULT_SOUND)
                    .build()

                val persisted = prefs.edit()
                    .putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, true)
                    .putLong(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWN_AT, now)
                    .putLong(Constants.PrefKeys.LAST_CONTENT_NOTIFICATION_SHOW_TIME, now)
                    .putString(Constants.PrefKeys.CONTENT_NOTIFICATION_SESSION_ID, sessionId)
                    .commit()
                if (!persisted) {
                    Log.e(TAG, "Failed to persist reminder notification state before notify()")
                    return false
                }

                try {
                    context.getSystemService(NotificationManager::class.java)
                        .notify(HesnMonitorService.CONTENT_NOTIFICATION_ID, notification)
                } catch (notifyError: Exception) {
                    prefs.edit().putBoolean(Constants.PrefKeys.CONTENT_NOTIFICATION_SHOWING, false).apply()
                    throw notifyError
                }

                ContentProgressCoordinator.consumeProvidedContent(
                    context = context,
                    channel = ContentProgressCoordinator.CHANNEL_NOTIFICATION_POSTED,
                    eventId = eventId,
                    content = content
                )
                StatsRecorder.recordNotificationShown(
                    context = context,
                    sessionId = sessionId,
                    contentType = content.contentType,
                    surahId = content.surahId.takeIf { it > 0 },
                    ayahNum = content.ayahNum.takeIf { it > 0 },
                    endSurahId = content.lastSurahId.takeIf { it > 0 } ?: content.surahId.takeIf { it > 0 },
                    endAyahNum = (content.lastAyahNum.takeIf { it > 0 } ?: content.ayahNum).takeIf { it > 0 },
                    categoryName = content.categoryName,
                    adhkarId = content.adhkarId.takeIf { it > 0 }
                )

                // Refill Check: if scheduled content is now empty, set flag so Flutter refills on next open.
                try {
                    val scheduled = prefs.getString(Constants.PrefKeys.SCHEDULED_CONTENT, null)
                    if (scheduled.isNullOrEmpty()) {
                        prefs.edit().putBoolean(HesnMonitorService.KEY_CONTENT_NEEDS_REFILL, true).apply()
                        Log.d(TAG, "Scheduled content empty after worker notification - set KEY_CONTENT_NEEDS_REFILL=true")
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Error checking refill status after worker notification", e)
                }

                Log.d(TAG, "Standalone content reminder shown (${content.contentType})")
                true
            } catch (e: Exception) {
                Log.e(TAG, "Error showing standalone content reminder", e)
                false
            }
        }
    }

    override suspend fun doWork(): Result {
        return try {
            if (!shouldRunStandalone(applicationContext)) {
                cancelPeriodic(applicationContext)
                return Result.success()
            }

            // Safety-net: if monitor service should be running but isn't,
            // try to restart it from this foreground (WorkManager) context.
            if (HesnMonitorService.shouldKeepRunning(applicationContext)) {
                try {
                    HesnMonitorService.checkAndRestartIfNeeded(applicationContext)
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to restart monitor service from worker", e)
                }
            }

            maybeShowContentNotification(applicationContext)
            Result.success()
        } catch (e: Exception) {
            Log.e(TAG, "Content reminder worker failed", e)
            Result.retry()
        }
    }
}
