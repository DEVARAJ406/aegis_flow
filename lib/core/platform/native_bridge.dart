import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';

/// Platform-channel bridge connecting Flutter to AegisFlow's Kotlin layer:
/// - `SensorManager` (accelerometer, gyroscope, orientation @ 25-50 Hz)
/// - `AccessibilityService` event-boundary numerical timing stripping +
///   All-App Emergency Freeze Guard (with `canRetrieveWindowContent="false"`)
/// - `UsageStatsManager`, `SYSTEM_ALERT_WINDOW` overlay permission checks
/// - Offline BLE / Wi-Fi Direct radio state & local peer transport
/// - Foreground monitoring service lifecycle
/// - `FLAG_SECURE` screen-capture lock & Keystore/anti-tamper probes
///
/// Fails gracefully with safe defaults when running on desktop/web/tests.
class NativeBridge {
  NativeBridge();

  static const MethodChannel _method =
      MethodChannel(AppConstants.methodChannelName);
  static const MethodChannel _bleMethod =
      MethodChannel(AppConstants.bleMethodChannelName);
  static const EventChannel _sensorStream =
      EventChannel(AppConstants.sensorEventChannelName);
  static const EventChannel _touchStream =
      EventChannel(AppConstants.touchEventChannelName);
  static const EventChannel _peerStream =
      EventChannel(AppConstants.peerEventChannelName);
  static const EventChannel _bleEventStream =
      EventChannel(AppConstants.bleEventChannelName);

  bool _flagSecureEnabled = false;
  bool get isFlagSecureEnabled => _flagSecureEnabled;

