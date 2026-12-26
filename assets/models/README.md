# AegisFlow Quantized Model Directory

Place your trained INT8 or FP16 quantized TensorFlow Lite model here as:

```text
assets/models/aegisflow_quant_int8.tflite
```

## Expected Tensor Contract

- **Input tensor:** `float32[1, 32]` (or quantized `int8[1, 32]`) standardized feature vector emitted by `FeatureExtractor`:
  - Indices `0..7`: Keystroke Dynamics (dwell mean, dwell std, dwell IQR, flight mean, flight std, digram ratio, pressure mean, typing cadence entropy)
  - Indices `8..19`: Touch Gesture Kinematics (velocity mean, velocity peak, velocity std, acceleration mean, jerk peak, curvature mean, straightness ratio, contact major mean, contact minor mean, contact area IQR, scroll momentum, swipe duration)
  - Indices `20..31`: Inertial Sensor Vectors (accel mag mean, accel mag std, accel skew, gyro mag mean, gyro mag std, pitch mean, roll mean, pitch std, roll std, tremor energy, grip stability index, motion delta spike)
- **Output tensor:** `float32[1, 1]` authenticity similarity score `s_t ∈ [0.0, 1.0]`.

Until a `.tflite` flatbuffer binary is placed here, `TFLiteInferenceEngine` seamlessly activates its **deterministic on-device fallback scorer** (weighted Mahalanobis + cosine similarity against the owner's anchor enrollment vectors), guaranteeing live, 100% offline inference out of the box with sub-millisecond latency.
