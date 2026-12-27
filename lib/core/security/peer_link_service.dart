import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import '../../domain/entities/peer_link_models.dart';
import '../constants/app_constants.dart';
import 'crypto_service.dart';

/// Option A: Offline Peer Link service (BLE / Wi-Fi Direct control plane).
///
/// Privacy & cryptographic guarantees:
/// - **Zero cloud servers / zero `INTERNET` permission.**
/// - **Strict content blindness:** rejects any packet containing raw touch,
///   keystroke, inertial sensor, password, text, or GPS fields.
/// - **HMAC-SHA256 authentication** with per-pair 256-bit shared session keys
///   stored inside `flutter_secure_storage` (Android Keystore).
/// - **Constant-time verification + nonce replay protection + 120s skew cap.**
/// - **Explicit 6-digit pairing-code confirmation.**
class PeerLinkService {
  PeerLinkService({
    String? localDeviceId,
    Random? random,
  })  : localDeviceId = localDeviceId ?? _generateDeviceId(random),
        _rng = random ?? Random.secure();

  final String localDeviceId;
  final Random _rng;

  final List<PairedPeerDevice> _pairedDevices = [];
  final Set<String> _seenNonces = <String>{};

  static const Set<String> _forbiddenPayloadKeys = {
    'keystroke',
    'keystrokes',
    'dwell',
    'flight',
    'touch',
    'touches',
    'sensor',
    'sensors',
    'accel',
    'gyro',
    'password',
    'pin',
    'text',
    'message',
    'clipboard',
    'gps',
    'lat',
    'lng',
    'location',
    'screenshot',
  };

  static String _generateDeviceId(Random? rng) {
    final r = rng ?? Random.secure();
    const chars = '0123456789abcdef';
    final buf = StringBuffer('af_');
    for (var i = 0; i < 10; i++) {
      buf.write(chars[r.nextInt(chars.length)]);
    }
    return buf.toString();
  }

  List<PairedPeerDevice> get pairedDevices =>
      List<PairedPeerDevice>.unmodifiable(_pairedDevices);

  void loadPairedDevices(List<PairedPeerDevice> devices) {
    _pairedDevices
      ..clear()
      ..addAll(devices);
  }

  /// Generates a 6-digit numeric pairing confirmation code.
  String generatePairingCode() {
    final code = _rng.nextInt(900000) + 100000;
    return code.toString();
  }

  /// Generates a cryptographically secure 256-bit shared session key (Base64Url).
  String generateSharedSessionKey() => CryptoService.generateSalt(lengthBytes: 32);

  /// Confirms pairing after the user verifies the matching 6-digit code.
  PairedPeerDevice? confirmPairing({
    required DiscoveredPeerDevice candidate,
    required String userEnteredCode,
    String? sharedKeyBase64,
  }) {
    if (!CryptoService.constantTimeEquals(
      candidate.pairingCode.trim(),
      userEnteredCode.trim(),
    )) {
      return null;
    }

    final existingIdx =
        _pairedDevices.indexWhere((d) => d.deviceId == candidate.deviceId);
    final paired = PairedPeerDevice(
      deviceId: candidate.deviceId,
      deviceName: candidate.deviceName,
      sharedKeyBase64: sharedKeyBase64 ?? generateSharedSessionKey(),
      pairedAtIso: DateTime.now().toIso8601String(),
      lastSeenIso: DateTime.now().toIso8601String(),
    );
    if (existingIdx >= 0) {
      _pairedDevices[existingIdx] = paired;
    } else {
      _pairedDevices.add(paired);
    }
    return paired;
  }

  void unpairDevice(String deviceId) {
    _pairedDevices.removeWhere((d) => d.deviceId == deviceId);
  }

  void updatePeerStatus({
    required String deviceId,
    required int trustScore,
    required String securityMode,
    required bool isFrozen,
  }) {
    final idx = _pairedDevices.indexWhere((d) => d.deviceId == deviceId);
    if (idx < 0) return;
    _pairedDevices[idx] = _pairedDevices[idx].copyWith(
      lastSeenIso: DateTime.now().toIso8601String(),
      lastKnownTrustScore: trustScore,
      lastKnownMode: securityMode,
      lastKnownFrozen: isFrozen,
    );
  }

  /// Validates that [payload] contains zero raw behavioral/text/location keys.
  static bool isPayloadContentBlind(Map<String, dynamic> payload) {
    for (final key in payload.keys) {
      if (_forbiddenPayloadKeys.contains(key.toLowerCase())) {
        return false;
      }
    }
    return true;
  }

  /// Canonical message string authenticated with HMAC-SHA256.
  static String _canonicalBody({
    required PeerPacketType type,
    required String senderId,
    required Map<String, dynamic> payload,
    required int timestampMs,
    required String nonce,
  }) {
    final sortedKeys = payload.keys.toList()..sort();
    final canonicalMap = <String, dynamic>{
      for (final k in sortedKeys) k: payload[k],
    };
    return '${type.wireName}|$senderId|$timestampMs|$nonce|${jsonEncode(canonicalMap)}';
  }

