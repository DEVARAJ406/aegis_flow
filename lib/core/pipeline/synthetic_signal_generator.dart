import 'dart:math';
import '../../domain/entities/behavioral_samples.dart';

/// Generates realistic, strictly non-semantic synthetic sensor/touch/keystroke
/// bursts for:
/// 1. Stage 1 (Enroll) initial baseline seeding during onboarding.
/// 2. Live **Threat Simulator** testing (`Normal Owner`, `Impostor`, `Snatch-and-Run`).
class SyntheticSignalGenerator {
  SyntheticSignalGenerator({int? seed}) : _rng = Random(seed ?? 42);

  final Random _rng;

  double _jitter(double mean, double spread) =>
      mean + (_rng.nextDouble() * 2.0 - 1.0) * spread;

  KeystrokeTimingSample nextKeystroke(
    SimulationScenario scenario,
    int timestampMs,
  ) {
    switch (scenario) {
      case SimulationScenario.normalOwner:
        final dwell = _jitter(96.0, 14.0);
        final flight = _jitter(134.0, 20.0);
        return KeystrokeTimingSample(
          timestampMs: timestampMs,
          dwellMs: dwell,
          flightMs: flight,
          digramIntervalMs: dwell + flight,
          pressure: _jitter(0.52, 0.06),
        );
      case SimulationScenario.impostorUser:
        final dwell = _jitter(178.0, 38.0);
        final flight = _jitter(295.0, 62.0);
        return KeystrokeTimingSample(
          timestampMs: timestampMs,
          dwellMs: dwell,
          flightMs: flight,
          digramIntervalMs: dwell + flight,
          pressure: _jitter(0.84, 0.11),
        );
      case SimulationScenario.snatchAndRun:
        final dwell = _jitter(46.0, 16.0);
        final flight = _jitter(68.0, 24.0);
        return KeystrokeTimingSample(
          timestampMs: timestampMs,
          dwellMs: dwell,
          flightMs: flight,
          digramIntervalMs: dwell + flight,
          pressure: _jitter(0.92, 0.07),
        );
    }
  }

  TouchKinematicsSample nextTouch(
    SimulationScenario scenario,
    int timestampMs,
  ) {
    switch (scenario) {
      case SimulationScenario.normalOwner:
        return TouchKinematicsSample(
          timestampMs: timestampMs,
          startX: _jitter(220, 40),
          startY: _jitter(520, 60),
          endX: _jitter(235, 35),
          endY: _jitter(240, 45),
          durationMs: _jitter(245, 28),
          velocityPxPerSec: _jitter(960, 140),
          acceleration: _jitter(2150, 320),
          jerk: _jitter(3900, 500),
          curvature: _jitter(0.14, 0.04),
          straightnessRatio: _jitter(0.91, 0.04).clamp(0.7, 1.0),
          contactMajor: _jitter(28, 3),
          contactMinor: _jitter(21, 2.5),
          scrollMomentum: _jitter(780, 110),
        );
      case SimulationScenario.impostorUser:
        return TouchKinematicsSample(
          timestampMs: timestampMs,
          startX: _jitter(120, 50),
          startY: _jitter(640, 60),
          endX: _jitter(360, 55),
          endY: _jitter(190, 50),
          durationMs: _jitter(115, 24),
          velocityPxPerSec: _jitter(2420, 360),
          acceleration: _jitter(6900, 950),
          jerk: _jitter(14200, 2100),
          curvature: _jitter(0.68, 0.14),
          straightnessRatio: _jitter(0.58, 0.08).clamp(0.2, 0.9),
          contactMajor: _jitter(46, 5),
          contactMinor: _jitter(35, 4),
          scrollMomentum: _jitter(2240, 340),
        );
      case SimulationScenario.snatchAndRun:
        return TouchKinematicsSample(
          timestampMs: timestampMs,
          startX: _jitter(180, 80),
          startY: _jitter(700, 80),
          endX: _jitter(40, 30),
          endY: _jitter(120, 40),
          durationMs: _jitter(68, 18),
          velocityPxPerSec: _jitter(3850, 520),
          acceleration: _jitter(11800, 1800),
          jerk: _jitter(26000, 4200),
          curvature: _jitter(1.12, 0.25),
          straightnessRatio: _jitter(0.42, 0.1).clamp(0.15, 0.8),
          contactMajor: _jitter(54, 6),
          contactMinor: _jitter(42, 5),
          scrollMomentum: _jitter(3100, 480),
        );
    }
  }

  InertialSample nextInertial(
    SimulationScenario scenario,
    int timestampMs,
  ) {
    switch (scenario) {
      case SimulationScenario.normalOwner:
        return InertialSample(
          timestampMs: timestampMs,
          ax: _jitter(0.35, 0.22),
          ay: _jitter(6.85, 0.25),
          az: _jitter(7.02, 0.24),
          gx: _jitter(0.06, 0.04),
          gy: _jitter(0.08, 0.04),
          gz: _jitter(0.05, 0.03),
          pitchDeg: _jitter(48.0, 2.5),
          rollDeg: _jitter(3.5, 2.0),
        );
      case SimulationScenario.impostorUser:
        return InertialSample(
          timestampMs: timestampMs,
          ax: _jitter(2.4, 0.9),
          ay: _jitter(4.1, 0.8),
          az: _jitter(8.6, 0.7),
          gx: _jitter(0.85, 0.28),
          gy: _jitter(0.92, 0.3),
          gz: _jitter(0.75, 0.25),
          pitchDeg: _jitter(21.0, 6.0),
          rollDeg: _jitter(-19.0, 5.5),
        );
      case SimulationScenario.snatchAndRun:
        return InertialSample(
          timestampMs: timestampMs,
          ax: _jitter(14.8, 3.6),
          ay: _jitter(18.2, 4.1),
          az: _jitter(12.6, 3.2),
          gx: _jitter(5.2, 1.4),
          gy: _jitter(6.1, 1.6),
          gz: _jitter(4.8, 1.2),
          pitchDeg: _jitter(-18.0, 14.0),
          rollDeg: _jitter(54.0, 12.0),
        );
    }
  }
}
