package com.aegisflow.security

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import kotlin.math.atan2
import kotlin.math.sqrt

/**
 * Low-power foreground service sampling tri-axial accelerometer & gyroscope
 * vectors (25-50 Hz) for grip angle, posture, micro-tremor, and snatch-spike
 * detection — strictly offline with zero GPS or audio/video access.
 */
class AegisFlowSensorService : Service(), SensorEventListener {

    private var sensorManager: SensorManager? = null
    private var accelValues = FloatArray(3)
    private var gyroValues = FloatArray(3)
    private var samplingHz: Int = 30

    override fun onCreate() {
        super.onCreate()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        samplingHz = intent?.getIntExtra(EXTRA_SAMPLING_HZ, 30)?.coerceIn(20, 50) ?: 30
        startForeground(NOTIFICATION_ID, buildNotification())
        registerSensors(samplingHz)
        return START_STICKY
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
        sensorManager?.unregisterListener(this)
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
                description = "Silent on-device behavioral verification status."
                setShowBadge(false)
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("AegisFlow Protected")
            .setContentText("On-device continuous verification active ($samplingHz Hz)")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()

    companion object {
        const val CHANNEL_ID = "aegisflow_monitor_channel"
        const val NOTIFICATION_ID = 4401
        const val EXTRA_SAMPLING_HZ = "samplingHz"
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
