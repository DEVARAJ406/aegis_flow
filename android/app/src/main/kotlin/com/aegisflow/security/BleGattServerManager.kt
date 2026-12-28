package com.aegisflow.security

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.ParcelUuid
import androidx.core.content.ContextCompat
import java.nio.charset.StandardCharsets
import java.util.UUID

/**
 * Owner Phone BLE Peripheral / GATT Server for 100% Offline Remote Freeze.
 *
 * Exposes:
 * - Service UUID:        7f94c1a0-5b82-4e11-9d2c-ae615f10b001
 * - Freeze Char UUID:    7f94c1a0-5b82-4e11-9d2c-ae615f10b002 (Writable)
 *
 * When a connected Trusted Phone writes "FREEZE" to the characteristic,
 * this server immediately flips AppFreezeGuardState to frozen and emits
 * `freeze_command_received` to Flutter via BleGattEventBus.
 */
class BleGattServerManager(private val context: Context) {

    private var bluetoothManager: BluetoothManager? = null
    private var gattServer: BluetoothGattServer? = null
    private var advertiser: BluetoothLeAdvertiser? = null
    private var advertiseCallback: AdvertiseCallback? = null

    @Volatile
    private var running: Boolean = false

    fun isRunning(): Boolean = running

    private fun hasPermissions(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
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

    @SuppressLint("MissingPermission")
    fun startServer(): Map<String, Any> {
        if (!hasPermissions()) {
            return mapOf(
                "ok" to false,
                "message" to "Please allow Bluetooth permissions first."
            )
        }

        val manager =
            context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter: BluetoothAdapter? = manager?.adapter
        if (adapter == null) {
            return mapOf(
                "ok" to false,
                "message" to "Bluetooth is not supported on this phone."
            )
        }
        if (!adapter.isEnabled) {
            return mapOf(
                "ok" to false,
                "message" to "Please turn on Bluetooth first."
            )
        }

        val leAdvertiser = adapter.bluetoothLeAdvertiser
        if (leAdvertiser == null) {
            return mapOf(
                "ok" to false,
                "message" to "This phone cannot advertise over Bluetooth LE."
            )
        }

        stopServer()
        bluetoothManager = manager
        advertiser = leAdvertiser

        return try {
            val server = manager.openGattServer(context, gattCallback)
            if (server == null) {
                return mapOf(
                    "ok" to false,
                    "message" to "Could not start Bluetooth server."
                )
            }
            gattServer = server

            val service = BluetoothGattService(
                SERVICE_UUID,
                BluetoothGattService.SERVICE_TYPE_PRIMARY
            )
            val freezeChar = BluetoothGattCharacteristic(
                FREEZE_CHAR_UUID,
                BluetoothGattCharacteristic.PROPERTY_WRITE or
                    BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE or
                    BluetoothGattCharacteristic.PROPERTY_READ,
                BluetoothGattCharacteristic.PERMISSION_WRITE or
                    BluetoothGattCharacteristic.PERMISSION_READ
            )
            service.addCharacteristic(freezeChar)
            server.addService(service)

            val settings = AdvertiseSettings.Builder()
                .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
                .setConnectable(true)
                .setTimeout(0)
                .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH)
                .build()

            val data = AdvertiseData.Builder()
                .setIncludeDeviceName(true)
                .addServiceUuid(ParcelUuid(SERVICE_UUID))
                .build()

            val callback = object : AdvertiseCallback() {
                override fun onStartSuccess(settingsInEffect: AdvertiseSettings?) {
                    running = true
                    BleGattEventBus.emit(
                        mapOf(
                            "event" to "server_started",
                            "serviceUuid" to SERVICE_UUID.toString()
                        )
                    )
                }

                override fun onStartFailure(errorCode: Int) {
                    running = false
                    BleGattEventBus.emit(
                        mapOf(
                            "event" to "server_error",
                            "message" to "Bluetooth advertising failed (code $errorCode)."
                        )
                    )
                }
            }
            advertiseCallback = callback
            leAdvertiser.startAdvertising(settings, data, callback)
            running = true

            mapOf(
                "ok" to true,
                "message" to "Ready for a trusted phone to connect."
            )
        } catch (e: SecurityException) {
            running = false
            mapOf(
                "ok" to false,
                "message" to "Bluetooth permission denied."
            )
        } catch (e: Throwable) {
            running = false
            mapOf(
                "ok" to false,
                "message" to (e.message ?: "Could not start Bluetooth server.")
            )
        }
    }

