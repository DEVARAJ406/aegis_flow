import 'dart:isolate';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../constants/app_constants.dart';

/// Output returned by Stage 5 (TFLite ML Inference).
class InferenceOutput {
  const InferenceOutput({
    required this.authenticityScore,
    required this.latencyMs,
    required this.usedTfliteFlatbuffer,
  });

  final double authenticityScore; // s_t in [0.0, 1.0]
  final double latencyMs;
  final bool usedTfliteFlatbuffer;
}

/// Stage 5 — Pluggable on-device TFLite ML Inference Engine.
///
/// 1. Attempts to load the quantized flatbuffer at
///    `assets/models/aegisflow_quant_int8.tflite` using `tflite_flutter`.
/// 2. If the model file has not yet been bundled, transparently activates the
///    deterministic on-device fallback scorer executed off the UI thread via
///    `Isolate.run`, combining weighted standardized Euclidean distance and
///    cosine similarity against the owner's protected anchor vectors.
class TFLiteInferenceEngine {
  Interpreter? _interpreter;
  bool _modelLoaded = false;

  bool get isModelLoaded => _modelLoaded;

  Future<bool> initialize() async {
    try {
      // Confirm asset exists before invoking native TFLite loader.
      await rootBundle.load(AppConstants.tfliteModelAssetPath);
      final options = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(
        AppConstants.tfliteModelAssetPath,
        options: options,
      );
      _modelLoaded = true;
      return true;
    } catch (_) {
      _interpreter = null;
      _modelLoaded = false;
      return false;
    }
  }

  Future<InferenceOutput> infer({
    required List<double> rawFeatureVector,
    required List<double> normalizedVector,
    required List<List<double>> anchorVectors,
    required List<double> featureMeans,
    required List<double> featureStds,
  }) async {
    final stopwatch = Stopwatch()..start();

    final interpreter = _interpreter;
    if (_modelLoaded && interpreter != null) {
      try {
        final input = [normalizedVector];
        final output = List.generate(1, (_) => List<double>.filled(1, 0.0));
        interpreter.run(input, output);
        final rawScore = output[0][0].clamp(0.0, 1.0);
        stopwatch.stop();
        return InferenceOutput(
          authenticityScore: rawScore,
          latencyMs: max(stopwatch.elapsedMicroseconds / 1000.0, 0.4),
          usedTfliteFlatbuffer: true,
        );
      } catch (_) {
        // Fall through cleanly to deterministic on-device scorer.
      }
    }

    // Run deterministic fallback scorer in a background Dart Isolate.
    final score = await Isolate.run<double>(
      () => _fallbackScore(
        rawFeatureVector,
        anchorVectors,
        featureMeans,
        featureStds,
      ),
    );
    stopwatch.stop();
    return InferenceOutput(
      authenticityScore: score,
      latencyMs: max(stopwatch.elapsedMicroseconds / 1000.0, 0.6),
      usedTfliteFlatbuffer: false,
    );
  }

  /// Pure function safe to execute inside a background Dart Isolate.
  static double _fallbackScore(
    List<double> sample,
    List<List<double>> anchors,
    List<double> means,
    List<double> stds,
  ) {
    const dim = AppConstants.featureVectorSize;
    if (anchors.isEmpty || sample.length < dim) return 0.90;

    // 1. Standardized L2 (diagonal Mahalanobis) distance vs owner centroid.
    var weightedSq = 0.0;
    var weightSum = 0.0;
    for (var i = 0; i < dim; i++) {
      // Slightly higher weight on inertial snatch impulse & touch kinematics.
      final w = (i == 31 || i == 21 || i == 24)
          ? 2.4
          : (i >= 8 && i <= 14)
              ? 1.5
              : 1.0;
      final s = stds[i] < 1e-4 ? 1.0 : stds[i];
      final z = (sample[i] - means[i]) / s;
      weightedSq += w * z * z;
      weightSum += w;
    }
    final rmsZ = sqrt(weightedSq / max(weightSum, 1.0));

    // Smooth logistic mapping: rmsZ <= 0.7 -> ~0.95, rmsZ ~ 2.2 -> ~0.50, rmsZ >= 3.8 -> ~0.08
    final distScore = 1.0 / (1.0 + exp((rmsZ - 2.15) * 1.85));

    // 2. Nearest anchor cosine similarity in standardized space.
    var bestCos = -1.0;
    final normSample = List<double>.filled(dim, 0.0);
    for (var i = 0; i < dim; i++) {
      final s = stds[i] < 1e-4 ? 1.0 : stds[i];
      normSample[i] = ((sample[i] - means[i]) / s) + 0.05;
    }
    for (final anchor in anchors) {
      if (anchor.length < dim) continue;
      var dot = 0.0;
      var magA = 0.0;
      var magB = 0.0;
      for (var i = 0; i < dim; i++) {
        final s = stds[i] < 1e-4 ? 1.0 : stds[i];
        final b = ((anchor[i] - means[i]) / s) + 0.05;
        dot += normSample[i] * b;
        magA += normSample[i] * normSample[i];
        magB += b * b;
      }
      final denom = sqrt(magA * magB);
      final cos = denom < 1e-6 ? 0.5 : (dot / denom).clamp(-1.0, 1.0);
      if (cos > bestCos) bestCos = cos;
    }
    final cosUnit = ((bestCos + 1.0) * 0.5).clamp(0.0, 1.0);

    // 3. Explicit snatch-and-run impulse penalty (feature[31] = accel peak delta).
    final snatchDelta = sample[31];
    final snatchPenalty =
        snatchDelta > 7.5 ? ((snatchDelta - 7.5) / 14.0).clamp(0.0, 0.72) : 0.0;

    final fused = (0.76 * distScore + 0.24 * cosUnit - snatchPenalty)
        .clamp(0.03, 0.99);
    return fused;
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _modelLoaded = false;
  }
}
