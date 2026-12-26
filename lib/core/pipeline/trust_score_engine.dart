import '../../domain/entities/behavioral_samples.dart';
import '../constants/app_constants.dart';

/// Output from Stage 6 & Stage 7 (Trust Score Engine + Risk-Based Action).
class TrustUpdateResult {
  const TrustUpdateResult({
    required this.trustScore,
    required this.tier,
    required this.samplingHz,
    required this.recommendedAction,
    required this.shouldTriggerEmergencyLock,
    required this.shouldPromptStepUp,
  });

  final double trustScore;
  final TrustTier tier;
  final int samplingHz;
  final String recommendedAction;
  final bool shouldTriggerEmergencyLock;
  final bool shouldPromptStepUp;
}

/// Stage 6 & 7 — Trust Score Engine with EWMA smoothing & temporal hysteresis.
///
/// Prevents false alarms from brief interruptions (e.g., typing one-handed)
/// while reacting rapidly to genuine impostor takeovers or snatch-and-run spikes.
class TrustScoreEngine {
  TrustScoreEngine({
    double initialScore = 94.0,
  }) : _score = initialScore;

  double _score;
  TrustTier _tier = TrustTier.high;
  int _consecutiveBreachCount = 0;
  int _consecutiveRecoverCount = 0;

  double get score => _score;
  TrustTier get tier => _tier;

  TrustUpdateResult update({
    required double rawAuthenticityScore, // s_t in [0, 1]
    required SecurityMode mode,
    required bool snatchSpikeDetected,
    required bool motionLockEnabled,
    required bool guestModeActive,
  }) {
    final targetPercent = (rawAuthenticityScore * 100.0).clamp(0.0, 100.0);

    // Guest mode shields the Owner Trust Score from guest interaction patterns.
    if (guestModeActive) {
      return TrustUpdateResult(
        trustScore: _score,
        tier: _tier,
        samplingHz: AppConstants.nominalSamplingHz,
        recommendedAction: 'Guest Mode Isolated — Owner Profile Protected',
        shouldTriggerEmergencyLock: false,
        shouldPromptStepUp: false,
      );
    }

    // Use faster EWMA alpha on steep downward drops or snatch impulses.
    final isRapidDrop = targetPercent < _score - 18.0 ||
        (snatchSpikeDetected && motionLockEnabled);
    final alpha = isRapidDrop
        ? AppConstants.ewmaAlphaRapidDrop
        : AppConstants.ewmaAlphaNormal;

    _score = ((1.0 - alpha) * _score + alpha * targetPercent).clamp(0.0, 100.0);

    // Apply acute snatch-and-run clamp when anti-snatch motion lock is active.
    if (snatchSpikeDetected && motionLockEnabled && _score > 34.0) {
      _score = (_score - 28.0).clamp(8.0, 100.0);
    }

    // Temporal hysteresis to prevent tier flapping.
    TrustTier candidateTier;
    if (_score >= AppConstants.highTrustThreshold) {
      candidateTier = TrustTier.high;
    } else if (_score >= AppConstants.criticalRiskThreshold) {
      candidateTier = TrustTier.elevated;
    } else {
      candidateTier = TrustTier.critical;
    }

    if (candidateTier.index > _tier.index) {
      _consecutiveBreachCount++;
      _consecutiveRecoverCount = 0;
      final required = (snatchSpikeDetected && motionLockEnabled)
          ? 1
          : AppConstants.hysteresisConsecutiveBreach;
      if (_consecutiveBreachCount >= required) {
        _tier = candidateTier;
        _consecutiveBreachCount = 0;
      }
    } else if (candidateTier.index < _tier.index) {
      _consecutiveRecoverCount++;
      _consecutiveBreachCount = 0;
      if (_consecutiveRecoverCount >= AppConstants.hysteresisConsecutiveRecover) {
        _tier = candidateTier;
        _consecutiveRecoverCount = 0;
      }
    } else {
      _consecutiveBreachCount = 0;
      _consecutiveRecoverCount = 0;
    }

    // Stage 7 — Risk-Based Action mapping.
    final enforceLock = mode == SecurityMode.active;
    switch (_tier) {
      case TrustTier.high:
        return TrustUpdateResult(
          trustScore: _score,
          tier: _tier,
          samplingHz: AppConstants.nominalSamplingHz,
          recommendedAction: 'Silent Continuous Verification',
          shouldTriggerEmergencyLock: false,
          shouldPromptStepUp: false,
        );
      case TrustTier.elevated:
        return TrustUpdateResult(
          trustScore: _score,
          tier: _tier,
          samplingHz: AppConstants.elevatedSamplingHz,
          recommendedAction: enforceLock
              ? 'Soft Decay — Step-Up Verification Ready'
              : 'Learning Mode — Observing Deviation',
          shouldTriggerEmergencyLock: false,
          shouldPromptStepUp: enforceLock,
        );
      case TrustTier.critical:
        return TrustUpdateResult(
          trustScore: _score,
          tier: _tier,
          samplingHz: AppConstants.elevatedSamplingHz,
          recommendedAction: enforceLock
              ? 'HARD BREACH — Emergency Freeze Alert Lock'
              : 'Learning Mode — Critical Anomaly Logged',
          shouldTriggerEmergencyLock: enforceLock,
          shouldPromptStepUp: enforceLock,
        );
    }
  }

  void restoreOwnerTrust({double score = 95.0}) {
    _score = score.clamp(80.0, 100.0);
    _tier = TrustTier.high;
    _consecutiveBreachCount = 0;
    _consecutiveRecoverCount = 0;
  }
}
