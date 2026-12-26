import '../../domain/entities/behavioral_samples.dart';
import '../constants/app_constants.dart';

/// Conditioned sliding-window snapshot handed to Stage 4 (Feature Extraction).
class PreprocessedWindow {
  const PreprocessedWindow({
    required this.windowStartMs,
    required this.windowEndMs,
    required this.keystrokes,
    required this.touches,
    required this.inertial,
    required this.fillRatio,
    required this.rawOutliersRejected,
  });

  final int windowStartMs;
  final int windowEndMs;
  final List<KeystrokeTimingSample> keystrokes;
  final List<TouchKinematicsSample> touches;
  final List<InertialSample> inertial;
  final double fillRatio;
  final int rawOutliersRejected;
}

/// Stage 3 — Preprocess:
/// Applies low-pass exponential filtering, outlier clamping, monotonic timestamp
/// alignment, and overlapping sliding-window segmentation (default 3.0s frame).
class BehavioralPreprocessor {
  BehavioralPreprocessor({
    this.windowDurationMs = AppConstants.windowDurationMs,
    this.lowPassAlpha = 0.35,
  });

  final int windowDurationMs;
  final double lowPassAlpha;

  final List<KeystrokeTimingSample> _keystrokeBuffer = [];
  final List<TouchKinematicsSample> _touchBuffer = [];
  final List<InertialSample> _inertialBuffer = [];

  int _lastTimestampMs = 0;
  double? _filtAx;
  double? _filtAy;
  double? _filtAz;
  double? _filtGx;
  double? _filtGy;
  double? _filtGz;
  int _rejectedOutliers = 0;

  double get currentFillRatio {
    const targetCount = 18;
    final total =
        _keystrokeBuffer.length + _touchBuffer.length + _inertialBuffer.length;
    return (total / targetCount).clamp(0.0, 1.0);
  }

  int _monotonicTs(int rawTs) {
    final aligned = rawTs >= _lastTimestampMs ? rawTs : _lastTimestampMs + 1;
    _lastTimestampMs = aligned;
    return aligned;
  }

  void pushKeystroke(KeystrokeTimingSample raw) {
    // Outlier rejection for impossible key timings (< 5ms or > 1800ms).
    if (raw.dwellMs < 5 || raw.dwellMs > 1800 || raw.flightMs < 0) {
      _rejectedOutliers++;
      return;
    }
    final ts = _monotonicTs(raw.timestampMs);
    _keystrokeBuffer.add(
      KeystrokeTimingSample(
        timestampMs: ts,
        dwellMs: raw.dwellMs.clamp(10.0, 650.0),
        flightMs: raw.flightMs.clamp(10.0, 1400.0),
        digramIntervalMs: raw.digramIntervalMs.clamp(20.0, 1600.0),
        pressure: raw.pressure.clamp(0.05, 1.0),
      ),
    );
    _evictExpired(ts);
  }

  void pushTouch(TouchKinematicsSample raw) {
    if (raw.durationMs <= 0 || raw.velocityPxPerSec < 0) {
      _rejectedOutliers++;
      return;
    }
    final ts = _monotonicTs(raw.timestampMs);
    _touchBuffer.add(
      TouchKinematicsSample(
        timestampMs: ts,
        startX: raw.startX,
        startY: raw.startY,
        endX: raw.endX,
        endY: raw.endY,
        durationMs: raw.durationMs.clamp(8.0, 4000.0),
        velocityPxPerSec: raw.velocityPxPerSec.clamp(0.0, 9000.0),
        acceleration: raw.acceleration.clamp(-25000.0, 25000.0),
        jerk: raw.jerk.clamp(0.0, 90000.0),
        curvature: raw.curvature.clamp(0.0, 5.0),
        straightnessRatio: raw.straightnessRatio.clamp(0.0, 1.0),
        contactMajor: raw.contactMajor.clamp(2.0, 120.0),
        contactMinor: raw.contactMinor.clamp(2.0, 120.0),
        scrollMomentum: raw.scrollMomentum.clamp(0.0, 6000.0),
      ),
    );
    _evictExpired(ts);
  }

  void pushInertial(InertialSample raw) {
    final ts = _monotonicTs(raw.timestampMs);
    // Low-pass IIR filter to attenuate high-frequency sensor jitter.
    _filtAx = _lpf(_filtAx, raw.ax.clamp(-45.0, 45.0));
    _filtAy = _lpf(_filtAy, raw.ay.clamp(-45.0, 45.0));
    _filtAz = _lpf(_filtAz, raw.az.clamp(-45.0, 45.0));
    _filtGx = _lpf(_filtGx, raw.gx.clamp(-20.0, 20.0));
    _filtGy = _lpf(_filtGy, raw.gy.clamp(-20.0, 20.0));
    _filtGz = _lpf(_filtGz, raw.gz.clamp(-20.0, 20.0));

    _inertialBuffer.add(
      InertialSample(
        timestampMs: ts,
        ax: _filtAx!,
        ay: _filtAy!,
        az: _filtAz!,
        gx: _filtGx!,
        gy: _filtGy!,
        gz: _filtGz!,
        pitchDeg: raw.pitchDeg.clamp(-180.0, 180.0),
        rollDeg: raw.rollDeg.clamp(-180.0, 180.0),
      ),
    );
    _evictExpired(ts);
  }

  double _lpf(double? prev, double current) {
    if (prev == null) return current;
    return prev + lowPassAlpha * (current - prev);
  }

  void _evictExpired(int latestTs) {
    final cutoff = latestTs - windowDurationMs;
    _keystrokeBuffer.removeWhere((s) => s.timestampMs < cutoff);
    _touchBuffer.removeWhere((s) => s.timestampMs < cutoff);
    _inertialBuffer.removeWhere((s) => s.timestampMs < cutoff);
  }

  /// Emits an immutable snapshot of the active overlapping sliding window.
  PreprocessedWindow snapshotWindow() {
    final endMs = _lastTimestampMs;
    final startMs = endMs - windowDurationMs;
    final rejected = _rejectedOutliers;
    _rejectedOutliers = 0;

    return PreprocessedWindow(
      windowStartMs: startMs,
      windowEndMs: endMs,
      keystrokes: List<KeystrokeTimingSample>.unmodifiable(_keystrokeBuffer),
      touches: List<TouchKinematicsSample>.unmodifiable(_touchBuffer),
      inertial: List<InertialSample>.unmodifiable(_inertialBuffer),
      fillRatio: currentFillRatio,
      rawOutliersRejected: rejected,
    );
  }

  /// Securely purges all ephemeral sensor/interaction buffers from memory.
  void clearBuffers() {
    _keystrokeBuffer.clear();
    _touchBuffer.clear();
    _inertialBuffer.clear();
    _filtAx = _filtAy = _filtAz = null;
    _filtGx = _filtGy = _filtGz = null;
    _rejectedOutliers = 0;
  }
}
