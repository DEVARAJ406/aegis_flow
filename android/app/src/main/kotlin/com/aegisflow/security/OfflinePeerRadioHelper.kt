package com.aegisflow.security

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.ParcelUuid
import androidx.core.content.ContextCompat
import java.nio.charset.StandardCharsets
import java.util.UUID

/**
 * Zero-dependency, 100% offline local radio helper for AegisFlow Peer Link.
 *
 * Security invariants:
 * - NEVER silently enables Bluetooth or Wi-Fi programmatically.
 * - NEVER transmits raw behavioral sensor, touch, or keystroke arrays.
 * - Uses AegisFlow's dedicated BLE service UUID for local discovery/packets.
 */
class OfflinePeerRadioHelper(private val context: Context) {

    private val serviceUuid: UUID =
        UUID.fromString("7f94c1a0-5b82-4e11-9d2c-ae615f10b001")

    private var advertiseCallback: AdvertiseCallback? = null
    private var scanCallback: ScanCallback? = null

    private fun bluetoothAdapter(): BluetoothAdapter? {
        val manager =
            context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter
    }

    fun hasBluetoothPermissions(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.BLUETOOTH_SCAN
            ) == PackageManager.PERMISSION_GRANTED &&
                ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.BLUETOOTH_ADVERTISE
                ) == PackageManager.PERMISSION_GRANTED &&
                ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.BLUETOOTH_CONNECT
                ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun getRadioStatus(): Map<String, Boolean> {
        val bt = bluetoothAdapter()
        val wifi =
            context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val btEnabled = try {
            bt?.isEnabled == true
        } catch (_: SecurityException) {
            false
        }
        return mapOf(
            "bluetoothSupported" to (bt != null),
            "bluetoothEnabled" to btEnabled,
            "bluetoothPermissions" to hasBluetoothPermissions(),
            "wifiEnabled" to (wifi?.isWifiEnabled == true)
        )
    }

    @SuppressLint("MissingPermission")
    fun startAdvertising(deviceId: String, deviceName: String): Boolean {
        if (!hasBluetoothPermissions()) return false
        val advertiser = bluetoothAdapter()?.bluetoothLeAdvertiser ?: return false
        stopAdvertising()

        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_POWER)
            .setConnectable(true)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .build()

        val shortTag = deviceId.take(10).toByteArray(StandardCharsets.UTF_8)
        val data = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .addServiceUuid(ParcelUuid(serviceUuid))
            .addServiceData(ParcelUuid(serviceUuid), shortTag)
            .build()

        val callback = object : AdvertiseCallback() {
            override fun onStartSuccess(settingsInEffect: AdvertiseSettings?) {
                PeerEventBus.emit(
                    mapOf(
                        "event" to "advertising_started",
                        "deviceId" to deviceId,
                        "deviceName" to deviceName
                    )
                )
            }

            override fun onStartFailure(errorCode: Int) {
                PeerEventBus.emit(
                    mapOf(
                        "event" to "advertising_error",
                        "code" to errorCode
                    )
                )
            }
        }
        advertiseCallback = callback
        return try {
            advertiser.startAdvertising(settings, data, callback)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    fun stopAdvertising() {
        val callback = advertiseCallback ?: return
        try {
            bluetoothAdapter()?.bluetoothLeAdvertiser?.stopAdvertising(callback)
        } catch (_: Throwable) {
            // Safe teardown.
        }
        advertiseCallback = null
    }

    @SuppressLint("MissingPermission")
    fun startDiscovery(): Boolean {
        if (!hasBluetoothPermissions()) return false
        val scanner = bluetoothAdapter()?.bluetoothLeScanner ?: return false
        stopDiscovery()

        val filter = ScanFilter.Builder()
            .setServiceUuid(ParcelUuid(serviceUuid))
            .build()
        val settings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()

        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult?) {
                result ?: return
                val bytes = result.scanRecord?.getServiceData(ParcelUuid(serviceUuid))
                val peerId = if (bytes != null) {
                    String(bytes, StandardCharsets.UTF_8)
                } else {
                    result.device.address
                }
                val peerName = try {
                    result.device.name ?: "AegisFlow Peer"
                } catch (_: SecurityException) {
                    "AegisFlow Peer"
                }
                PeerEventBus.emit(
                    mapOf(
                        "event" to "peer_discovered",
                        "deviceId" to peerId,
                        "deviceName" to peerName,
                        "rssi" to result.rssi
                    )
                )
            }
        }
        scanCallback = callback
        return try {
            scanner.startScan(listOf(filter), settings, callback)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    fun stopDiscovery() {
        val callback = scanCallback ?: return
        try {
            bluetoothAdapter()?.bluetoothLeScanner?.stopScan(callback)
        } catch (_: Throwable) {
            // Safe teardown.
        }
        scanCallback = null
    }

    fun release() {
        stopAdvertising()
        stopDiscovery()
    }
}

object PeerEventBus {
    @Volatile
    private var listener: ((Map<String, Any>) -> Unit)? = null

    fun setListener(cb: ((Map<String, Any>) -> Unit)?) {
        listener = cb
    }

    fun emit(payload: Map<String, Any>) {
        listener?.invoke(payload)
    }
}
