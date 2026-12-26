import 'dart:collection';
import '../constants/app_constants.dart';
import 'feature_extractor.dart';

/// Decision returned by Stage 8 (Zero-Drift Adaptation).
class AdaptationResult {
  const AdaptationResult({
    required this.accepted,
    required this.reason,
    required this.replayBufferCount,
    required this.anchorCount,
    required this.calibrated,
  });

  final bool accepted;
  final String reason;
  final int replayBufferCount;
  final int anchorCount;
  final bool calibrated;
}

/// Stage 8 — Zero-Drift Adaptation Protocol:
/// 1. Confidence Gating: accepts window only if `T_t >= 85` AND session is
///    corroborated by a recent Owner PIN / biometric unlock.
/// 2. Bounded FIFO Replay Buffer: fixed-size ring buffer paired with immutable
///    protected anchor enrollment vectors (prevents catastrophic forgetting).
/// 3. Idle Calibration: refreshes running normalizer bounds only while idle
///    and charging (or when explicitly forced for diagnostics).
class ZeroDriftAdapter {
  ZeroDriftAdapter({
    this.capacity = AppConstants.replayBufferCapacity,
    this.tauAdapt = AppConstants.adaptationTrustThreshold,
  });

  final int capacity;
  final double tauAdapt;

  final List<List<double>> _anchorVectors = [];
  final Queue<List<double>> _replayBuffer = Queue<List<double>>();
  DateTime? _lastCorroboratedUnlock;
  int _acceptedTotal = 0;
  int _rejectedTotal = 0;
  DateTime? _lastCalibrationAt;

  List<List<double>> get anchorVectors =>
      List<List<double>>.unmodifiable(_anchorVectors);
  int get replayBufferCount => _replayBuffer.length;
  int get anchorCount => _anchorVectors.length;
  int get acceptedTotal => _acceptedTotal;
  int get rejectedTotal => _rejectedTotal;
  DateTime? get lastCalibrationAt => _lastCalibrationAt;

  void seedAnchors(List<List<double>> initialVectors) {
    _anchorVectors
      ..clear()
      ..addAll(
        initialVectors
            .take(AppConstants.anchorVectorCount)
            .map((v) => List<double>.from(v)),
      );
  }

  void markCorroboratedUnlock([DateTime? when]) {
    _lastCorroboratedUnlock = when ?? DateTime.now();
  }

  bool get isSessionCorroborated {
    final ts = _lastCorroboratedUnlock;
    if (ts == null) return false;
    return DateTime.now().difference(ts).inMinutes <= 30;
  }

  AdaptationResult evaluateAndBuffer({
    required List<double> featureVector,
    required double trustScore,
    required bool guestModeActive,
    required bool isCharging,
    required bool isDeviceIdle,
    required FeatureNormalizer normalizer,
  }) {
    if (guestModeActive) {
      _rejectedTotal++;
      return AdaptationResult(
        accepted: false,
        reason: 'Blocked: Guest Mode active',
        replayBufferCount: _replayBuffer.length,
        anchorCount: _anchorVectors.length,
        calibrated: false,
      );
    }

    if (trustScore < tauAdapt) {
      _rejectedTotal++;
      return AdaptationResult(
        accepted: false,
        reason: 'Rejected: T_t (${trustScore.toStringAsFixed(0)}) < tau_adapt (${tauAdapt.toStringAsFixed(0)})',
        replayBufferCount: _replayBuffer.length,
        anchorCount: _anchorVectors.length,
        calibrated: false,
      );
    }

    if (!isSessionCorroborated) {
      _rejectedTotal++;
      return AdaptationResult(
        accepted: false,
        reason: 'Rejected: Awaiting corroborated unlock',
        replayBufferCount: _replayBuffer.length,
        anchorCount: _anchorVectors.length,
        calibrated: false,
      );
    }

    // Bounded FIFO ring buffer insertion.
    if (_replayBuffer.length >= capacity) {
      _replayBuffer.removeFirst();
    }
    _replayBuffer.addLast(List<double>.from(featureVector));
    _acceptedTotal++;

    var calibrated = false;
    if (isCharging && isDeviceIdle && _replayBuffer.length >= 8) {
      runIdleCalibration(normalizer);
      calibrated = true;
    }

    return AdaptationResult(
      accepted: true,
      reason: calibrated
          ? 'Accepted & calibrated (idle + charging)'
          : 'Accepted into FIFO replay buffer',
      replayBufferCount: _replayBuffer.length,
      anchorCount: _anchorVectors.length,
      calibrated: calibrated,
    );
  }

  /// Combines protected anchor vectors + high-confidence replay buffer to
  /// softly adapt running normalizer parameters without catastrophic forgetting.
  void runIdleCalibration(FeatureNormalizer normalizer) {
    final combined = <List<double>>[
      ..._anchorVectors,
      ..._replayBuffer,
    ];
    normalizer.incrementalUpdate(combined, learningRate: 0.06);
    _lastCalibrationAt = DateTime.now();
  }

  void resetReplayBuffer() {
    _replayBuffer.clear();
    _acceptedTotal = 0;
    _rejectedTotal = 0;
  }

  void resetAll() {
    _anchorVectors.clear();
    _replayBuffer.clear();
    _acceptedTotal = 0;
    _rejectedTotal = 0;
    _lastCorroboratedUnlock = null;
    _lastCalibrationAt = null;
  }
}