  Future<bool> setFlagSecure(bool enabled) async {
    _flagSecureEnabled = enabled;
    try {
      final result = await _method.invokeMethod<bool>(
        'setFlagSecure',
        {'enabled': enabled},
      );
      return result ?? enabled;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Synchronizes the Emergency Freeze all-app guard with Kotlin's
  /// `AegisFlowAccessibilityService` (keeps zero UI content access).
  Future<bool> syncFreezeGuardState({
    required bool isFrozen,
    required bool isActiveMode,
    required List<String> allowedPackages,
  }) async {
    try {
      final result = await _method.invokeMethod<bool>(
        'syncFreezeGuardState',
        {
          'isFrozen': isFrozen,
          'isActiveMode': isActiveMode,
          'allowedPackages': allowedPackages,
        },
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> startForegroundMonitor({required int samplingHz}) async {
    try {
      final result = await _method.invokeMethod<bool>(
        'startMonitoringService',
        {'samplingHz': samplingHz},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> stopForegroundMonitor() async {
    try {
      final result = await _method.invokeMethod<bool>('stopMonitoringService');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> updateSamplingRate(int samplingHz) async {
    try {
      final result = await _method.invokeMethod<bool>(
        'updateSamplingRate',
        {'samplingHz': samplingHz},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<Map<String, dynamic>> getIntegrityStatus() async {
    try {
      final result = await _method.invokeMapMethod<String, dynamic>(
        'getIntegrityStatus',
      );
      return result ?? <String, dynamic>{};
    } on MissingPluginException {
      return <String, dynamic>{
        'isRooted': false,
        'isDebuggerAttached': kDebugMode,
        'hasHardwareKeystore': false,
        'isCharging': true,
        'isDeviceIdle': false,
      };
    } on PlatformException {
      return <String, dynamic>{};
    }
  }

  Future<Map<String, bool>> checkPermissionStatuses() async {
    try {
      final result = await _method.invokeMapMethod<String, bool>(
        'checkPermissions',
      );
      return result ?? const <String, bool>{};
    } on MissingPluginException {
      return const <String, bool>{
        'usageAccess': false,
        'sensors': true,
        'notifications': true,
        'overlay': false,
        'accessibility': false,
      };
    } on PlatformException {
      return const <String, bool>{};
    }
  }

  Future<void> openSystemPermissionScreen(String type) async {
    try {
      await _method.invokeMethod<void>('openPermissionSettings', {'type': type});
    } on MissingPluginException {
      // No-op outside Android runtime.
    } on PlatformException {
      // No-op if intent unavailable.
    }
  }

  Future<Map<String, bool>> getRadioStatus() async {
    try {
      final result = await _method.invokeMapMethod<String, bool>(
        'getRadioStatus',
      );
      return result ?? const <String, bool>{};
    } on MissingPluginException {
      return const <String, bool>{
        'bluetoothSupported': true,
        'bluetoothEnabled': true,
        'bluetoothPermissions': true,
        'wifiEnabled': true,
      };
    } on PlatformException {
      return const <String, bool>{};
    }
  }

  Future<bool> startPeerAdvertising({
    required String deviceId,
    required String deviceName,
  }) async {
    try {
      final result = await _method.invokeMethod<bool>(
        'startPeerAdvertising',
        {'deviceId': deviceId, 'deviceName': deviceName},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> stopPeerAdvertising() async {
    try {
      final result = await _method.invokeMethod<bool>('stopPeerAdvertising');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> startPeerDiscovery() async {
    try {
      final result = await _method.invokeMethod<bool>('startPeerDiscovery');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> stopPeerDiscovery() async {
    try {
      final result = await _method.invokeMethod<bool>('stopPeerDiscovery');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> broadcastPeerPacket(String jsonPacket) async {
    try {
      final result = await _method.invokeMethod<bool>(
        'broadcastPeerPacket',
        {'packet': jsonPacket},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Stream<Map<String, dynamic>> inertialEvents() {
    try {
      return _sensorStream
          .receiveBroadcastStream()
          .map((event) => Map<String, dynamic>.from(event as Map))
          .handleError((_) {});
    } catch (_) {
      return const Stream<Map<String, dynamic>>.empty();
    }
  }

  Stream<Map<String, dynamic>> numericalTouchEvents() {
    try {
      return _touchStream
          .receiveBroadcastStream()
          .map((event) => Map<String, dynamic>.from(event as Map))
          .handleError((_) {});
    } catch (_) {
      return const Stream<Map<String, dynamic>>.empty();
    }
  }

  Future<List<Map<String, String>>> getInstalledApps() async {
    try {
      final raw = await _method.invokeListMethod<dynamic>('getInstalledApps');
      if (raw == null) return const [];
      return raw
          .map((item) {
            final map = Map<dynamic, dynamic>.from(item as Map);
            return <String, String>{
              'packageName': (map['packageName'] ?? '').toString(),
              'label': (map['label'] ?? '').toString(),
            };
          })
          .where((e) => (e['packageName'] ?? '').isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  Future<Map<String, dynamic>> startBleGattServer() async {
    try {
      final result = await _bleMethod.invokeMapMethod<String, dynamic>(
        'startGattServer',
      );
      return result ??
          const <String, dynamic>{
            'ok': false,
            'message': 'Could not start Bluetooth server.',
          };
    } on MissingPluginException {
      return const <String, dynamic>{
        'ok': false,
        'message': 'Bluetooth server is available on Android phones.',
      };
    } on PlatformException catch (e) {
      return <String, dynamic>{
        'ok': false,
        'message': e.message ?? 'Bluetooth error.',
      };
    }
  }

  Future<bool> stopBleGattServer() async {
    try {
      final result = await _bleMethod.invokeMethod<bool>('stopGattServer');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> isBleGattServerRunning() async {
    try {
      final result = await _bleMethod.invokeMethod<bool>('isBleServerRunning');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Stream<Map<String, dynamic>> bleFreezeEvents() {
    try {
      return _bleEventStream
          .receiveBroadcastStream()
          .map((event) => Map<String, dynamic>.from(event as Map))
          .handleError((_) {});
    } catch (_) {
      return const Stream<Map<String, dynamic>>.empty();
    }
  }

  Stream<Map<String, dynamic>> peerEvents() {
    try {
      return _peerStream
          .receiveBroadcastStream()
          .map((event) => Map<String, dynamic>.from(event as Map))
          .handleError((_) {});
    } catch (_) {
      return const Stream<Map<String, dynamic>>.empty();
    }
  }
}
