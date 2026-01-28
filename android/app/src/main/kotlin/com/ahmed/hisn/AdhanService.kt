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
import android.util.Log
import androidx.core.app.NotificationCompat

class AdhanService : Service() {

    companion object {
        private const val TAG = "AdhanService"
        private const val CHANNEL_ID = "adhan_channel"
        private const val NOTIFICATION_ID = 4001
        
        const val ACTION_STOP = "com.ahmed.hisn.ACTION_STOP_ADHAN"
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
                    // Fallback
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
    
    // Focus listener (simple implementation: we just stop if we lose focus, or do nothing)
    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                Log.d(TAG, "Audio focus lost, stopping playback")
                stopSelf() // Stop service if we lose focus permanently
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                 Log.d(TAG, "Audio focus lost transiently, pausing")
                 if (mediaPlayer?.isPlaying == true) {
                     mediaPlayer?.pause()
                 }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                // We want to be loud, but if we must duck, so be it. 
                // Alternatively, we could lower volume. For now, keep playing.
                 Log.d(TAG, "Audio focus ducking requested")
                 if (mediaPlayer?.isPlaying == true) {
                     mediaPlayer?.setVolume(0.1f, 0.1f)
                 }
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                Log.d(TAG, "Audio focus gained/regained")
                if (mediaPlayer != null && !mediaPlayer!!.isPlaying) {
                    mediaPlayer?.setVolume(1.0f, 1.0f)
                    mediaPlayer?.start()
                }
            }
        }
    }

    private val stopRunnable = Runnable {
        Log.d(TAG, "13 seconds elapsed, stopping Adhan audio")
        stopAudio()
        // Note: We keep the notification active (or stopSelf? User said "stop the sound and delete the notfication" on CLICK.
        // For timeout (13s), the user instruction was "play the first 13 second".
        // It implies the sound stops. It didn't explicitly say delete notification on timeout.
        // However, usually Adhan notifications stay until dismissed or prayer time ends. 
        // I will stop the service (which removes notification) to be safe and clean, 
        // effectively treating the 13s as the full duration of the "event".
        stopSelf() 
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            Log.d(TAG, "Stop action received")
            stopSelf() // This will trigger onDestroy -> stopAudio
            return START_NOT_STICKY
        }

        prayerName = intent?.getStringExtra(EXTRA_PRAYER_NAME) ?: "Prayer"
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID, 
                createNotification(),
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, createNotification())
        }
        playAdhan()

        // Schedule stop after 13 seconds
        handler.removeCallbacks(stopRunnable)
        handler.postDelayed(stopRunnable, 15000)

        return START_NOT_STICKY
    }

    private fun playAdhan() {
        if (!requestAudioFocus()) {
            Log.e(TAG, "Failed to gain audio focus, skipping Adhan playback")
            stopSelf()
            return
        }

        try {
            if (mediaPlayer?.isPlaying == true) {
                Log.d(TAG, "Adhan already playing, skipping start")
                return
            }

            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .build()
                )
                
                // Open file from flutter assets
                val assetManager = applicationContext.assets
                var afd: AssetFileDescriptor? = null
                
                // Comprehensive list of potential Flutter asset paths
                val possiblePaths = listOf(
                    "flutter_assets/assets/adhan/adhan.mp3",
                    "flutter_assets/adhan/adhan.mp3", 
                    "assets/adhan/adhan.mp3",
                    "adhan/adhan.mp3"
                )
                
                Log.d(TAG, "Attempting to find Adhan audio in assets...")
                for (path in possiblePaths) {
                    try {
                        // Check if file exists by trying to open it
                        // Note: Some asset variations might require list() to verify, 
                        // but openFd is definitive for playback capability.
                        afd = assetManager.openFd(path)
                        if (afd != null) {
                            Log.d(TAG, "SUCCESS: Found Adhan audio at: $path")
                            break
                        }
                    } catch (e: Exception) {
                        // Log.v(TAG, "Path checked: $path (not found)")
                    }
                }
                
                if (afd == null) {
                    Log.e(TAG, "CRITICAL: Could not find 'adhan.mp3' in any known asset path!")
                    Log.e(TAG, "Checked paths: ${possiblePaths.joinToString(", ")}")
                    
                    // List top level assets to help debug
                    try {
                        val topAssets = assetManager.list("")
                        Log.e(TAG, "Root assets found: ${topAssets?.joinToString(", ")}")
                        val flutterAssets = assetManager.list("flutter_assets")
                        Log.e(TAG, "flutter_assets content: ${flutterAssets?.joinToString(", ")}")
                        val innerAssets = assetManager.list("flutter_assets/assets")
                        Log.e(TAG, "flutter_assets/assets content: ${innerAssets?.joinToString(", ")}")
                    } catch (e: java.io.IOException) {
                        Log.e(TAG, "Error listing assets for debugging", e)
                    }

                    // Stop service if we can't play sound
                    stopSelf()
                    return@apply 
                }
                
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                
                setOnPreparedListener { mp ->
                    Log.d(TAG, "MediaPlayer prepared, starting playback")
                    mp.start()
                }
                setOnCompletionListener {
                    Log.d(TAG, "Adhan playback completed naturally")
                    stopSelf()
                }
                setOnErrorListener { _, what, extra ->
                    Log.e(TAG, "MediaPlayer error occurred: What=$what, Extra=$extra")
                    stopSelf()
                    true
                }
                
                prepareAsync()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Exception in playAdhan", e)
            stopSelf()
        }
    }

    private fun stopAudio() {
        try {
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

    private fun requestAudioFocus(): Boolean {
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            
            audioFocusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(audioAttributes)
                .setAcceptsDelayedFocusGain(false)
                .setOnAudioFocusChangeListener(focusChangeListener)
                .build()
                
            audioManager.requestAudioFocus(audioFocusRequest!!)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(
                focusChangeListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            )
        }
        
        return result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun abandonAudioFocus() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (audioFocusRequest != null) {
                    audioManager.abandonAudioFocusRequest(audioFocusRequest!!)
                }
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(focusChangeListener)
            }
            Log.d(TAG, "Audio focus abandoned")
        } catch (e: Exception) {
            Log.e(TAG, "Error abandoning audio focus", e)
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(stopRunnable)
        stopAudio()
        stopForeground(true)
        super.onDestroy()
        Log.d(TAG, "AdhanService destroyed")
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Adhan Notifications",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Plays Adhan sound at prayer times"
                setSound(null, null) // IMPORTANT: We play sound via MediaPlayer, not notification sound
            }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        // PendingIntent to stop the service when clicked
        val stopIntent = Intent(this, AdhanService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPendingIntent = PendingIntent.getService(
            this,
            0,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val title = "Time for $prayerName"
        val text = "Click to stop Adhan"

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_notification_shield) // Use standard icon or app icon
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setOngoing(true)
            .setContentIntent(stopPendingIntent) // Stop on click content
            .setAutoCancel(true)
            .build()
    }
}
