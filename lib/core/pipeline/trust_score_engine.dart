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
    this.graceTimerActive = false,
    this.graceRemainingSeconds = 0,
    this.freezeThreshold = AppConstants.defaultFreezeThreshold,
  });

  final double trustScore;
  final TrustTier tier;
  final int samplingHz;
  final String recommendedAction;
  final bool shouldTriggerEmergencyLock;
  final bool shouldPromptStepUp;
  final bool graceTimerActive;
  final int graceRemainingSeconds;
  final double freezeThreshold;
}

/// Stage 6 & 7 — Trust Score Engine with EWMA smoothing, temporal hysteresis,
/// customizable Freeze Trigger Score threshold (`20..70`), and customizable
/// Grace-Period Timer (`30s`, `1m`, `5m`, `10m`, or custom duration).
class TrustScoreEngine {
  TrustScoreEngine({
    double initialScore = 94.0,
    double freezeThreshold = AppConstants.defaultFreezeThreshold,
    Duration gracePeriod = Duration.zero,
  })  : _score = initialScore,
        _freezeThreshold = freezeThreshold.clamp(
          AppConstants.minFreezeThreshold,
          AppConstants.maxFreezeThreshold,
        ),
        _gracePeriod = gracePeriod;

  double _score;
  double _freezeThreshold;
  Duration _gracePeriod;
  TrustTier _tier = TrustTier.high;
  int _consecutiveBreachCount = 0;
  int _consecutiveRecoverCount = 0;
  DateTime? _breachStartedAt;
  bool _remoteFreezeActive = false;

  double get score => _score;
  double get freezeThreshold => _freezeThreshold;
  Duration get gracePeriod => _gracePeriod;
  TrustTier get tier => _tier;
  bool get isGraceTimerActive => _breachStartedAt != null;
  bool get isRemoteFreezeActive => _remoteFreezeActive;

  void configure({
    double? freezeThreshold,
    Duration? gracePeriod,
  }) {
    if (freezeThreshold != null) {
      _freezeThreshold = freezeThreshold.clamp(
        AppConstants.minFreezeThreshold,
        AppConstants.maxFreezeThreshold,
      );
    }
    if (gracePeriod != null) {
      _gracePeriod = gracePeriod.isNegative ? Duration.zero : gracePeriod;
    }
  }

  /// Immediate hard freeze triggered by a verified offline peer `CMD_FREEZE`.
  TrustUpdateResult triggerRemoteFreeze({
    String reason = 'Remote Trusted Device Freeze Command',
  }) {
    _remoteFreezeActive = true;
    _score = (_freezeThreshold - 15.0).clamp(5.0, _freezeThreshold - 1.0);
    _tier = TrustTier.critical;
    _breachStartedAt = null;
    _consecutiveBreachCount = 0;
    _consecutiveRecoverCount = 0;
    return TrustUpdateResult(
      trustScore: _score,
      tier: TrustTier.critical,
      samplingHz: AppConstants.elevatedSamplingHz,
      recommendedAction: reason,
      shouldTriggerEmergencyLock: true,
      shouldPromptStepUp: true,
      graceTimerActive: false,
      graceRemainingSeconds: 0,
      freezeThreshold: _freezeThreshold,
    );
  }

  TrustUpdateResult update({
    required double rawAuthenticityScore, // s_t in [0, 1]
    required SecurityMode mode,
    required bool snatchSpikeDetected,
    required bool motionLockEnabled,
    required bool guestModeActive,
    double? freezeThresholdOverride,
    Duration? gracePeriodOverride,
    bool bypassGraceOnSnatch = true,
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    final activeThreshold = (freezeThresholdOverride ?? _freezeThreshold).clamp(
      AppConstants.minFreezeThreshold,
      AppConstants.maxFreezeThreshold,
    );
    final activeGrace = gracePeriodOverride ?? _gracePeriod;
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
        freezeThreshold: activeThreshold,
      );
    }

