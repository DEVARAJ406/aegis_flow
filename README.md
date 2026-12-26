# AegisFlow — Zero-Drift Privacy-Preserving Continuous Authentication

**AegisFlow** is a production-grade, **100% offline, privacy-preserving, real-time Continuous Authentication** mobile app built with Flutter (Dart), Riverpod, Material 3, TensorFlow Lite (`tflite_flutter`), and a Kotlin native Android bridge.

Instead of verifying identity only once at device unlock, AegisFlow passively monitors anonymous typing timing, touch gesture kinematics, and inertial grip posture in real time to defend against post-unlock misuse, shoulder-surfing, and snatch-and-run theft — **without ever capturing text, passwords, screenshots, audio/video, or raw GPS coordinates**.

---

## Core Architecture

```text
aegis_flow/
├── android/app/src/main/
│   ├── AndroidManifest.xml                  # ZERO INTERNET / NETWORK permissions!
│   ├── kotlin/com/aegisflow/security/
│   │   ├── MainActivity.kt                  # MethodChannel + EventChannels + FLAG_SECURE
│   │   ├── AegisFlowSensorService.kt        # 25–50 Hz low-power foreground monitor
│   │   ├── AegisFlowAccessibilityService.kt # Content-blind timing stripper (no UI text)
│   │   └── SecurityIntegrityHelper.kt       # Root, debugger, TEE Keystore, battery/idle probes
│   └── res/xml/aegisflow_accessibility_config.xml
├── assets/
│   ├── images/aegisflow_logo.png
│   └── models/README.md                     # Drop-in spec for aegisflow_quant_int8.tflite
├── lib/
│   ├── core/
│   │   ├── constants/app_constants.dart
│   │   ├── theme/                           # Material 3 cybersecurity light & dark themes
│   │   ├── security/                        # CryptoService (PBKDF2), AntiTamperService
│   │   ├── platform/native_bridge.dart
│   │   └── pipeline/                        # 8-stage Isolate-backed behavioral pipeline
│   │       ├── behavioral_preprocessor.dart
│   │       ├── feature_extractor.dart       # 32-dim statistical & kinematic vectors
│   │       ├── tflite_inference_engine.dart # TFLite flatbuffer + deterministic fallback
│   │       ├── trust_score_engine.dart      # EWMA smoothing + temporal hysteresis
│   │       ├── zero_drift_adapter.dart      # tau_adapt=0.85 gate + FIFO replay + anchors
│   │       ├── synthetic_signal_generator.dart
│   │       └── behavioral_pipeline.dart
│   ├── domain/entities/
│   ├── data/datasources/                    # Hardware Keystore vault + SQLCipher audit DB
│   ├── presentation/
│   │   ├── providers/aegis_providers.dart   # Riverpod reactive state controller
│   │   ├── router/app_router.dart           # GoRouter with auto-redirect to Freeze Lock
│   │   ├── widgets/                         # TrustGauge, PinPad, ThreatSimulator, ModeCard
│   │   └── screens/                         # All 12 user-flow screens
│   └── main.dart
└── test/pipeline_test.dart
```

---

## 8-Stage Real-Time Pipeline

1. **Enroll:** Seeds owner-specific running mean/std normalization params and 12 protected anchor enrollment vectors.
2. **Collect:** Passively gathers keystroke dwell/flight timings (no characters), touch gesture kinematics (velocity, accel, jerk, curvature, contact area), and tri-axial inertial vectors (25–50 Hz, no GPS).
3. **Preprocess:** Low-pass IIR noise filtering, outlier rejection, monotonic timestamp alignment, overlapping 3.0s sliding windows.
4. **Feature Extraction:** Fixed 32-dimensional vector (`mean`, `median`, `IQR`, `std`, `skewness`, peak velocity, jerk, straightness ratio, rhythmic timing ratios).
5. **TFLite ML Inference:** Runs `assets/models/aegisflow_quant_int8.tflite` locally via `tflite_flutter` (or transparently falls back to the deterministic Isolate-backed Mahalanobis + cosine similarity scorer when no `.tflite` binary is bundled yet). Target latency `< 20 ms`.
6. **Trust Score Engine:** EWMA-smoothed confidence `T_t ∈ [0, 100]` with temporal hysteresis (`High 70–100`, `Elevated 40–69`, `Critical 0–39`).
7. **Risk-Based Action:** Silent continuation → soft decay + 50 Hz elevated sampling + step-up ready → immediate **Emergency Freeze Alert Lock**.
8. **Zero-Drift Adaptation:** Confidence-gated (`T_t ≥ 85` AND corroborated unlock) bounded FIFO ring buffer (`64` exemplars) paired with immutable anchor vectors. Updates running normalization only when idle & charging to stop adversarial model poisoning and catastrophic forgetting.

---

## Complete 12-Step User Flow

