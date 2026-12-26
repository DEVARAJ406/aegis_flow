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

  group('TrustScoreEngine EWMA & hysteresis tests', () {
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
