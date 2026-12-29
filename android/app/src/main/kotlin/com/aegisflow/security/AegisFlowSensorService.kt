package com.aegisflow.security

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import kotlin.math.atan2
import kotlin.math.sqrt

/**
 * Persistent foreground service combining:
 * 1. Low-power accelerometer & gyroscope sampling (25-50 Hz).
 * 2. 350ms `UsageStatsManager.queryEvents()` watcher (last 3 seconds) that
 *    blocks every non-whitelisted app when:
 *      isRegistrationComplete && protectionEnabled && isFrozen
 */
class AegisFlowSensorService : Service(), SensorEventListener {

    private var sensorManager: SensorManager? = null
    private var accelValues = FloatArray(3)
    private var gyroValues = FloatArray(3)
    private var samplingHz: Int = 30

    private val watcherHandler = Handler(Looper.getMainLooper())
    private var lastForegroundPkg: String? = null
    private var lastLockLaunchMs: Long = 0L

    private val foregroundWatcherRunnable = object : Runnable {
        override fun run() {
            checkForegroundAppAndBlockIfFrozen()
            watcherHandler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        AppFreezeGuardState.ensureLoaded(this)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        AppFreezeGuardState.ensureLoaded(this)
        samplingHz = intent?.getIntExtra(EXTRA_SAMPLING_HZ, 30)?.coerceIn(20, 50) ?: 30
        startForeground(NOTIFICATION_ID, buildNotification())
        registerSensors(samplingHz)

        watcherHandler.removeCallbacks(foregroundWatcherRunnable)
        watcherHandler.post(foregroundWatcherRunnable)

        return START_STICKY
    }

    private fun checkForegroundAppAndBlockIfFrozen() {
        AppFreezeGuardState.ensureLoaded(this)

        // Strictly gated: NEVER block during registration or when unfrozen.
        if (!AppFreezeGuardState.shouldBlockApps()) {
            lastForegroundPkg = null
            AppFreezeOverlayManager.hide()
            return
        }

        val currentPkg = detectForegroundPackage() ?: lastForegroundPkg ?: return
        lastForegroundPkg = currentPkg

        // Always allow AegisFlow, whitelisted Emergency Apps, Home Launcher & System UI.
        if (AppFreezeGuardState.isAlwaysAllowed(this, currentPkg)) {
            AppFreezeOverlayManager.hide()
            return
        }

        // Blocked user app detected in foreground -> cover screen immediately.
        if (AppFreezeOverlayManager.canDrawOverlay(this)) {
            AppFreezeOverlayManager.show(this, currentPkg)
        }

        val nowMs = SystemClock.elapsedRealtime()
        if (nowMs - lastLockLaunchMs >= 1500L) {
            lastLockLaunchMs = nowMs
            AppFreezeOverlayManager.launchAegisLockScreen(this)
        }
    }

    /**
     * Uses `UsageStatsManager.queryEvents()` over the last 3 seconds looking
     * for the latest `ACTIVITY_RESUMED` / `MOVE_TO_FOREGROUND` event.
     * Falls back to a 60s lookback only if no foreground app is cached yet.
     */
    private fun detectForegroundPackage(): String? {
        return queryLatestForegroundEvent(EVENT_LOOKBACK_MS)
            ?: if (lastForegroundPkg == null) {
                queryLatestForegroundEvent(FALLBACK_LOOKBACK_MS)
            } else {
                null
            }
    }

    private fun queryLatestForegroundEvent(lookbackMs: Long): String? {
        return try {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
                ?: return null
            val endTime = System.currentTimeMillis()
            val beginTime = endTime - lookbackMs

            val events = usm.queryEvents(beginTime, endTime)
            val event = UsageEvents.Event()
            var latestPkg: String? = null
            var latestTs = 0L
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                val isForegroundEvent =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        event.eventType == UsageEvents.Event.ACTIVITY_RESUMED
                    } else {
                        @Suppress("DEPRECATION")
                        event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
                    }
                if (isForegroundEvent && event.timeStamp >= latestTs) {
                    latestTs = event.timeStamp
                    latestPkg = event.packageName
                }
            }
            latestPkg
        } catch (_: Throwable) {
            null
        }
    }

    private fun registerSensors(hz: Int) {
        val sm = sensorManager ?: return
        sm.unregisterListener(this)
        val periodUs = (1_000_000 / hz.coerceIn(20, 50))
        sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let { accel ->
            sm.registerListener(this, accel, periodUs)
        }
        sm.getDefaultSensor(Sensor.TYPE_GYROSCOPE)?.let { gyro ->
            sm.registerListener(this, gyro, periodUs)
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        event ?: return
        when (event.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> {
                System.arraycopy(event.values, 0, accelValues, 0, 3)
                val ax = accelValues[0].toDouble()
                val ay = accelValues[1].toDouble()
                val az = accelValues[2].toDouble()
                val pitch = Math.toDegrees(atan2(ay, sqrt(ax * ax + az * az)))
                val roll = Math.toDegrees(atan2(-ax, az))
                SensorEventBus.emit(
                    mapOf(
                        "timestampMs" to SystemClock.elapsedRealtime(),
                        "ax" to ax,
                        "ay" to ay,
                        "az" to az,
                        "gx" to gyroValues[0].toDouble(),
                        "gy" to gyroValues[1].toDouble(),
                        "gz" to gyroValues[2].toDouble(),
                        "pitchDeg" to pitch,
                        "rollDeg" to roll
                    )
                )
            }
            Sensor.TYPE_GYROSCOPE -> {
                System.arraycopy(event.values, 0, gyroValues, 0, 3)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onDestroy() {
        watcherHandler.removeCallbacks(foregroundWatcherRunnable)
        sensorManager?.unregisterListener(this)
        AppFreezeOverlayManager.hide()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "AegisFlow Continuous Guard",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Silent on-device protection status."
                setShowBadge(false)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("AegisFlow Protected")
            .setContentText("Watching for unsafe activity on-device")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()

    companion object {
        const val CHANNEL_ID = "aegisflow_monitor_channel"
        const val NOTIFICATION_ID = 4401
        const val EXTRA_SAMPLING_HZ = "samplingHz"
        const val POLL_INTERVAL_MS = 350L
        const val EVENT_LOOKBACK_MS = 3_000L
        const val FALLBACK_LOOKBACK_MS = 60_000L
    }
}

object SensorEventBus {
    @Volatile
    private var listener: ((Map<String, Any>) -> Unit)? = null

    fun setListener(cb: ((Map<String, Any>) -> Unit)?) {
        listener = cb
    }

    fun emit(sample: Map<String, Any>) {
        listener?.invoke(sample)
    }
}