    if (_remoteFreezeActive) {
      return TrustUpdateResult(
        trustScore: _score,
        tier: TrustTier.critical,
        samplingHz: AppConstants.elevatedSamplingHz,
        recommendedAction: 'Frozen by Verified Peer Command',
        shouldTriggerEmergencyLock: mode == SecurityMode.active,
        shouldPromptStepUp: mode == SecurityMode.active,
        freezeThreshold: activeThreshold,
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
    if (snatchSpikeDetected && motionLockEnabled && _score > activeThreshold - 6.0) {
      _score = (_score - 28.0).clamp(8.0, 100.0);
    }

    // Determine high-trust ceiling relative to user-selected freeze threshold.
    final highCeiling = activeThreshold > 60.0
        ? (activeThreshold + 10.0).clamp(70.0, 88.0)
        : AppConstants.highTrustThreshold;

    final isBelowFreeze = _score < activeThreshold;
    var graceActive = false;
    var graceRemainingSeconds = 0;

    // Grace-period countdown gating (unless immediate snatch bypass fires).
    final immediateSnatchLock =
        snatchSpikeDetected && motionLockEnabled && bypassGraceOnSnatch;

    TrustTier candidateTier;
    if (_score >= highCeiling) {
      candidateTier = TrustTier.high;
      _breachStartedAt = null;
    } else if (!isBelowFreeze) {
      candidateTier = TrustTier.elevated;
      _breachStartedAt = null;
    } else {
      // Score dropped below custom Freeze Trigger Score!
      if (immediateSnatchLock || activeGrace == Duration.zero) {
        candidateTier = TrustTier.critical;
        _breachStartedAt = null;
      } else {
        _breachStartedAt ??= timestamp;
        final elapsed = timestamp.difference(_breachStartedAt!);
        final remaining = activeGrace - elapsed;
        if (remaining <= Duration.zero) {
          candidateTier = TrustTier.critical;
        } else {
          candidateTier = TrustTier.elevated;
          graceActive = true;
          graceRemainingSeconds = (remaining.inMilliseconds / 1000.0).ceil();
        }
      }
    }

    if (candidateTier.index > _tier.index) {
      _consecutiveBreachCount++;
      _consecutiveRecoverCount = 0;
      final required =
          immediateSnatchLock || (isBelowFreeze && !graceActive && activeGrace > Duration.zero)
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
        final highAction = graceActive && enforceLock
            ? 'Anomaly Detected — Freezing in ${graceRemainingSeconds}s'
            : 'Silent Continuous Verification';
        return TrustUpdateResult(
          trustScore: _score,
          tier: _tier,
          samplingHz: graceActive
              ? AppConstants.elevatedSamplingHz
              : AppConstants.nominalSamplingHz,
          recommendedAction: highAction,
          shouldTriggerEmergencyLock: false,
          shouldPromptStepUp: graceActive && enforceLock,
          graceTimerActive: graceActive,
          graceRemainingSeconds: graceRemainingSeconds,
          freezeThreshold: activeThreshold,
        );
      case TrustTier.elevated:
        final action = graceActive && enforceLock
            ? 'Anomaly Detected — Freezing in ${graceRemainingSeconds}s'
            : enforceLock
                ? 'Soft Decay — Step-Up Verification Ready'
                : 'Learning Mode — Observing Deviation';
        return TrustUpdateResult(
          trustScore: _score,
          tier: _tier,
          samplingHz: AppConstants.elevatedSamplingHz,
          recommendedAction: action,
          shouldTriggerEmergencyLock: false,
          shouldPromptStepUp: enforceLock,
          graceTimerActive: graceActive,
          graceRemainingSeconds: graceRemainingSeconds,
          freezeThreshold: activeThreshold,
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
          graceTimerActive: false,
          graceRemainingSeconds: 0,
          freezeThreshold: activeThreshold,
        );
    }
  }

  /// Helper preview label for the Settings threshold slider.
  static String tierLabelForScore(double score, double freezeThreshold) {
    if (score < freezeThreshold) return 'Freeze Triggered';
    final highCeiling = freezeThreshold > 60.0
        ? (freezeThreshold + 10.0).clamp(70.0, 88.0)
        : AppConstants.highTrustThreshold;
    if (score < highCeiling) return 'Elevated Risk';
    return 'High Trust';
  }

  void restoreOwnerTrust({double score = 95.0}) {
    _remoteFreezeActive = false;
    _breachStartedAt = null;
    _score = score.clamp(80.0, 100.0);
    _tier = TrustTier.high;
    _consecutiveBreachCount = 0;
    _consecutiveRecoverCount = 0;
  }
}