    @SuppressLint("MissingPermission")
    fun stopServer() {
        running = false
        try {
            advertiseCallback?.let { cb ->
                advertiser?.stopAdvertising(cb)
            }
        } catch (_: Throwable) {
            // Safe cleanup.
        }
        advertiseCallback = null

        try {
            gattServer?.clearServices()
            gattServer?.close()
        } catch (_: Throwable) {
            // Safe cleanup.
        }
        gattServer = null
    }

    private val gattCallback = object : BluetoothGattServerCallback() {
        @SuppressLint("MissingPermission")
        override fun onConnectionStateChange(
            device: BluetoothDevice?,
            status: Int,
            newState: Int
        ) {
            val addr = device?.address ?: "unknown"
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                BleGattEventBus.emit(
                    mapOf(
                        "event" to "client_connected",
                        "address" to addr
                    )
                )
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                BleGattEventBus.emit(
                    mapOf(
                        "event" to "client_disconnected",
                        "address" to addr
                    )
                )
            }
        }

        @SuppressLint("MissingPermission")
        override fun onCharacteristicReadRequest(
            device: BluetoothDevice?,
            requestId: Int,
            offset: Int,
            characteristic: BluetoothGattCharacteristic?
        ) {
            if (characteristic?.uuid == FREEZE_CHAR_UUID) {
                val stateBytes =
                    (if (AppFreezeGuardState.isFrozen) "FROZEN" else "ACTIVE")
                        .toByteArray(StandardCharsets.UTF_8)
                gattServer?.sendResponse(
                    device,
                    requestId,
                    BluetoothGatt.GATT_SUCCESS,
                    offset,
                    stateBytes
                )
            } else {
                gattServer?.sendResponse(
                    device,
                    requestId,
                    BluetoothGatt.GATT_FAILURE,
                    offset,
                    null
                )
            }
        }

        @SuppressLint("MissingPermission")
        override fun onCharacteristicWriteRequest(
            device: BluetoothDevice?,
            requestId: Int,
            characteristic: BluetoothGattCharacteristic?,
            preparedWrite: Boolean,
            responseNeeded: Boolean,
            offset: Int,
            value: ByteArray?
        ) {
            if (characteristic?.uuid == FREEZE_CHAR_UUID && value != null) {
                val text = String(value, StandardCharsets.UTF_8).trim()
                if (responseNeeded) {
                    gattServer?.sendResponse(
                        device,
                        requestId,
                        BluetoothGatt.GATT_SUCCESS,
                        offset,
                        value
                    )
                }

                if (text.contains("FREEZE", ignoreCase = true)) {
                    // Lock Android app guard immediately even before Flutter resumes.
                    AppFreezeGuardState.update(true, true, null)
                    BleGattEventBus.emit(
                        mapOf(
                            "event" to "freeze_command_received",
                            "payload" to text,
                            "from" to (device?.address ?: "Trusted Phone")
                        )
                    )
                }
            } else if (responseNeeded) {
                gattServer?.sendResponse(
                    device,
                    requestId,
                    BluetoothGatt.GATT_FAILURE,
                    offset,
                    null
                )
            }
        }
    }

    companion object {
        val SERVICE_UUID: UUID =
            UUID.fromString("7f94c1a0-5b82-4e11-9d2c-ae615f10b001")
        val FREEZE_CHAR_UUID: UUID =
            UUID.fromString("7f94c1a0-5b82-4e11-9d2c-ae615f10b002")
    }
}

object BleGattEventBus {
    @Volatile
    private var listener: ((Map<String, Any>) -> Unit)? = null

    fun setListener(cb: ((Map<String, Any>) -> Unit)?) {
        listener = cb
    }

    fun emit(payload: Map<String, Any>) {
        listener?.invoke(payload)
    }
}
