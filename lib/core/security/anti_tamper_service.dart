import 'dart:io';
import 'package:flutter/foundation.dart';
import '../platform/native_bridge.dart';

/// Security integrity snapshot for anti-tampering checks.
class DeviceIntegrityReport {
  const DeviceIntegrityReport({
    required this.isRootedOrTampered,
    required this.isDebuggerAttached,
    required this.isHardwareKeystoreAvailable,
    required this.flagSecureActive,
    required this.isCharging,
    required this.isDeviceIdle,
    required this.checkedAt,
  });

  final bool isRootedOrTampered;
  final bool isDebuggerAttached;
  final bool isHardwareKeystoreAvailable;
  final bool flagSecureActive;
  final bool isCharging;
  final bool isDeviceIdle;
  final DateTime checkedAt;

  bool get isTrustedEnvironment => !isRootedOrTampered && !isDebuggerAttached;

  bool get canRunIdleCalibration => isCharging && isDeviceIdle;
}

/// Evaluates root status, debugger attachment, Keystore TEE support, and
/// charging/idle conditions used to gate Zero-Drift calibration.
class AntiTamperService {
  AntiTamperService(this._bridge);

  final NativeBridge _bridge;

  Future<DeviceIntegrityReport> evaluate({bool flagSecureActive = false}) async {
    final native = await _bridge.getIntegrityStatus();

    var heuristicRoot = false;
    if (!kIsWeb && Platform.isAndroid) {
      for (final path in const [
        '/system/bin/su',
        '/system/xbin/su',
        '/sbin/su',
        '/system/app/Superuser.apk',
      ]) {
        try {
          if (File(path).existsSync()) {
            heuristicRoot = true;
            break;
          }
        } catch (_) {
          // Ignore sandboxed path exceptions.
        }
      }
    }

    return DeviceIntegrityReport(
      isRootedOrTampered:
          (native['isRooted'] as bool? ?? false) || heuristicRoot,
      isDebuggerAttached:
          (native['isDebuggerAttached'] as bool? ?? false) || kDebugMode,
      isHardwareKeystoreAvailable:
          native['hasHardwareKeystore'] as bool? ?? !kIsWeb,
      flagSecureActive: flagSecureActive,
      isCharging: native['isCharging'] as bool? ?? false,
      isDeviceIdle: native['isDeviceIdle'] as bool? ?? false,
      checkedAt: DateTime.now(),
    );
  }
}
