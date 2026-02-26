package com.ahmed.hisn

import android.content.Context
import android.util.Log
import org.json.JSONObject
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL

/**
 * Sends app-failure threshold signals to revive backend when consecutive health failures are detected.
 */
object ReviveSignalReporter {
    private const val TAG = "ReviveSignalReporter"
    private const val DEFAULT_SIGNAL_ENDPOINT =
        "https://us-central1-hisn-5b20c.cloudfunctions.net/reviveApi/v1/revive/signals"
    private const val PREF_SIGNAL_ENDPOINT = "flutter.revive_signal_endpoint"
    private const val PREF_SIGNAL_BEARER = "flutter.revive_signal_bearer"
    private const val PREF_SIGNAL_SECRET = "flutter.revive_signal_secret"

    fun reportAppFailureThreshold(
        context: Context,
        consecutiveFailures: Int,
        failureWindowSeconds: Int,
        source: String
    ) {
        val prefs = context.getSharedPreferences(Constants.PREFS_NAME, Context.MODE_PRIVATE)
        val endpoint = prefs.getString(PREF_SIGNAL_ENDPOINT, DEFAULT_SIGNAL_ENDPOINT)
            ?: DEFAULT_SIGNAL_ENDPOINT
        val bearerToken = prefs.getString(PREF_SIGNAL_BEARER, null)
        val sharedSecret = prefs.getString(PREF_SIGNAL_SECRET, null)

        val payload = JSONObject().apply {
            put("signalType", "app_failure_threshold")
            put("observedAt", java.time.Instant.now().toString())
            put("source", "android_${source}_health_analytics")
            put("sustainedWindowSeconds", 30)
            put("consecutiveFailures", consecutiveFailures)
            put("failureWindowSeconds", failureWindowSeconds)
            put(
                "metadata",
                JSONObject().apply {
                    put("platform", "android")
                    put("source", source)
                }
            )
        }

        Thread {
            var connection: HttpURLConnection? = null
            try {
                connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 5000
                    readTimeout = 5000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                    setRequestProperty("Accept", "application/json")
                    if (!bearerToken.isNullOrBlank()) {
                        setRequestProperty("Authorization", "Bearer $bearerToken")
                    }
                    if (!sharedSecret.isNullOrBlank()) {
                        setRequestProperty("x-revive-signal-secret", sharedSecret)
                    }
                }

                OutputStreamWriter(connection.outputStream, Charsets.UTF_8).use { writer ->
                    writer.write(payload.toString())
                    writer.flush()
                }

                val statusCode = connection.responseCode
                if (statusCode in 200..299) {
                    Log.i(
                        TAG,
                        "App-failure threshold signal accepted (code=$statusCode, source=$source)"
                    )
                } else {
                    Log.w(
                        TAG,
                        "App-failure threshold signal rejected (code=$statusCode, source=$source)"
                    )
                }
            } catch (error: Exception) {
                Log.e(TAG, "Failed to send app-failure threshold signal", error)
            } finally {
                connection?.disconnect()
            }
        }.start()
    }
}
