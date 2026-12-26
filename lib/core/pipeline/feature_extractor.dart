import 'dart:math';
import '../constants/app_constants.dart';
import 'behavioral_preprocessor.dart';

/// Owner-specific running mean & variance statistics for Z-score normalization.
class FeatureNormalizer {
  FeatureNormalizer({
    List<double>? means,
    List<double>? stds,
  })  : means = means ??
            List<double>.filled(AppConstants.featureVectorSize, 0.0),
        stds = stds ??
            List<double>.filled(AppConstants.featureVectorSize, 1.0);

  final List<double> means;
  final List<double> stds;

  void fit(List<List<double>> samples) {
    if (samples.isEmpty) return;
    const dim = AppConstants.featureVectorSize;
    for (var i = 0; i < dim; i++) {
      var sum = 0.0;
      for (final row in samples) {
        sum += row[i];
      }
      final mean = sum / samples.length;
      var varianceSum = 0.0;
      for (final row in samples) {
        final d = row[i] - mean;
        varianceSum += d * d;
      }
      final std = sqrt(varianceSum / samples.length);
      means[i] = mean;
      stds[i] = std < 1e-4 ? 1.0 : std;
    }
  }

  List<double> transform(List<double> raw) {
    const dim = AppConstants.featureVectorSize;
    final out = List<double>.filled(dim, 0.0);
    for (var i = 0; i < dim; i++) {
      final z = (raw[i] - means[i]) / (stds[i] < 1e-4 ? 1.0 : stds[i]);
      out[i] = z.clamp(-6.0, 6.0);
    }
    return out;
  }

  /// Gently adjusts running stats during authorized idle calibration.
  void incrementalUpdate(List<List<double>> acceptedSamples,
      {double learningRate = 0.08}) {
    if (acceptedSamples.isEmpty) return;
    const dim = AppConstants.featureVectorSize;
    for (var i = 0; i < dim; i++) {
      var sum = 0.0;
      for (final row in acceptedSamples) {
        sum += row[i];
      }
      final batchMean = sum / acceptedSamples.length;
      var varianceSum = 0.0;
      for (final row in acceptedSamples) {
        final d = row[i] - batchMean;
        varianceSum += d * d;
      }
      final batchStd = max(sqrt(varianceSum / acceptedSamples.length), 1e-3);
      means[i] = means[i] * (1.0 - learningRate) + batchMean * learningRate;
      stds[i] = stds[i] * (1.0 - learningRate) + batchStd * learningRate;
    }
  }
}

/// Stage 4 — Feature Extraction:
/// Computes a fixed 32-dimensional vector from the conditioned sliding window:
/// - `[0..7]`  Keystroke Dynamics (dwell/flight stats, digram ratio, pressure)
/// - `[8..19]` Touch Gesture Kinematics (velocity, accel, jerk, curvature, area)
/// - `[20..31]` Inertial Sensors (accel/gyro magnitudes, skew, posture, tremor)
class FeatureExtractor {
  const FeatureExtractor();