  /// Computes Base64Url HMAC-SHA256 signature for a control packet.
  static String computeHmac({
    required String sharedKeyBase64,
    required PeerPacketType type,
    required String senderId,
    required Map<String, dynamic> payload,
    required int timestampMs,
    required String nonce,
  }) {
    final keyBytes = base64Url.decode(sharedKeyBase64);
    final body = utf8.encode(
      _canonicalBody(
        type: type,
        senderId: senderId,
        payload: payload,
        timestampMs: timestampMs,
        nonce: nonce,
      ),
    );
    final hmac = Hmac(sha256, keyBytes);
    final digest = hmac.convert(body).bytes;
    return base64UrlEncode(digest);
  }

  /// Creates and signs a `STATUS_REPORT`, `CMD_FREEZE`, or `CMD_PING` packet.
  SignedPeerPacket buildSignedPacket({
    required PeerPacketType type,
    required String sharedKeyBase64,
    required Map<String, dynamic> payload,
    String? senderIdOverride,
    DateTime? now,
    String? nonceOverride,
  }) {
    if (!isPayloadContentBlind(payload)) {
      throw ArgumentError(
        'Blocked non-compliant payload: raw behavioral or text data cannot be transmitted.',
      );
    }

    final sender = senderIdOverride ?? localDeviceId;
    final tsMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final nonce = nonceOverride ?? CryptoService.generateSalt(lengthBytes: 12);
    final sig = computeHmac(
      sharedKeyBase64: sharedKeyBase64,
      type: type,
      senderId: sender,
      payload: payload,
      timestampMs: tsMs,
      nonce: nonce,
    );

    return SignedPeerPacket(
      type: type,
      senderId: sender,
      payload: payload,
      timestampMs: tsMs,
      nonce: nonce,
      signature: sig,
    );
  }

  /// Convenience builder for `STATUS_REPORT`.
  SignedPeerPacket buildStatusReport({
    required String sharedKeyBase64,
    required int trustScore,
    required String securityMode,
    required bool isFrozen,
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return buildSignedPacket(
      type: PeerPacketType.statusReport,
      sharedKeyBase64: sharedKeyBase64,
      payload: {
        'trustScore': trustScore.clamp(0, 100),
        'securityMode': securityMode,
        'isFrozen': isFrozen,
        'timestamp': ts,
      },
      now: now,
    );
  }

  /// Convenience builder for `CMD_FREEZE`.
  SignedPeerPacket buildFreezeCommand({
    required String sharedKeyBase64,
    String? senderIdOverride,
    String reason = 'Trusted peer emergency freeze',
    DateTime? now,
  }) {
    return buildSignedPacket(
      type: PeerPacketType.cmdFreeze,
      sharedKeyBase64: sharedKeyBase64,
      senderIdOverride: senderIdOverride,
      payload: {'reason': reason},
      now: now,
    );
  }

  /// Convenience builder for `CMD_PING`.
  SignedPeerPacket buildPing({
    required String sharedKeyBase64,
    DateTime? now,
  }) {
    return buildSignedPacket(
      type: PeerPacketType.cmdPing,
      sharedKeyBase64: sharedKeyBase64,
      payload: {'ping': true},
      now: now,
    );
  }

  /// Verifies an incoming JSON packet string before invoking any state change.
  PeerPacketVerificationResult verifyIncomingJson(
    String rawJson, {
    DateTime? now,
  }) {
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    } catch (_) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Malformed JSON packet',
      );
    }
    return verifyIncomingMap(decoded, now: now);
  }

  PeerPacketVerificationResult verifyIncomingMap(
    Map<String, dynamic> map, {
    DateTime? now,
  }) {
    final packet = SignedPeerPacket.fromJson(map);
    if (packet == null) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Invalid packet schema or missing signature',
      );
    }

    if (packet.signature.isEmpty) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Unsigned packet rejected',
      );
    }

    if (!isPayloadContentBlind(packet.payload)) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Privacy violation: forbidden raw telemetry field rejected',
      );
    }

    final peer = _pairedDevices
        .where((d) => d.deviceId == packet.senderId)
        .firstOrNull;
    if (peer == null) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Unknown / unpaired sender rejected',
      );
    }

    // Check clock skew / stale replay window.
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    const maxSkewMs = AppConstants.peerPacketMaxSkewSeconds * 1000;
    if ((nowMs - packet.timestampMs).abs() > maxSkewMs) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Stale packet rejected (timestamp outside window)',
      );
    }

    if (_seenNonces.contains(packet.nonce)) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Replayed nonce rejected',
      );
    }

    // Constant-time HMAC-SHA256 verification.
    final expectedSig = computeHmac(
      sharedKeyBase64: peer.sharedKeyBase64,
      type: packet.type,
      senderId: packet.senderId,
      payload: packet.payload,
      timestampMs: packet.timestampMs,
      nonce: packet.nonce,
    );

    if (!CryptoService.constantTimeEquals(packet.signature, expectedSig)) {
      return const PeerPacketVerificationResult(
        accepted: false,
        reason: 'Invalid HMAC signature — spoofed or tampered packet rejected',
      );
    }

    // Record nonce (bounded set to avoid unbounded growth).
    if (_seenNonces.length > 512) {
      _seenNonces.clear();
    }
    _seenNonces.add(packet.nonce);

    return PeerPacketVerificationResult(
      accepted: true,
      reason: 'Authenticated ${packet.type.wireName} from ${peer.deviceName}',
      packet: packet,
    );
  }
}