1. **Welcome / Onboarding Home** — Logo, tagline, `100% On-Device` badge, `Get Started`, `Log In`, and quick demo shortcut.
2. **User Registration / Sign Up** — Account form + interactive Permission Rationale toggles (`Usage Access`, `Touch/Motion Sensors`, `Notifications`).
3. **Owner PIN Setup** — 4/6 digit custom keypad, masked dots, confirm step, `FLAG_SECURE`, salted PBKDF2 hash in Keystore.
4. **Guest PIN Setup** — Separate restricted PIN for safe sharing without affecting the Owner profile.
5. **Behavioral Data Collection Setup** — Learning duration (`1 Month`, `2 Weeks`, `7 Days`) + modality toggles.
6. **Learning Phase Dashboard** — Circular progress ring (`40% — Day 12 of 30`), status badge, per-modality baseline cards.
7. **Active Security Dashboard** — Live radial Trust Score Gauge, 7-Day Stability `fl_chart` area chart, quick security toggles, and **Live Threat Simulator** FAB.
8. **Emergency / Freeze Alert Lock** — High-contrast red alert triggered automatically at `T_t < 40`, with `Verify Identity Now` and `Call Trusted Contact`.
9. **Dual-Verification Hub** — Tabbed `Owner Mode` (Biometrics / PIN / Prompt) & `Guest Mode` (`15m`/`30m`/`1h`/`Custom`, Restricted Apps toggle).
10. **User Profile & Privacy Settings** — Encryption/Keystore status, locked `On-Device Storage Only` toggle, model stats/reset, trusted contacts, export/wipe vault, Dark Mode, Log Out.
11. **Global Security Mode Toggle** — Seamless switch between `Learning Mode` (no auto-lock) and `Active Security Mode` (enforces lock).
12. **Zero-Drift Diagnostics** — Inference latency (`ms`), buffer fill, sampling Hz, RAM/battery estimate, `τ_adapt` gate status, idle calibration controls, live content-blind touch/timing test pad, anti-tamper checks, and pipeline event log.

---

## Privacy & Security Guarantees

- **Zero Network Permissions:** `AndroidManifest.xml` explicitly removes `INTERNET` and `ACCESS_NETWORK_STATE`.
- **Content Blindness:** `aegisflow_accessibility_config.xml` sets `android:canRetrieveWindowContent="false"`. Zero text fields, characters, clipboard data, URLs, or screenshots are ever captured.
- **Memory Hygiene:** Ephemeral raw feature arrays are overwritten (`0.0`) immediately after inference.
- **Hardware Hardening:** `FLAG_SECURE` enabled on PIN Setup & Emergency Freeze Lock screens; salted PBKDF2-HMAC-SHA256 hashing with constant-time comparison; root & debugger checks via Kotlin bridge.

---

## How to Run & Test

```bash
cd "d:\Own todoList App\aegis_flow"
flutter pub get
flutter analyze
flutter test
flutter run
```

### Live Threat Simulator (No Extra Hardware Needed)

1. Tap **Explore Live Dashboard Demo →** (or finish onboarding).
2. Tap the **Simulate Threat** button on the Active Shield dashboard.
3. Switch between:
   - **Normal Owner** (`T_t` stays 88–97, silent emerald state)
   - **Different User / Impostor** (decays into amber elevated tier, then triggers lock)
   - **Snatch-and-Run Spike** (acute inertial impulse drops `T_t < 40` and triggers Emergency Freeze Alert Lock immediately)
4. Verify via **Verify Identity Now → Owner Mode** (Biometrics / PIN / Prompt) or isolate a borrower using **Guest Mode**.

---

## Build APK via GitHub Actions (No Local Android SDK)

You can compile and download both the **Debug APK** and **Release APK** directly from GitHub's cloud runners — no Android Studio or local Android SDK required.

1. **Create an empty repository on GitHub** (e.g., `aegisflow`).
2. **Initialize Git & push from PowerShell:**
   ```powershell
   cd "d:\Own todoList App\aegis_flow"
   git init
   git branch -M main
   git add .
   git commit -m "Initial AegisFlow commit with GitHub Actions APK pipeline"
   git remote add origin https://github.com/<YOUR_USERNAME>/<YOUR_REPO>.git
   git push -u origin main
   ```
3. **Run & Monitor the Cloud Build:**
   - The workflow `.github/workflows/build_apk.yml` starts automatically on every push to `main`.
   - You can also trigger it manually: open your repo on GitHub → **Actions** tab → **Build AegisFlow Android APKs** → **Run workflow**.
4. **Download the APKs:**
   - Click the completed green workflow run in the **Actions** tab.
   - Scroll to **Artifacts** at the bottom and download:
     - `aegisflow-debug-apk` (`app-debug.apk`)
     - `aegisflow-release-apk` (`app-release.apk`, temporarily signed with debug key for easy client sideloading; retained for 30 days)
   - Unzip and install the APK directly on your Android phone (enable *Install unknown apps* when prompted).

> **Note on Production Signing:** `android/app/build.gradle` uses `signingConfigs.debug` for the `release` build type so cloud builds succeed without private keystore secrets. Before publishing to Google Play, configure a release keystore via GitHub Secrets (`KEYSTORE_BASE64`, `KEY_ALIAS`, `STORE_PASSWORD`, `KEY_PASSWORD`).

---

## Swapping in a Trained Quantized `.tflite` Model

1. Export your INT8 or FP16 quantized model matching the `[1, 32] → [1, 1]` float32 contract (see `assets/models/README.md`).
2. Save it to:
   ```text
   assets/models/aegisflow_quant_int8.tflite
   ```
3. Restart the app — `TFLiteInferenceEngine` automatically detects and loads the flatbuffer via `tflite_flutter` with 2 CPU threads (and switches the Diagnostics badge from `Deterministic Fallback` to `Quantized TFLite`).
