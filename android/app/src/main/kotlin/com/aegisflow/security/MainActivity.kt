package com.aegisflow.security

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * FlutterFragmentActivity host (required by `local_auth` hardware biometrics)
 * exposing AegisFlow's native MethodChannel & EventChannels.
 */
class MainActivity : FlutterFragmentActivity() {

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setFlagSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    mainHandler.post {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(enabled)
                }

                "startMonitoringService" -> {
                    val hz = call.argument<Int>("samplingHz") ?: 30
                    val intent = Intent(this, AegisFlowSensorService::class.java).apply {
                        putExtra(AegisFlowSensorService.EXTRA_SAMPLING_HZ, hz)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }

                "stopMonitoringService" -> {
                    stopService(Intent(this, AegisFlowSensorService::class.java))
                    result.success(true)
                }

                "updateSamplingRate" -> {
                    val hz = call.argument<Int>("samplingHz") ?: 30
                    val intent = Intent(this, AegisFlowSensorService::class.java).apply {
                        putExtra(AegisFlowSensorService.EXTRA_SAMPLING_HZ, hz)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }

                "getIntegrityStatus" -> {
                    result.success(
                        mapOf(
                            "isRooted" to SecurityIntegrityHelper.isDeviceRooted(),
                            "isDebuggerAttached" to SecurityIntegrityHelper.isDebuggerAttached(),
                            "hasHardwareKeystore" to SecurityIntegrityHelper.hasHardwareKeystore(),
                            "isCharging" to SecurityIntegrityHelper.isCharging(this),
                            "isDeviceIdle" to SecurityIntegrityHelper.isDeviceIdle(this),
                            "ramMb" to SecurityIntegrityHelper.getMemoryFootprintMb(this)
                        )
                    )
                }

                "checkPermissions" -> {
                    result.success(
                        mapOf(
                            "usageAccess" to hasUsageStatsPermission(),
                            "sensors" to true,
                            "notifications" to true,
                            "accessibilityTiming" to isAccessibilityEnabled()
                        )
                    )
                }

                "openPermissionSettings" -> {
                    when (call.argument<String>("type")) {
                        "usageAccess" -> startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        "accessibility" -> startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        "notifications" -> {
                            val i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                            startActivity(i)
                        }
                    }
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SENSOR_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                SensorEventBus.setListener { payload ->
                    mainHandler.post { events?.success(payload) }
                }
            }

            override fun onCancel(arguments: Any?) {
                SensorEventBus.setListener(null)
            }
        })

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            TOUCH_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                TouchEventBus.setListener { payload ->
                    mainHandler.post { events?.success(payload) }
                }
            }

            override fun onCancel(arguments: Any?) {
                TouchEventBus.setListener(null)
            }
        })
    }

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun isAccessibilityEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        return enabled.contains(packageName)
    }

    companion object {
        private const val METHOD_CHANNEL = "com.aegisflow.security/bridge"
        private const val SENSOR_CHANNEL = "com.aegisflow.security/sensors"
        private const val TOUCH_CHANNEL = "com.aegisflow.security/touch"
    }
}
