package com.ahmed.hisn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.res.AssetFileDescriptor
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat

class AdhanService : Service() {

    companion object {
        private const val TAG = "AdhanService"
        private const val CHANNEL_ID = "adhan_channel"
        private const val NOTIFICATION_ID = 4001
        
        const val ACTION_STOP = "com.ahmed.hisn.ACTION_STOP_ADHAN"
        const val ACTION_DISMISS = "com.ahmed.hisn.ACTION_DISMISS_NOTIFICATION"
        const val EXTRA_PRAYER_NAME = "prayer_name"

        fun start(context: Context, prayerName: String) {
            val intent = Intent(context, AdhanService::class.java).apply {
                putExtra(EXTRA_PRAYER_NAME, prayerName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try {
                    context.startForegroundService(intent)
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to start foreground AdhanService", e)
                    try {
                        context.startService(intent)
                    } catch (e2: Exception) {
                        Log.e(TAG, "Failed to start AdhanService (fallback)", e2)
                    }
                }
            } else {
                context.startService(intent)
            }
        }
    }

    private var mediaPlayer: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private var prayerName: String = "Prayer"
    private lateinit var audioManager: AudioManager
    private var audioFocusRequest: AudioFocusRequest? = null
    
    // Focus listener
    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                Log.d(TAG, "Audio focus lost, stopping playback")
                stopAudio()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                Log.d(TAG, "Audio focus lost (transient), pausing playback")
                if (mediaPlayer?.isPlaying == true) {
                    mediaPlayer?.pause()
                    // Request focus again after a delay
                    handler.postDelayed({
                        if (requestAudioFocus()) {
                            mediaPlayer?.start()
                        }
                    }, 500)
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                Log.d(TAG, "Audio focus lost (can duck), reducing volume")
                // For prayer time, we don't duck - we pause and retry
                if (mediaPlayer?.isPlaying == true) {
                    mediaPlayer?.pause()
                    handler.postDelayed({
                        if (requestAudioFocus()) {
                            mediaPlayer?.setVolume(1.0f, 1.0f)
                            mediaPlayer?.start()
                        }
                    }, 500)
                }
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                Log.d(TAG, "Audio focus gained, resuming playback")
                if (mediaPlayer != null && !mediaPlayer!!.isPlaying) {
                    try {
                        mediaPlayer?.setVolume(1.0f, 1.0f)
                        mediaPlayer?.start()
                    } catch (e: Exception) {
                        Log.e(TAG, "Error resuming playback after focus gain", e)
                        retryPlayback()
                    }
                }
            }
        }
    }

    private val stopAudioRunnable = Runnable {
        Log.d(TAG, "Audio timeout reached, stopping audio but keeping notification")
        stopAudio()
        updateNotificationToPersistent()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private var wakeLock: android.os.PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        
        // Acquire WakeLock to ensure CPU runs during setup
        val powerManager = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        wakeLock = powerManager.newWakeLock(
            android.os.PowerManager.PARTIAL_WAKE_LOCK,
            "Hisn:AdhanServiceWakeLock"
        )
        wakeLock?.acquire(20 * 1000L) // 20s timeout safety
        
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.d(TAG, "onStartCommand called with action: ${intent?.action}")
        
        if (intent != null) {
            when (intent.action) {
                ACTION_DISMISS -> {
                    Log.d(TAG, "Received dismiss action")
                    stopAudio()
                    stopForeground(true)
                    stopSelf()
                    return START_NOT_STICKY
                }
                else -> {
                    val name = intent.getStringExtra(EXTRA_PRAYER_NAME)
                    if (name != null) {
                        prayerName = name
                        Log.d(TAG, "Extracted prayerName: $prayerName")
                    } else {
                        Log.w(TAG, "No EXTRA_PRAYER_NAME found in intent")
                    }
                }
            }
        } else {
             Log.d(TAG, "onStartCommand with null intent")
        }

        // CRITICAL: Must call startForeground IMMEDIATELY
        val notification = createNotification(isPlaying = true)
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIFICATION_ID, notification, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
             Log.e(TAG, "Error starting actions foreground service", e)
             // If we can't start foreground, we can't play reliable audio or keep service alive.
             stopSelf()
             return START_NOT_STICKY
        }

        if (intent != null && intent.action != ACTION_DISMISS) {
            Log.d(TAG, "Starting Adhan for $prayerName")
            
            // Health check: Ensure HesnMonitorService is running (critical for overlay functionality)
            checkAndRestartMonitorService()
            
            val prefs = getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
            val muted = prefs.getBoolean(Constants.PrefKeys.ADHAN_MUTED, false)
            val vibrate = prefs.getBoolean(Constants.PrefKeys.ADHAN_VIBRATE, false)
            
            if (vibrate) {
                triggerAdhanVibration()
            }
            
            if (muted) {
                Log.d(TAG, "Adhan muted - showing notification only")
                handler.postDelayed({
                    updateNotificationToPersistent()
                }, 1500)
            } else {
                // Add small delay to ensure service is fully initialized
                // This helps on some phones where immediate playback fails
                handler.postDelayed({
                    playAdhan()
                }, 200)
            }
        }

        return START_NOT_STICKY
    }

    private fun playAdhan() {
        // Stop any existing playback first
        stopAudio()
        
        // Check volume before playing
        val currentVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
        val maxVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
        Log.d(TAG, "Current Alarm Volume: $currentVolume / $maxVolume")

        if (currentVolume == 0) {
            Log.w(TAG, "Alarm volume is 0! Adhan might not be heard.")
            // Try to use MUSIC stream as fallback if alarm is muted
            // This helps on phones where alarm volume is separate and might be muted
        }

        // Request audio focus with higher priority for alarms
        val focusGranted = requestAudioFocus()
        if (!focusGranted) {
            Log.w(TAG, "Audio focus denied, but attempting playback anyway (Prayer Priority)")
            // Continue anyway - prayer time audio should play even without focus
        }

        try {
            if (mediaPlayer?.isPlaying == true) {
                Log.d(TAG, "MediaPlayer already playing, stopping first")
                stopAudio()
            }

            mediaPlayer = MediaPlayer().apply {
                // Use ALARM usage for prayer time audio - this ensures it plays even in DND mode
                // and respects alarm volume settings
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .setUsage(AudioAttributes.USAGE_ALARM) // Changed from USAGE_MEDIA
                        .setFlags(AudioAttributes.FLAG_AUDIBILITY_ENFORCED) // Enforce playback
                        .build()
                )
                
                val assetManager = applicationContext.assets
                var afd: AssetFileDescriptor? = null
                val possiblePaths = listOf(
                    "flutter_assets/assets/adhan/adhan.mp3",
                    "flutter_assets/adhan/adhan.mp3", 
                    "assets/adhan/adhan.mp3",
                    "adhan/adhan.mp3"
                )
                
                var foundPath: String? = null
                for (path in possiblePaths) {
                    try {
                        afd = assetManager.openFd(path)
                        if (afd != null) {
                            foundPath = path
                            Log.d(TAG, "Found audio at: $path")
                            break
                        }
                    } catch (e: Exception) {
                        Log.d(TAG, "Failed to open path: $path - ${e.message}")
                    }
                }
                
                if (afd == null) {
                    Log.e(TAG, "CRITICAL: 'adhan.mp3' not found in any of the attempted paths: $possiblePaths")
                    // Try to list available assets for debugging
                    try {
                        val assetList = assetManager.list("flutter_assets/assets/adhan/")
                        Log.e(TAG, "Available files in flutter_assets/assets/adhan/: ${assetList?.joinToString()}")
                    } catch (e: Exception) {
                        Log.e(TAG, "Could not list assets", e)
                    }
                    updateNotificationToPersistent()
                    return@apply 
                }
                
                Log.d(TAG, "Using audio file from: $foundPath")
                
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                
                setOnPreparedListener { mp -> 
                    Log.d(TAG, "MediaPlayer prepared, starting playback")
                    try {
                        // Ensure audio focus is still held
                        if (!focusGranted) {
                            val retryFocus = requestAudioFocus()
                            Log.d(TAG, "Retried audio focus: $retryFocus")
                        }
                        
                        mp.start()
                        Log.d(TAG, "MediaPlayer started successfully")
                        
                        // Verify playback actually started
                        handler.postDelayed({
                            if (mp.isPlaying) {
                                Log.d(TAG, "Playback confirmed active")
                            } else {
                                Log.w(TAG, "Playback did not start, attempting retry")
                                retryPlayback()
                            }
                        }, 500)
                        
                        // Limit playback to 15 seconds as requested
                        handler.postDelayed(stopAudioRunnable, 15000)
                    } catch (e: Exception) {
                        Log.e(TAG, "Error starting MediaPlayer", e)
                        retryPlayback()
                    }
                }
                setOnCompletionListener {
                    Log.d(TAG, "Adhan playback completed")
                    stopAudio()
                    updateNotificationToPersistent()
                }
                setOnErrorListener { _, what, extra ->
                    Log.e(TAG, "MediaPlayer error: what=$what, extra=$extra")
                    // Try to recover from error
                    try {
                        if (what == MediaPlayer.MEDIA_ERROR_SERVER_DIED) {
                            Log.w(TAG, "MediaPlayer server died, attempting recovery")
                            mediaPlayer?.reset()
                            retryPlayback()
                        } else {
                            stopAudio()
                            updateNotificationToPersistent()
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Error handling MediaPlayer error", e)
                        stopAudio()
                        updateNotificationToPersistent()
                    }
                    true // Error handled
                }
                
                try {
                    prepareAsync()
                    Log.d(TAG, "MediaPlayer prepareAsync() called")
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to prepare MediaPlayer", e)
                    // Retry once
                    handler.postDelayed({
                        retryPlayback()
                    }, 1000)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception in playAdhan", e)
            stopAudio()
            updateNotificationToPersistent()
        }
    }

    private fun stopAudio() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
            if (mediaPlayer?.isPlaying == true) {
                mediaPlayer?.stop()
            }
            mediaPlayer?.release()
            mediaPlayer = null
            abandonAudioFocus()
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping audio", e)
        }
    }

    private fun updateNotificationToPersistent() {
        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(NOTIFICATION_ID, createNotification(isPlaying = false))
        
        // Setup a timer to stop foreground state but keep notification? 
        // Actually, for "Persistent until dismissed", we can just stay in foreground 
        // OR switch to a standard notification. 
        // Staying in foreground is safer for process limits, but might show "App is running in background".
        // Let's degrade to background service or just stopForeground(STOP_FOREGROUND_DETACH) if API 24+.
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
             stopForeground(STOP_FOREGROUND_DETACH) 
        } else {
             stopForeground(false)
        }
        // Notification remains because we passed false/DETACH.
        // Service continues running (until system kills it), but we don't need it running anymore.
        // Ideally we show a standard notification and stop the service.
        
        // BETTER APPROACH: Issue standard notification, then stop service.
        // The standard notification will stay until user clicks it.
        // We use same ID so it replaces the foreground one.
        
        // RE-NOTIFY with standard non-ongoing (or ongoing if desired) notification
        // notificationManager.notify(NOTIFICATION_ID, createNotification(isPlaying = false))
        // stopSelf() 
        // BUT: if we stopSelf(), the process might die. 
        // If we want it to stay until user interacts, standard notification is fine.
        
        // HOWEVER, user asked "stay if the user doesnt dismissed it". 
        // Standard notification does exactly that.
        
        // stopForeground(false) keeps the notification.
        // stopSelf() removes it usually unless... wait.
        // stopForeground(false) -> Service runs, Notif stays.
        // If I call stopSelf() now, the notification is removed by system because it was associated with the service?
        // No, if I detached it, it might stay.
        
        // Let's try: Update notification -> Stop Service.
        // To ensure it stays, we re-issue it as a normal notification just before stopping.
    }

    private fun requestAudioFocus(): Boolean {
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Use GAIN instead of GAIN_TRANSIENT_MAY_DUCK for alarms
            // This ensures we get exclusive focus for prayer time audio
            audioFocusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(audioAttributes)
                .setOnAudioFocusChangeListener(focusChangeListener)
                .setAcceptsDelayedFocusGain(true) // Accept focus even if delayed
                .build()
            val result = audioManager.requestAudioFocus(audioFocusRequest!!)
            val granted = result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            Log.d(TAG, "Audio focus request result: $result (granted=$granted)")
            return granted
        } else {
            @Suppress("DEPRECATION")
            val result = audioManager.requestAudioFocus(
                focusChangeListener,
                AudioManager.STREAM_ALARM,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT // Changed from GAIN_TRANSIENT_MAY_DUCK
            )
            val granted = result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            Log.d(TAG, "Audio focus request result: $result (granted=$granted)")
            return granted
        }
    }
    
    private fun retryPlayback() {
        Log.d(TAG, "Retrying adhan playback")
        handler.postDelayed({
            if (mediaPlayer == null || !mediaPlayer!!.isPlaying) {
                Log.d(TAG, "Attempting playback retry")
                playAdhan()
            }
        }, 1000)
    }

    private fun abandonAudioFocus() {
        // ... same as before ...
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(focusChangeListener)
            }
        } catch (e: Exception) {}
    }

    override fun onDestroy() {
        handler.removeCallbacks(stopAudioRunnable)
        stopAudio()
        super.onDestroy()
    }

    private fun checkAndRestartMonitorService() {
        HesnMonitorService.checkAndRestartIfNeeded(this)
    }
    
    private fun triggerAdhanVibration() {
        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 400, 200, 400), -1))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(400L)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Vibration failed", e)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Adhan Notifications",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Plays Adhan sound at prayer times"
                setSound(null, null)
                enableVibration(true)
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun createNotification(isPlaying: Boolean): Notification {
        // Stop/Dismiss Intent
        val stopIntent = Intent(this, AdhanService::class.java).apply {
            action = ACTION_DISMISS
        }
        val stopPendingIntent = PendingIntent.getService(
            this, 0, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // Open App Intent
        val appIntent = packageManager.getLaunchIntentForPackage(packageName)
        val appPendingIntent = PendingIntent.getActivity(
            this, 0, appIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val localizedContext = ContentManager.getLocalizedContext(this)
        
        val prayerNameResId = when (prayerName.lowercase()) {
            "fajr" -> R.string.prayer_fajr
            "dhuhr" -> R.string.prayer_dhuhr
            "asr" -> R.string.prayer_asr
            "maghrib" -> R.string.prayer_maghrib
            "isha" -> R.string.prayer_isha
            else -> R.string.prayer_generic
        }
        val localizedPrayerName = localizedContext.getString(prayerNameResId)
        val title = localizedContext.getString(R.string.notification_adhan_title, localizedPrayerName)

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setSmallIcon(R.drawable.ic_notification_shield)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setContentIntent(stopPendingIntent)
            .setAutoCancel(true)
            
        if (isPlaying) {
            builder.setOngoing(true)
            builder.addAction(R.drawable.ic_notification_shield, localizedContext.getString(R.string.notification_action_stop), stopPendingIntent)
        } else {
            builder.setOngoing(false)
            builder.addAction(R.drawable.ic_notification_shield, localizedContext.getString(R.string.notification_action_dismiss), stopPendingIntent)
        }

        return builder.build()
    }
}
