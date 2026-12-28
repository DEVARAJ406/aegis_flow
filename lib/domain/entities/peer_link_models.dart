/// Offline Peer Link packet types exchanged exclusively over local BLE / Wi-Fi Direct.
/// Zero raw touch, keystroke, sensor, or text content is ever permitted.
enum PeerPacketType {
  statusReport('STATUS_REPORT'),
  cmdFreeze('CMD_FREEZE'),
  cmdPing('CMD_PING');

  const PeerPacketType(this.wireName);
  final String wireName;

  static PeerPacketType? fromWireName(String? value) {
    for (final t in PeerPacketType.values) {
      if (t.wireName == value) return t;
    }
    return null;
  }
}

/// Encrypted/HMAC-authenticated JSON control packet for Offline Peer Link.
class SignedPeerPacket {
  const SignedPeerPacket({
    required this.type,
    required this.senderId,
    required this.payload,
    required this.timestampMs,
    required this.nonce,
    required this.signature,
  });

  final PeerPacketType type;
  final String senderId;
  final Map<String, dynamic> payload;
  final int timestampMs;
  final String nonce;
  final String signature;

  Map<String, dynamic> toJson() => {
        'type': type.wireName,
        'senderId': senderId,
        'payload': payload,
        'timestamp': timestampMs,
        'nonce': nonce,
        'signature': signature,
      };

  static SignedPeerPacket? fromJson(Map<String, dynamic> json) {
    final type = PeerPacketType.fromWireName(json['type'] as String?);
    final senderId = json['senderId'] as String?;
    final rawPayload = json['payload'];
    final ts = json['timestamp'];
    final nonce = json['nonce'] as String?;
    final sig = json['signature'] as String?;

    if (type == null ||
        senderId == null ||
        senderId.isEmpty ||
        rawPayload is! Map ||
        ts is! num ||
        nonce == null ||
        nonce.isEmpty ||
        sig == null) {
      return null;
    }

    return SignedPeerPacket(
      type: type,
      senderId: senderId,
      payload: Map<String, dynamic>.from(rawPayload),
      timestampMs: ts.toInt(),
      nonce: nonce,
      signature: sig,
    );
  }
}

/// Verification result emitted by `PeerLinkService.handleIncomingPacket`.
class PeerPacketVerificationResult {
  const PeerPacketVerificationResult({
    required this.accepted,
    required this.reason,
    this.packet,
  });

  final bool accepted;
  final String reason;
  final SignedPeerPacket? packet;
}

/// Paired trusted peer stored inside `flutter_secure_storage` (Android Keystore).
class PairedPeerDevice {
  const PairedPeerDevice({
    required this.deviceId,
    required this.deviceName,
    required this.sharedKeyBase64,
    required this.pairedAtIso,
    this.lastSeenIso,
    this.lastKnownTrustScore,
    this.lastKnownFrozen = false,
    this.lastKnownMode = 'active',
  });

  final String deviceId;
  final String deviceName;
  final String sharedKeyBase64;
  final String pairedAtIso;
  final String? lastSeenIso;
  final int? lastKnownTrustScore;
  final bool lastKnownFrozen;
  final String lastKnownMode;

  PairedPeerDevice copyWith({
    String? deviceName,
    String? lastSeenIso,
    int? lastKnownTrustScore,
    bool? lastKnownFrozen,
    String? lastKnownMode,
  }) =>
      PairedPeerDevice(
        deviceId: deviceId,
        deviceName: deviceName ?? this.deviceName,
        sharedKeyBase64: sharedKeyBase64,
        pairedAtIso: pairedAtIso,
        lastSeenIso: lastSeenIso ?? this.lastSeenIso,
        lastKnownTrustScore: lastKnownTrustScore ?? this.lastKnownTrustScore,
        lastKnownFrozen: lastKnownFrozen ?? this.lastKnownFrozen,
        lastKnownMode: lastKnownMode ?? this.lastKnownMode,
      );

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'sharedKeyBase64': sharedKeyBase64,
        'pairedAtIso': pairedAtIso,
        'lastSeenIso': lastSeenIso,
        'lastKnownTrustScore': lastKnownTrustScore,
        'lastKnownFrozen': lastKnownFrozen,
        'lastKnownMode': lastKnownMode,
      };

  factory PairedPeerDevice.fromJson(Map<String, dynamic> json) =>
      PairedPeerDevice(
        deviceId: json['deviceId'] as String,
        deviceName: json['deviceName'] as String? ?? 'Trusted Phone',
        sharedKeyBase64: json['sharedKeyBase64'] as String,
        pairedAtIso: json['pairedAtIso'] as String? ??
            DateTime.now().toIso8601String(),
        lastSeenIso: json['lastSeenIso'] as String?,
        lastKnownTrustScore: (json['lastKnownTrustScore'] as num?)?.toInt(),
        lastKnownFrozen: json['lastKnownFrozen'] as bool? ?? false,
        lastKnownMode: json['lastKnownMode'] as String? ?? 'active',
      );
}

/// Unpaired nearby AegisFlow device returned by local radio discovery or demo mode.
class DiscoveredPeerDevice {
  const DiscoveredPeerDevice({
    required this.deviceId,
    required this.deviceName,
    required this.rssi,
    required this.pairingCode,
  });

  final String deviceId;
  final String deviceName;
  final int rssi;
  final String pairingCode;
}

/// Current Bluetooth / Wi-Fi hardware radio state (read-only check; never auto-enables).
class RadioStatusSnapshot {
  const RadioStatusSnapshot({
    required this.bluetoothSupported,
    required this.bluetoothEnabled,
    required this.bluetoothPermissionsGranted,
    required this.wifiEnabled,
  });

  final bool bluetoothSupported;
  final bool bluetoothEnabled;
  final bool bluetoothPermissionsGranted;
  final bool wifiEnabled;

  bool get readyForOfflineLink =>
      (bluetoothSupported && bluetoothEnabled && bluetoothPermissionsGranted) ||
      wifiEnabled;
}

/// Emergency allowed app preset exposed in Settings.
class EmergencyAppPreset {
  const EmergencyAppPreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.packages,
  });

  final String id;
  final String label;
  final String subtitle;
  final List<String> packages;

  static const List<EmergencyAppPreset> defaults = [
    EmergencyAppPreset(
      id: 'dialer',
      label: 'Phone',
      subtitle: 'Make emergency calls anytime',
      packages: [
        'com.android.dialer',
        'com.google.android.dialer',
        'com.samsung.android.dialer',
        'com.android.emergency',
      ],
    ),
    EmergencyAppPreset(
      id: 'contacts',
      label: 'Contacts',
      subtitle: 'Look up trusted contact numbers',
      packages: [
        'com.android.contacts',
        'com.google.android.contacts',
      ],
    ),
    EmergencyAppPreset(
      id: 'sms',
      label: 'Messages',
      subtitle: 'Send emergency text messages',
      packages: [
        'com.android.mms',
        'com.google.android.apps.messaging',
      ],
    ),
    EmergencyAppPreset(
      id: 'maps',
      label: 'Maps',
      subtitle: 'Find help or directions fast',
      packages: [
        'com.google.android.apps.maps',
      ],
    ),
    EmergencyAppPreset(
      id: 'settings',
      label: 'Settings',
      subtitle: 'Turn Bluetooth or Wi-Fi on/off',
      packages: [
        'com.android.settings',
      ],
    ),
  ];
}
