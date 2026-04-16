package com.varoti.mutengesi.mutengesi

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.UUID
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val bridgeChannelName = "mutengesi/bluetooth_barcode_bridge"
    private val bridgeServiceUuid: UUID =
        UUID.fromString("2f4a1b7e-98c5-4d17-a93c-3b2506b4f5b2")
    private val permissionRequestCode = 4107

    private val executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val discoveredDevices = linkedMapOf<String, BluetoothDevice>()

    private var activeSocket: BluetoothSocket? = null
    private var activeDevice: BluetoothDevice? = null
    private var lastError: String? = null
    private var isDiscovering = false
    private var receiverRegistered = false

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingPermissionAction: (() -> Unit)? = null

    private val bluetoothAdapter: BluetoothAdapter?
        get() = BluetoothAdapter.getDefaultAdapter()

    private val discoveryReceiver =
        object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val action = intent?.action ?: return
                when (action) {
                    BluetoothAdapter.ACTION_DISCOVERY_STARTED -> {
                        isDiscovering = true
                        lastError = null
                    }
                    BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> {
                        isDiscovering = false
                        if (discoveredDevices.isEmpty()) {
                            lastError =
                                "No nearby discoverable PCs were found. Pair the phone with the Windows PC in Bluetooth settings first, then refresh the device list."
                        }
                    }
                    BluetoothDevice.ACTION_FOUND -> {
                        val device = readBluetoothDevice(intent) ?: return
                        if (device.address.isNullOrEmpty()) return
                        discoveredDevices[device.address] = device
                    }
                    BluetoothDevice.ACTION_BOND_STATE_CHANGED -> {
                        val device = readBluetoothDevice(intent) ?: return
                        if (device.address.isNullOrEmpty()) return
                        discoveredDevices[device.address] = device
                        if (device.bondState == BluetoothDevice.BOND_BONDED) {
                            lastError = null
                        }
                    }
                }
            }
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureReceiverRegistered()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            bridgeChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getState" -> result.success(buildState())
                "takeReceivedBarcodes" -> result.success(emptyList<String>())
                "getPairedDevices" -> runWithBluetoothPermissions(result) {
                    result.success(getPairedDevices())
                }
                "getDiscoveredDevices" -> runWithBluetoothPermissions(result) {
                    result.success(getDiscoveredDevices())
                }
                "startDeviceDiscovery" -> runWithBluetoothPermissions(result) {
                    startDeviceDiscovery(result)
                }
                "pairDevice" -> {
                    val address = call.argument<String>("address")?.trim().orEmpty()
                    if (address.isEmpty()) {
                        result.error(
                            "invalid_address",
                            "Choose a nearby PC before starting Bluetooth pairing.",
                            buildState(),
                        )
                        return@setMethodCallHandler
                    }
                    runWithBluetoothPermissions(result) {
                        pairDevice(address, result)
                    }
                }
                "connectToDevice" -> {
                    val address = call.argument<String>("address")?.trim().orEmpty()
                    if (address.isEmpty()) {
                        result.error(
                            "invalid_address",
                            "Choose a nearby or paired PC before connecting.",
                            buildState(),
                        )
                        return@setMethodCallHandler
                    }
                    runWithBluetoothPermissions(result) {
                        connectToDevice(address, result)
                    }
                }
                "disconnect" -> {
                    executor.execute {
                        disconnectInternal(clearError = true)
                        runOnUiThread { result.success(buildState()) }
                    }
                }
                "sendBarcode" -> {
                    val barcode = call.argument<String>("barcode")?.trim().orEmpty()
                    if (barcode.isEmpty()) {
                        result.error(
                            "invalid_barcode",
                            "Scan or enter a barcode before sending it to the PC.",
                            buildState(),
                        )
                        return@setMethodCallHandler
                    }
                    runWithBluetoothPermissions(result) {
                        sendBarcode(barcode, result)
                    }
                }
                "startDesktopServer", "stopDesktopServer" -> result.success(buildState())
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        disconnectInternal(clearError = true)
        if (receiverRegistered) {
            unregisterReceiver(discoveryReceiver)
            receiverRegistered = false
        }
        executor.shutdownNow()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) return

        val result = pendingPermissionResult
        val action = pendingPermissionAction
        pendingPermissionResult = null
        pendingPermissionAction = null

        if (grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        ) {
            action?.invoke()
            return
        }

        lastError =
            "Bluetooth permission was denied on this phone. Allow Bluetooth nearby-device access, then try again."
        result?.error("permission_denied", lastError, buildState())
    }

    private fun ensureReceiverRegistered() {
        if (receiverRegistered) return
        val filter =
            IntentFilter().apply {
                addAction(BluetoothAdapter.ACTION_DISCOVERY_STARTED)
                addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
                addAction(BluetoothDevice.ACTION_FOUND)
                addAction(BluetoothDevice.ACTION_BOND_STATE_CHANGED)
            }
        registerReceiver(discoveryReceiver, filter)
        receiverRegistered = true
    }

    private fun runWithBluetoothPermissions(
        result: MethodChannel.Result,
        action: () -> Unit,
    ) {
        val permissions = requiredRuntimePermissions()
        if (permissions.isEmpty() || hasAllPermissions(permissions)) {
            action()
            return
        }

        if (pendingPermissionResult != null) {
            result.error(
                "permission_busy",
                "Finish the current Bluetooth permission request first.",
                buildState(),
            )
            return
        }

        pendingPermissionResult = result
        pendingPermissionAction = action
        ActivityCompat.requestPermissions(this, permissions, permissionRequestCode)
    }

    private fun requiredRuntimePermissions(): Array<String> {
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                arrayOf(
                    Manifest.permission.BLUETOOTH_CONNECT,
                    Manifest.permission.BLUETOOTH_SCAN,
                )
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ->
                arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
            else -> emptyArray()
        }
    }

    private fun hasAllPermissions(permissions: Array<String>): Boolean {
        return permissions.all { permission ->
            ContextCompat.checkSelfPermission(this, permission) ==
                PackageManager.PERMISSION_GRANTED
        }
    }

    @SuppressLint("MissingPermission")
    private fun getPairedDevices(): List<Map<String, Any?>> {
        val adapter = bluetoothAdapter ?: return emptyList()
        val devices = adapter.bondedDevices.orEmpty()
        return devices
            .sortedBy { it.name ?: it.address }
            .map(::deviceToMap)
    }

    @SuppressLint("MissingPermission")
    private fun getDiscoveredDevices(): List<Map<String, Any?>> {
        val adapter = bluetoothAdapter
        if (adapter != null) {
            seedDiscoveredDevicesWithBondedDevices(adapter)
        }
        return discoveredDevices.values
            .sortedBy { it.name ?: it.address }
            .map(::deviceToMap)
    }

    @SuppressLint("MissingPermission")
    private fun startDeviceDiscovery(result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null) {
            lastError = "Bluetooth is not available on this phone."
            result.error("bluetooth_unavailable", lastError, buildState())
            return
        }

        if (!adapter.isEnabled) {
            lastError = "Turn on Bluetooth on the phone before scanning for nearby PCs."
            result.error("bluetooth_off", lastError, buildState())
            return
        }

        discoveredDevices.clear()
        seedDiscoveredDevicesWithBondedDevices(adapter)
        if (adapter.isDiscovering) {
            adapter.cancelDiscovery()
        }

        val started = adapter.startDiscovery()
        isDiscovering = started
        if (started) {
            lastError = null
            result.success(buildState())
        } else {
            lastError =
                "Could not scan for nearby Bluetooth devices. Pair the phone with the Windows PC in Bluetooth settings, then refresh the device list."
            result.error("discovery_failed", lastError, buildState())
        }
    }

    @SuppressLint("MissingPermission")
    private fun seedDiscoveredDevicesWithBondedDevices(adapter: BluetoothAdapter) {
        for (device in adapter.bondedDevices.orEmpty()) {
            val address = device.address ?: continue
            if (address.isNotEmpty()) {
                discoveredDevices[address] = device
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun pairDevice(address: String, result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null) {
            lastError = "Bluetooth is not available on this phone."
            result.error("bluetooth_unavailable", lastError, buildState())
            return
        }

        if (!adapter.isEnabled) {
            lastError = "Turn on Bluetooth on the phone before pairing with the PC."
            result.error("bluetooth_off", lastError, buildState())
            return
        }

        val device = adapter.getRemoteDevice(address)
        discoveredDevices[address] = device

        if (device.bondState == BluetoothDevice.BOND_BONDED) {
            lastError = null
            result.success(buildState())
            return
        }

        if (adapter.isDiscovering) {
            adapter.cancelDiscovery()
        }

        val started = device.createBond()
        if (started) {
            lastError = "Pairing started. Approve the Bluetooth request on the phone and PC, then tap Connect to PC."
            result.success(buildState())
        } else {
            lastError = "Could not start Bluetooth pairing with the selected PC."
            result.error("pair_failed", lastError, buildState())
        }
    }

    @SuppressLint("MissingPermission")
    private fun connectToDevice(address: String, result: MethodChannel.Result) {
        val adapter = bluetoothAdapter
        if (adapter == null) {
            lastError = "Bluetooth is not available on this phone."
            result.error("bluetooth_unavailable", lastError, buildState())
            return
        }

        if (!adapter.isEnabled) {
            lastError = "Turn on Bluetooth on the phone before connecting to the PC."
            result.error("bluetooth_off", lastError, buildState())
            return
        }

        val device = adapter.getRemoteDevice(address)
        discoveredDevices[address] = device

        if (device.bondState != BluetoothDevice.BOND_BONDED) {
            if (adapter.isDiscovering) {
                adapter.cancelDiscovery()
            }
            val pairStarted = device.createBond()
            lastError =
                if (pairStarted) {
                    "Pairing started. Approve the Bluetooth request, then tap Connect to PC again."
                } else {
                    "Pair the selected PC first, then connect from the mobile Barcode page."
                }
            result.error("pair_required", lastError, buildState())
            return
        }

        executor.execute {
            disconnectInternal(clearError = true)

            try {
                if (adapter.isDiscovering) {
                    adapter.cancelDiscovery()
                }

                val socket =
                    device.createRfcommSocketToServiceRecord(bridgeServiceUuid)
                socket.connect()

                activeSocket = socket
                activeDevice = device
                lastError = null

                runOnUiThread { result.success(buildState()) }
            } catch (error: Exception) {
                disconnectInternal(clearError = false)
                lastError =
                    "Could not connect to the selected PC.\n${error.message ?: error.javaClass.simpleName}"
                runOnUiThread {
                    result.error("connect_failed", lastError, buildState())
                }
            }
        }
    }

    private fun sendBarcode(barcode: String, result: MethodChannel.Result) {
        executor.execute {
            val socket = activeSocket
            if (socket == null) {
                lastError = "No PC connection is active yet. Connect the phone to the PC first."
                runOnUiThread { result.error("not_connected", lastError, buildState()) }
                return@execute
            }

            try {
                socket.outputStream.write("$barcode\n".toByteArray(Charsets.UTF_8))
                socket.outputStream.flush()
                lastError = null
                runOnUiThread { result.success(buildState()) }
            } catch (error: IOException) {
                disconnectInternal(clearError = false)
                lastError =
                    "The barcode could not be sent to the PC.\n${error.message ?: error.javaClass.simpleName}"
                runOnUiThread {
                    result.error("send_failed", lastError, buildState())
                }
            }
        }
    }

    private fun disconnectInternal(clearError: Boolean) {
        val socket = activeSocket
        activeSocket = null
        activeDevice = null

        try {
            socket?.close()
        } catch (_: IOException) {
            // Ignore socket close failures during shutdown.
        }

        if (clearError) {
            lastError = null
        }
    }

    @SuppressLint("MissingPermission")
    private fun deviceToMap(device: BluetoothDevice): Map<String, Any?> {
        return mapOf(
            "name" to (device.name ?: "Unknown device"),
            "address" to device.address,
            "isConnected" to (device.address == activeDevice?.address),
            "isBonded" to (device.bondState == BluetoothDevice.BOND_BONDED),
        )
    }

    @SuppressLint("MissingPermission")
    private fun buildState(): Map<String, Any?> {
        val adapter = bluetoothAdapter
        val hasPermission = hasAllPermissions(requiredRuntimePermissions())

        val connectionName = if (hasPermission) activeDevice?.name else null
        val localName = if (hasPermission) adapter?.name else null

        val statusMessage =
            when {
                adapter == null -> "Bluetooth is not available on this phone."
                !adapter.isEnabled ->
                    "Turn on Bluetooth on the phone, then refresh the paired PC list."
                activeSocket != null && activeDevice != null ->
                    "Connected to ${activeDevice?.name ?: "the PC"}. Scan a barcode to send it."
                isDiscovering ->
                    "Refreshing Bluetooth devices. Choose the paired Windows PC when it appears."
                else ->
                    "Pair the Windows PC in Bluetooth settings first, then refresh the device list and connect."
            }

        return mapOf(
            "isSupported" to true,
            "platform" to "android",
            "isBluetoothAvailable" to (adapter != null),
            "isBluetoothEnabled" to (adapter?.isEnabled == true),
            "isServerRunning" to false,
            "isConnected" to (activeSocket != null),
            "isDiscovering" to isDiscovering,
            "connectionName" to connectionName,
            "connectionAddress" to activeDevice?.address,
            "localDeviceName" to localName,
            "localDeviceAddress" to null,
            "serviceUuid" to bridgeServiceUuid.toString(),
            "lastError" to lastError,
            "statusMessage" to statusMessage,
        )
    }

    private fun readBluetoothDevice(intent: Intent): BluetoothDevice? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(
                BluetoothDevice.EXTRA_DEVICE,
                BluetoothDevice::class.java,
            )
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
        }
    }
}