  List<double> extract(PreprocessedWindow window) {
    final vector = List<double>.filled(AppConstants.featureVectorSize, 0.0);

    // --- Keystroke Dynamics [0..7] ---
    final dwells = window.keystrokes.map((e) => e.dwellMs).toList();
    final flights = window.keystrokes.map((e) => e.flightMs).toList();
    final digrams = window.keystrokes.map((e) => e.digramIntervalMs).toList();
    final pressures = window.keystrokes.map((e) => e.pressure).toList();

    final dwellMean = _mean(dwells, fallback: 95.0);
    final flightMean = _mean(flights, fallback: 135.0);
    final digramMean = _mean(digrams, fallback: 225.0);

    vector[0] = dwellMean;
    vector[1] = _std(dwells, dwellMean, fallback: 18.0);
    vector[2] = _iqr(dwells, fallback: 24.0);
    vector[3] = flightMean;
    vector[4] = _std(flights, flightMean, fallback: 26.0);
    vector[5] = digramMean == 0 ? 0.5 : (dwellMean / digramMean);
    vector[6] = _mean(pressures, fallback: 0.52);
    vector[7] = _rhythmicRatio(dwells, flights);

    // --- Touch Gesture Kinematics [8..19] ---
    final vels = window.touches.map((e) => e.velocityPxPerSec).toList();
    final accels = window.touches.map((e) => e.acceleration.abs()).toList();
    final jerks = window.touches.map((e) => e.jerk).toList();
    final curves = window.touches.map((e) => e.curvature).toList();
    final straights = window.touches.map((e) => e.straightnessRatio).toList();
    final majors = window.touches.map((e) => e.contactMajor).toList();
    final minors = window.touches.map((e) => e.contactMinor).toList();
    final areas =
        window.touches.map((e) => e.contactMajor * e.contactMinor).toList();
    final momenta = window.touches.map((e) => e.scrollMomentum).toList();
    final durations = window.touches.map((e) => e.durationMs).toList();

    final velMean = _mean(vels, fallback: 950.0);
    vector[8] = velMean;
    vector[9] = _max(vels, fallback: 1450.0);
    vector[10] = _std(vels, velMean, fallback: 190.0);
    vector[11] = _mean(accels, fallback: 2100.0);
    vector[12] = _max(jerks, fallback: 4200.0);
    vector[13] = _mean(curves, fallback: 0.14);
    vector[14] = _mean(straights, fallback: 0.91);
    vector[15] = _mean(majors, fallback: 28.0);
    vector[16] = _mean(minors, fallback: 21.0);
    vector[17] = _iqr(areas, fallback: 110.0);
    vector[18] = _mean(momenta, fallback: 780.0);
    vector[19] = _median(durations, fallback: 240.0);

    // --- Inertial Sensors [20..31] ---
    final accMags = window.inertial
        .map((e) => sqrt(e.ax * e.ax + e.ay * e.ay + e.az * e.az))
        .toList();
    final gyrMags = window.inertial
        .map((e) => sqrt(e.gx * e.gx + e.gy * e.gy + e.gz * e.gz))
        .toList();
    final pitches = window.inertial.map((e) => e.pitchDeg).toList();
    final rolls = window.inertial.map((e) => e.rollDeg).toList();

    final accMean = _mean(accMags, fallback: 9.81);
    final accStd = _std(accMags, accMean, fallback: 0.25);
    final gyrMean = _mean(gyrMags, fallback: 0.12);
    final gyrStd = _std(gyrMags, gyrMean, fallback: 0.08);
    final pitchMean = _mean(pitches, fallback: 48.0);
    final rollMean = _mean(rolls, fallback: 4.0);
    final pitchStd = _std(pitches, pitchMean, fallback: 3.2);
    final rollStd = _std(rolls, rollMean, fallback: 2.8);
    final accPeak = _max(accMags, fallback: 10.2);

    vector[20] = accMean;
    vector[21] = accStd;
    vector[22] = _skewness(accMags, accMean, accStd);
    vector[23] = gyrMean;
    vector[24] = gyrStd;
    vector[25] = pitchMean;
    vector[26] = rollMean;
    vector[27] = pitchStd;
    vector[28] = rollStd;
    // Tremor energy proxy from gyro variance.
    vector[29] = gyrStd * gyrStd * 100.0;
    // Grip stability inverse of posture dispersion.
    vector[30] = 1.0 / (1.0 + pitchStd * 0.1 + rollStd * 0.1);
    // Snatch-and-run impulse spike feature.
    vector[31] = (accPeak - accMean).abs();

    return vector;
  }

  double _mean(List<double> values, {required double fallback}) {
    if (values.isEmpty) return fallback;
    var sum = 0.0;
    for (final v in values) {
      sum += v;
    }
    return sum / values.length;
  }

  double _std(List<double> values, double mean, {required double fallback}) {
    if (values.length < 2) return fallback;
    var sum = 0.0;
    for (final v in values) {
      final d = v - mean;
      sum += d * d;
    }
    return sqrt(sum / values.length);
  }

  double _median(List<double> values, {required double fallback}) {
    if (values.isEmpty) return fallback;
    final sorted = List<double>.from(values)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) * 0.5;
  }

  double _iqr(List<double> values, {required double fallback}) {
    if (values.length < 4) return fallback;
    final sorted = List<double>.from(values)..sort();
    final q1 = sorted[(sorted.length * 0.25).floor()];
    final q3 = sorted[(sorted.length * 0.75).floor().clamp(0, sorted.length - 1)];
    return (q3 - q1).abs();
  }

  double _max(List<double> values, {required double fallback}) {
    if (values.isEmpty) return fallback;
    var m = values.first;
    for (final v in values) {
      if (v > m) m = v;
    }
    return m;
  }

  double _skewness(List<double> values, double mean, double std) {
    if (values.length < 3 || std < 1e-5) return 0.0;
    var sum = 0.0;
    for (final v in values) {
      final z = (v - mean) / std;
      sum += z * z * z;
    }
    return (sum / values.length).clamp(-5.0, 5.0);
  }

  double _rhythmicRatio(List<double> dwells, List<double> flights) {
    final d = _mean(dwells, fallback: 95.0);
    final f = _mean(flights, fallback: 135.0);
    if (f < 1e-3) return 1.0;
    return (d / f).clamp(0.05, 5.0);
  }
}
