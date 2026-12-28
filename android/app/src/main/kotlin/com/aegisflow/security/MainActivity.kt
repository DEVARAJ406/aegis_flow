package com.aegisflow.security

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.net.Uri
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
 * exposing AegisFlow's native MethodChannels & EventChannels:
 * - FLAG_SECURE screen lock
 * - Foreground low-power sensor service
 * - Emergency All-App Freeze Guard synchronization
 * - Installed launcher apps list for Emergency Apps picker
 * - Permission status & deep-link settings launcher
 * - Native BLE GATT Server (`com.aegisflow.security/ble`) for Offline Remote Freeze
 */
class MainActivity : FlutterFragmentActivity() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var peerRadio: OfflinePeerRadioHelper
    private lateinit var bleGattServer: BleGattServerManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        peerRadio = OfflinePeerRadioHelper(this)
        bleGattServer = BleGattServerManager(this)

        // Primary app bridge channel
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

                "syncFreezeGuardState" -> {
                    val frozen = call.argument<Boolean>("isFrozen") ?: false
                    val activeMode = call.argument<Boolean>("isActiveMode") ?: true
                    val allowed = call.argument<List<String>>("allowedPackages")
                    AppFreezeGuardState.update(frozen, activeMode, allowed)
                    result.success(true)
                }

                "getInstalledApps" -> {
                    result.success(loadLaunchableApps())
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
                    val hasOverlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(
                        mapOf(
                            "usageAccess" to hasUsageStatsPermission(),
                            "sensors" to true,
                            "notifications" to true,
                            "overlay" to hasOverlay,
                            "accessibility" to isAccessibilityEnabled()
                        )
                    )
                }

                "openPermissionSettings" -> {
                    when (call.argument<String>("type")) {
                        "usageAccess" ->
                            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        "accessibility" ->
                            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        "overlay" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
                                startActivity(intent)
                            }
                        }
                        "sensors" -> {
                            val intent = Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                        }
                        "notifications" -> {
                            val i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                            startActivity(i)
                        }
                        "bluetooth" ->
                            startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                        "wifi" ->
                            startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
                    }
                    result.success(true)
                }

                "getRadioStatus" -> {
                    result.success(peerRadio.getRadioStatus())
                }

                "startPeerAdvertising" -> {
                    val id = call.argument<String>("deviceId") ?: "af_local"
                    val name = call.argument<String>("deviceName") ?: "AegisFlow"
                    result.success(peerRadio.startAdvertising(id, name))
                }

                "stopPeerAdvertising" -> {
                    peerRadio.stopAdvertising()
                    result.success(true)
                }

                "startPeerDiscovery" -> {
                    result.success(peerRadio.startDiscovery())
                }

                "stopPeerDiscovery" -> {
                    peerRadio.stopDiscovery()
                    result.success(true)
                }

                "broadcastPeerPacket" -> {
                    val packet = call.argument<String>("packet") ?: ""
                    PeerEventBus.emit(
                        mapOf(
                            "event" to "packet_queued",
                            "bytes" to packet.toByteArray().size
                        )
                    )
                    result.success(packet.isNotEmpty())
                }

                else -> result.notImplemented()
            }
        }

        // Dedicated BLE Peripheral / GATT Server channel for Owner Phone
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BLE_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startGattServer" -> {
                    result.success(bleGattServer.startServer())
                }
                "stopGattServer" -> {
                    bleGattServer.stopServer()
                    result.success(true)
                }
                "isBleServerRunning" -> {
                    result.success(bleGattServer.isRunning())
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

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PEER_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                PeerEventBus.setListener { payload ->
                    mainHandler.post { events?.success(payload) }
                }
            }

            override fun onCancel(arguments: Any?) {
                PeerEventBus.setListener(null)
            }
        })

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BLE_EVENTS_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                BleGattEventBus.setListener { payload ->
                    mainHandler.post { events?.success(payload) }
                }
            }

            override fun onCancel(arguments: Any?) {
                BleGattEventBus.setListener(null)
            }
        })
    }

    private fun loadLaunchableApps(): List<Map<String, String>> {
        return try {
            val pm = packageManager
            val intent = Intent(Intent.ACTION_MAIN, null).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
            }
            val resolveInfos = pm.queryIntentActivities(intent, 0)
            val seen = HashSet<String>()
            val apps = ArrayList<Map<String, String>>()
            for (info in resolveInfos) {
                val pkg = info.activityInfo?.packageName ?: continue
                if (pkg == packageName || !seen.add(pkg)) continue
                val label = info.loadLabel(pm).toString()
                apps.add(mapOf("packageName" to pkg, "label" to label))
            }
            apps.sortBy { it["label"]?.lowercase() ?: "" }
            apps
        } catch (_: Throwable) {
            emptyList()
        }
    }

    override fun onDestroy() {
        if (::peerRadio.isInitialized) {
            peerRadio.release()
        }
        if (::bleGattServer.isInitialized) {
            bleGattServer.stopServer()
        }
        super.onDestroy()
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
        private const val BLE_CHANNEL = "com.aegisflow.security/ble"
        private const val SENSOR_CHANNEL = "com.aegisflow.security/sensors"
        private const val TOUCH_CHANNEL = "com.aegisflow.security/touch"
        private const val PEER_CHANNEL = "com.aegisflow.security/peer"
        private const val BLE_EVENTS_CHANNEL = "com.aegisflow.security/ble_events"
    }
}
