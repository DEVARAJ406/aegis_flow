import 'package:aegis_flow/core/constants/app_constants.dart';
import 'package:aegis_flow/core/pipeline/behavioral_pipeline.dart';
import 'package:aegis_flow/core/pipeline/trust_score_engine.dart';
import 'package:aegis_flow/core/security/crypto_service.dart';
import 'package:aegis_flow/domain/entities/behavioral_samples.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CryptoService hardening tests', () {
    test('PBKDF2 salted PIN hash verifies true and rejects wrong PIN', () {
      final salt = CryptoService.generateSalt();
      final hash = CryptoService.hashSecret('482915', salt);
      expect(CryptoService.verifySecret('482915', salt, hash), isTrue);
      expect(CryptoService.verifySecret('482916', salt, hash), isFalse);
      expect(CryptoService.constantTimeEquals(hash, hash), isTrue);
      expect(CryptoService.constantTimeEquals(hash, 'bad'), isFalse);
    });

    test('Ephemeral feature buffer zeroing wipes sensitive vectors', () {
      final buf = <double>[1.2, 3.4, 5.6, 7.8];
      CryptoService.zeroDoubles(buf);
      expect(buf.every((v) => v == 0.0), isTrue);
    });
  });

  group('TrustScoreEngine EWMA, hysteresis, grace timer & threshold tests', () {
    test('Maintains high trust for normal owner authenticity scores', () {
      final engine = TrustScoreEngine(initialScore: 92.0);
      final res = engine.update(
        rawAuthenticityScore: 0.94,
        mode: SecurityMode.active,
        snatchSpikeDetected: false,
        motionLockEnabled: true,
        guestModeActive: false,
      );
      expect(res.trustScore, greaterThan(85.0));
      expect(res.tier, TrustTier.high);
      expect(res.shouldTriggerEmergencyLock, isFalse);
    });

    test('Snatch-and-run spike triggers immediate Emergency Freeze Lock', () {
      final engine = TrustScoreEngine(initialScore: 94.0);
      final res = engine.update(
        rawAuthenticityScore: 0.08,
        mode: SecurityMode.active,
        snatchSpikeDetected: true,
        motionLockEnabled: true,
        guestModeActive: false,
      );
      expect(res.trustScore, lessThan(AppConstants.criticalRiskThreshold));
      expect(res.tier, TrustTier.critical);
      expect(res.shouldTriggerEmergencyLock, isTrue);
      expect(res.samplingHz, AppConstants.elevatedSamplingHz);
    });

    test('Custom Freeze Trigger Score slider (20..70) controls lock boundary',
        () {
      final engine = TrustScoreEngine(
        initialScore: 60.0,
        freezeThreshold: 58.0,
        gracePeriod: Duration.zero,
      );
      // Drop below custom threshold 58 -> immediate critical lock
      final res1 = engine.update(
        rawAuthenticityScore: 0.45,
        mode: SecurityMode.active,
        snatchSpikeDetected: false,
        motionLockEnabled: false,
        guestModeActive: false,
      );
      expect(res1.trustScore, lessThan(58.0));
      // Second consecutive tick confirms hysteresis transition
      final res2 = engine.update(
        rawAuthenticityScore: 0.45,
        mode: SecurityMode.active,
        snatchSpikeDetected: false,
        motionLockEnabled: false,
        guestModeActive: false,
      );
      expect(res2.tier, TrustTier.critical);
      expect(res2.shouldTriggerEmergencyLock, isTrue);
      expect(TrustScoreEngine.tierLabelForScore(52, 58), 'Freeze Triggered');
      expect(TrustScoreEngine.tierLabelForScore(62, 58), 'Elevated Risk');
      expect(TrustScoreEngine.tierLabelForScore(82, 58), 'High Trust');
    });

    test('Custom grace timer (30s / 1m / 5m / 10m) delays freeze until expiry',
        () {
      for (final sec in const [30, 60, 300, 600]) {
        final t0 = DateTime(2026, 12, 27, 12, 0, 0);
        final engine = TrustScoreEngine(
          initialScore: 35.0,
          freezeThreshold: 45.0,
          gracePeriod: Duration(seconds: sec),
        );

        // First breach starts countdown — must NOT lock yet
        final duringStart = engine.update(
          rawAuthenticityScore: 0.25,
          mode: SecurityMode.active,
          snatchSpikeDetected: false,
          motionLockEnabled: false,
          guestModeActive: false,
          now: t0,
        );
        expect(duringStart.graceTimerActive, isTrue);
        expect(duringStart.graceRemainingSeconds, sec);
        expect(duringStart.shouldTriggerEmergencyLock, isFalse);

        // Halfway through grace window — still elevated countdown
        final halfway = engine.update(
          rawAuthenticityScore: 0.25,
          mode: SecurityMode.active,
          snatchSpikeDetected: false,
          motionLockEnabled: false,
          guestModeActive: false,
          now: t0.add(Duration(seconds: sec ~/ 2)),
        );
        expect(halfway.graceTimerActive, isTrue);
        expect(halfway.shouldTriggerEmergencyLock, isFalse);

        // After full grace period elapses — triggers Emergency Freeze Lock
        final expired = engine.update(
          rawAuthenticityScore: 0.25,
          mode: SecurityMode.active,
          snatchSpikeDetected: false,
          motionLockEnabled: false,
          guestModeActive: false,
          now: t0.add(Duration(seconds: sec + 1)),
        );
        expect(expired.graceTimerActive, isFalse);
        expect(expired.tier, TrustTier.critical);
        expect(expired.shouldTriggerEmergencyLock, isTrue);
      }
    });

    test('Learning mode never triggers auto-lock even on low score', () {
      final engine = TrustScoreEngine(initialScore: 80.0);
      final res = engine.update(
        rawAuthenticityScore: 0.05,
        mode: SecurityMode.learning,
        snatchSpikeDetected: true,
        motionLockEnabled: true,
        guestModeActive: false,
      );
      expect(res.shouldTriggerEmergencyLock, isFalse);
    });

    test('Guest mode isolates owner trust score from foreign patterns', () {
      final engine = TrustScoreEngine(initialScore: 93.0);
      final res = engine.update(
        rawAuthenticityScore: 0.05,
        mode: SecurityMode.active,
        snatchSpikeDetected: true,
        motionLockEnabled: true,
        guestModeActive: true,
      );
      expect(res.trustScore, 93.0);
      expect(res.tier, TrustTier.high);
      expect(res.shouldTriggerEmergencyLock, isFalse);
    });
  });

  group('ZeroDriftAdapter confidence-gating tests', () {
    test('Blocks low-trust adversarial poisoning windows and enforces FIFO cap',
        () async {
      final pipeline = BehavioralPipeline();
      await pipeline.initializeAndEnroll();

      final poisoned = pipeline.adapter.evaluateAndBuffer(
        featureVector: List<double>.filled(AppConstants.featureVectorSize, 9.0),
        trustScore: 52.0,
        guestModeActive: false,
        isCharging: true,
        isDeviceIdle: true,
        normalizer: pipeline.normalizer,
      );
      expect(poisoned.accepted, isFalse);
      expect(pipeline.adapter.rejectedTotal, 1);

      for (var i = 0; i < AppConstants.replayBufferCapacity + 10; i++) {
        pipeline.adapter.evaluateAndBuffer(
          featureVector:
              List<double>.filled(AppConstants.featureVectorSize, 1.0),
          trustScore: 94.0,
          guestModeActive: false,
          isCharging: false,
          isDeviceIdle: false,
          normalizer: pipeline.normalizer,
        );
      }
      expect(
        pipeline.adapter.replayBufferCount,
        AppConstants.replayBufferCapacity,
      );
      pipeline.dispose();
    });
  });

  group('Full 8-stage pipeline end-to-end tests', () {
    test('Differentiates Normal Owner from Snatch-and-Run spike', () async {
      final pipeline = BehavioralPipeline();
      await pipeline.initializeAndEnroll();

      pipeline.ingestSimulatedBurst(SimulationScenario.normalOwner);
      final ownerSnap = await pipeline.runCycle(
        mode: SecurityMode.active,
        motionLockEnabled: true,
        guestModeActive: false,
        isCharging: false,
        isDeviceIdle: false,
      );
      expect(ownerSnap.rawAuthenticityScore, greaterThan(0.65));
      expect(ownerSnap.trustScore, greaterThan(70.0));

      pipeline.ingestSimulatedBurst(SimulationScenario.snatchAndRun);
      final snatchSnap = await pipeline.runCycle(
        mode: SecurityMode.active,
        motionLockEnabled: true,
        guestModeActive: false,
        isCharging: false,
        isDeviceIdle: false,
      );
      expect(snatchSnap.snatchSpikeDetected, isTrue);
      expect(snatchSnap.trustScore, lessThan(ownerSnap.trustScore));
      pipeline.dispose();
    });
  });
}
