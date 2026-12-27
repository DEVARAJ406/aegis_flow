import 'dart:convert';
import 'package:aegis_flow/core/pipeline/trust_score_engine.dart';
import 'package:aegis_flow/core/security/peer_link_service.dart';
import 'package:aegis_flow/domain/entities/behavioral_samples.dart';
import 'package:aegis_flow/domain/entities/peer_link_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Offline Peer Link pairing & HMAC security tests', () {
    late PeerLinkService primary;
    late String sharedKey;
    late DiscoveredPeerDevice candidate;

    setUp(() {
      primary = PeerLinkService(localDeviceId: 'af_primary_01');
      sharedKey = primary.generateSharedSessionKey();
      candidate = const DiscoveredPeerDevice(
        deviceId: 'af_companion_01',
        deviceName: 'Trusted Companion',
        rssi: -52,
        pairingCode: '482910',
      );
    });

    test('6-digit pairing confirmation rejects wrong code and accepts exact match',
        () {
      final bad = primary.confirmPairing(
        candidate: candidate,
        userEnteredCode: '000000',
        sharedKeyBase64: sharedKey,
      );
      expect(bad, isNull);
      expect(primary.pairedDevices, isEmpty);

      final good = primary.confirmPairing(
        candidate: candidate,
        userEnteredCode: '482910',
        sharedKeyBase64: sharedKey,
      );
      expect(good, isNotNull);
      expect(primary.pairedDevices.length, 1);
    });

    test('Packet serialization and HMAC-SHA256 verification succeed', () {
      primary.confirmPairing(
        candidate: candidate,
        userEnteredCode: '482910',
        sharedKeyBase64: sharedKey,
      );
      final now = DateTime(2026, 12, 27, 16, 0, 0);
      final packet = primary.buildSignedPacket(
        type: PeerPacketType.statusReport,
        senderIdOverride: candidate.deviceId,
        sharedKeyBase64: sharedKey,
        payload: {
          'trustScore': 92,
          'securityMode': 'active',
          'isFrozen': false,
          'timestamp': now.millisecondsSinceEpoch,
        },
        now: now,
      );

      final rawJson = jsonEncode(packet.toJson());
      final verified = primary.verifyIncomingJson(rawJson, now: now);
      expect(verified.accepted, isTrue);
      expect(verified.packet?.type, PeerPacketType.statusReport);
      expect(verified.packet?.payload['trustScore'], 92);

      // Replayed nonce must be rejected immediately
      final replayed = primary.verifyIncomingJson(rawJson, now: now);
      expect(replayed.accepted, isFalse);
      expect(replayed.reason, contains('Replayed'));
    });

    test('Rejects unsigned, tampered, unknown-sender, and stale spoofed packets',
        () {
      primary.confirmPairing(
        candidate: candidate,
        userEnteredCode: '482910',
        sharedKeyBase64: sharedKey,
      );
      final now = DateTime(2026, 12, 27, 16, 0, 0);

      final valid = primary.buildFreezeCommand(
        sharedKeyBase64: sharedKey,
        senderIdOverride: candidate.deviceId,
        now: now,
      );

      // 1. Unsigned
      final unsignedMap = Map<String, dynamic>.from(valid.toJson())
        ..['signature'] = '';
      expect(primary.verifyIncomingMap(unsignedMap, now: now).accepted, isFalse);

      // 2. Tampered payload
      final tamperedMap = Map<String, dynamic>.from(valid.toJson())
        ..['payload'] = {'reason': 'Injected spoof reason'};
      expect(primary.verifyIncomingMap(tamperedMap, now: now).accepted, isFalse);

      // 3. Unknown sender
      final unknown = primary.buildFreezeCommand(
        sharedKeyBase64: sharedKey,
        senderIdOverride: 'af_attacker_99',
        now: now,
      );
      expect(primary.verifyIncomingMap(unknown.toJson(), now: now).accepted,
          isFalse);

      // 4. Stale timestamp (> 120s old)
      final stale = primary.buildFreezeCommand(
        sharedKeyBase64: sharedKey,
        senderIdOverride: candidate.deviceId,
        now: now.subtract(const Duration(minutes: 5)),
      );
      expect(primary.verifyIncomingMap(stale.toJson(), now: now).accepted,
          isFalse);
    });

    test('Content blindness blocks raw sensor/touch/text fields', () {
      expect(
        PeerLinkService.isPayloadContentBlind({'keystrokes': [90, 120]}),
        isFalse,
      );
      expect(
        PeerLinkService.isPayloadContentBlind({'password': 'secret'}),
        isFalse,
      );
      expect(
        () => primary.buildSignedPacket(
          type: PeerPacketType.statusReport,
          sharedKeyBase64: sharedKey,
          payload: {'accel': [0.1, 9.8, 0.2]},
        ),
        throwsArgumentError,
      );
    });

    test('Verified CMD_FREEZE triggers Emergency Lock on TrustScoreEngine', () {
      primary.confirmPairing(
        candidate: candidate,
        userEnteredCode: '482910',
        sharedKeyBase64: sharedKey,
      );
      final now = DateTime(2026, 12, 27, 16, 0, 0);
      final cmdFreeze = primary.buildFreezeCommand(
        sharedKeyBase64: sharedKey,
        senderIdOverride: candidate.deviceId,
        reason: 'Remote panic freeze',
        now: now,
      );

      final verified = primary.verifyIncomingMap(cmdFreeze.toJson(), now: now);
      expect(verified.accepted, isTrue);

      final engine = TrustScoreEngine(initialScore: 95.0, freezeThreshold: 40.0);
      final lockRes = engine.triggerRemoteFreeze(
        reason: verified.packet!.payload['reason'] as String,
      );
      expect(lockRes.tier, TrustTier.critical);
      expect(lockRes.shouldTriggerEmergencyLock, isTrue);
      expect(lockRes.trustScore, lessThan(40.0));
      expect(engine.isRemoteFreezeActive, isTrue);
    });
  });
}
