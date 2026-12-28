import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../providers/aegis_providers.dart';

/// Offline Bluetooth (BLE) Remote Freeze Screen.
///
/// Works 100% offline with zero internet required:
/// - **Owner Phone mode:** Starts the native Kotlin GATT Server so a trusted
///   phone can connect and send a freeze command.
/// - **Trusted Phone mode:** Uses `flutter_blue_plus` to find the Owner Phone,
///   connect over Bluetooth, and tap the big **Freeze Owner Phone** button.
class BleRemoteScreen extends ConsumerStatefulWidget {
  const BleRemoteScreen({super.key});

  @override
  ConsumerState<BleRemoteScreen> createState() => _BleRemoteScreenState();
}

class _BleRemoteScreenState extends ConsumerState<BleRemoteScreen> {
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;

  bool _isScanning = false;
  bool _isConnecting = false;
  bool _isSending = false;
  List<ScanResult> _results = const [];

  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _freezeCharacteristic;
  String _statusMessage = 'Turn on Bluetooth to find or protect a phone nearby.';

  @override
  void dispose() {
    unawaited(_scanSub?.cancel());
    unawaited(_connSub?.cancel());
    unawaited(FlutterBluePlus.stopScan());
    super.dispose();
  }

  Future<bool> _ensureBlePermissions() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.locationWhenInUse,
    ].request();

    final scanOk = statuses[Permission.bluetoothScan]?.isGranted ?? false;
    final connectOk = statuses[Permission.bluetoothConnect]?.isGranted ?? false;
    final advOk = statuses[Permission.bluetoothAdvertise]?.isGranted ?? false;
    final locOk = statuses[Permission.locationWhenInUse]?.isGranted ?? false;

    // Android 12+ needs scan/connect/advertise; Android 10-11 uses location.
    final ok = (scanOk && connectOk) || locOk || advOk;
    if (!ok && mounted) {
      setState(() {
        _statusMessage = 'Please allow Bluetooth permissions to continue.';
      });
    }
    return ok;
  }

  Future<void> _toggleOwnerReceiver(bool enable) async {
    final controller = ref.read(aegisProvider.notifier);
    if (enable) {
      final ok = await _ensureBlePermissions();
      if (!ok) return;
      await controller.startOwnerBleServer();
    } else {
      await controller.stopOwnerBleServer();
    }
  }

  Future<void> _startScan() async {
    final ok = await _ensureBlePermissions();
    if (!ok) return;

    try {
      final supported = await FlutterBluePlus.isSupported;
      if (!supported) {
        setState(() {
          _statusMessage = 'Bluetooth LE is not supported on this phone.';
        });
        return;
      }

      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        setState(() {
          _statusMessage = 'Please turn on Bluetooth in your phone settings.';
        });
        return;
      }

      await _scanSub?.cancel();
      setState(() {
        _results = const [];
        _isScanning = true;
        _statusMessage = 'Looking for a nearby Owner Phone...';
      });

      _scanSub = FlutterBluePlus.scanResults.listen((list) {
        if (!mounted) return;
        setState(() => _results = list);
      });

      await FlutterBluePlus.startScan(
        withServices: [Guid(AppConstants.bleFreezeServiceUuid)],
        timeout: const Duration(seconds: 10),
      );

      if (mounted) {
        setState(() {
          _isScanning = false;
          _statusMessage = _results.isEmpty
              ? 'No Owner Phone found yet. Make sure the other phone has "Ready to Receive Freeze" turned on.'
              : 'Found ${_results.length} nearby phone(s). Tap Connect.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _statusMessage = 'Could not scan over Bluetooth. Check Bluetooth is on.';
      });
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    await FlutterBluePlus.stopScan();
    setState(() {
      _isScanning = false;
      _isConnecting = true;
      _statusMessage = 'Connecting to ${_displayName(device)}...';
    });

    try {
      await device.connect(
        autoConnect: false,
        timeout: const Duration(seconds: 12),
      );

      await _connSub?.cancel();
      _connSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected && mounted) {
          setState(() {
            _connectedDevice = null;
            _freezeCharacteristic = null;
            _statusMessage = 'Disconnected from Owner Phone.';
          });
        }
      });

      final services = await device.discoverServices();
      BluetoothCharacteristic? foundChar;
      final targetService = Guid(AppConstants.bleFreezeServiceUuid);
      final targetChar = Guid(AppConstants.bleFreezeCharacteristicUuid);

      for (final svc in services) {
        if (svc.uuid == targetService) {
          for (final ch in svc.characteristics) {
            if (ch.uuid == targetChar) {
              foundChar = ch;
              break;
            }
          }
        }
      }

      if (foundChar == null) {
        await device.disconnect();
        if (!mounted) return;
        setState(() {
          _isConnecting = false;
          _statusMessage = 'Connected phone is not running AegisFlow receiver.';
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _connectedDevice = device;
        _freezeCharacteristic = foundChar;
        _isConnecting = false;
        _statusMessage =
            'Connected to ${_displayName(device)}. Ready to freeze.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _statusMessage = 'Could not connect. Move closer and try again.';
      });
    }
  }

  Future<void> _disconnect() async {
    try {
      await _connectedDevice?.disconnect();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _connectedDevice = null;
      _freezeCharacteristic = null;
      _statusMessage = 'Disconnected.';
    });
  }

  Future<void> _sendFreezeCommand() async {
    final ch = _freezeCharacteristic;
    if (ch == null) return;

    setState(() => _isSending = true);
    try {
      final payload = utf8.encode('FREEZE');
      await ch.write(payload, withoutResponse: false);
      unawaited(HapticFeedback.heavyImpact());
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _statusMessage = 'Freeze command sent! The Owner Phone is now locked.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Freeze command sent over Bluetooth.'),
          backgroundColor: AppColors.criticalRed,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _statusMessage = 'Could not send freeze command. Please reconnect.';
      });
    }
  }

  String _displayName(BluetoothDevice device) {
    final name = device.platformName.trim();
    return name.isNotEmpty ? name : 'AegisFlow Phone (${device.remoteId.str})';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aegisProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trusted Remote Control'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // Simple offline banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.deepNavy,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.bluetooth_rounded,
                      color: AppColors.cyberCyan, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Offline Bluetooth Freeze',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Works nearby with no internet. Lock the Owner Phone if it is taken or misused.',
                          style: TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // DEVICE 1: Owner Phone Receiver
            const Text(
              'If This Is the Owner Phone',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Card(
              child: SwitchListTile(
                secondary: Icon(
                  state.bleServerRunning
                      ? Icons.bluetooth_connected_rounded
                      : Icons.bluetooth_disabled_rounded,
                  color: state.bleServerRunning
                      ? AppColors.safeEmerald
                      : AppColors.lightTextMuted,
                ),
                title: const Text(
                  'Ready to Receive Freeze',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  state.bleServerMessage,
                  style: const TextStyle(fontSize: 12),
                ),
                value: state.bleServerRunning,
                onChanged: _toggleOwnerReceiver,
              ),
            ),
            const SizedBox(height: 22),

            // DEVICE 2: Trusted Phone Controller
            const Text(
              'If This Is a Trusted Phone',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _statusMessage,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_connectedDevice == null) ...[
                      ElevatedButton.icon(
                        onPressed:
                            (_isScanning || _isConnecting) ? null : _startScan,
                        icon: (_isScanning || _isConnecting)
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search_rounded),
                        label: Text(
                          _isScanning
                              ? 'Searching...'
                              : _isConnecting
                                  ? 'Connecting...'
                                  : 'Find Owner Phone',
                        ),
                      ),
                      if (_results.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        for (final r in _results)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                            child: ListTile(
                              leading: const Icon(Icons.smartphone_rounded,
                                  color: AppColors.trustBlue),
                              title: Text(
                                _displayName(r.device),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text('Signal: ${r.rssi} dBm'),
                              trailing: FilledButton(
                                onPressed: _isConnecting
                                    ? null
                                    : () => _connectToDevice(r.device),
                                child: const Text('Connect'),
                              ),
                            ),
                          ),
                      ],
                    ] else ...[
                      Row(
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              color: AppColors.safeEmerald),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Connected: ${_displayName(_connectedDevice!)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _disconnect,
                            child: const Text('Disconnect'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // BIG, CLEAR FREEZE OWNER PHONE BUTTON
                      SizedBox(
                        width: double.infinity,
                        height: 62,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.criticalRed,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: _isSending ? null : _sendFreezeCommand,
                          icon: _isSending
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.ac_unit_rounded, size: 26),
                          label: Text(
                            _isSending ? 'Freezing...' : 'Freeze Owner Phone',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Tip: On the frozen Owner Phone, unlock using Owner PIN or Fingerprint/Face ID.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
