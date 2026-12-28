/// Operating security mode toggled globally (Step 11).
enum SecurityMode {
  learning,
  active,
}

/// Trust score risk tier mapped by Stage 6 & 7 of the behavioral pipeline.
enum TrustTier {
  high, // 70..100 — Normal silent operation
  elevated, // 40..69 — Soft decay; step-up ready; faster sampling
  critical, // 0..39 — Hard breach; Emergency Freeze Lock
}

/// Active scenario for the live Threat Simulator drawer.
enum SimulationScenario {
  normalOwner,
  impostorUser,
  snatchAndRun,
}

/// Strict 2-step unlock state machine for Emergency Freeze Lock.
/// `FROZEN -> step1Pin -> step2Biometric -> unlocked`
enum FreezeUnlockStage {
  unlocked,
  step1Pin,
  step2Biometric,
}

/// Outcome of Step 2 biometric confirmation.
enum BiometricCheckResult {
  success,
  failed,
  unavailable,
  blockedPinRequired,
}

/// Learning duration option chosen during Step 5.
enum LearningDurationOption {
  oneMonth(days: 30, label: '1 Month — Recommended'),
  twoWeeks(days: 14, label: '2 Weeks — Balanced'),
  sevenDays(days: 7, label: '7 Days — Quick Start');

  const LearningDurationOption({required this.days, required this.label});
  final int days;
  final String label;
}

/// Baseline calibration status of a single non-semantic modality.
enum ModalityStatus {
  building('Building'),
  calibrating('Calibrating'),
  stable('Stable');

  const ModalityStatus(this.label);
  final String label;
}

/// Keystroke timing event — strictly content-blind (NO character code, NO text).
class KeystrokeTimingSample {
  const KeystrokeTimingSample({
    required this.timestampMs,
    required this.dwellMs,
    required this.flightMs,
    required this.digramIntervalMs,
    required this.pressure,
  });

  final int timestampMs;
  final double dwellMs;
  final double flightMs;
  final double digramIntervalMs;
  final double pressure;
}

/// Touch gesture kinematics sample — NO UI labels or text fields captured.
class TouchKinematicsSample {
  const TouchKinematicsSample({
    required this.timestampMs,
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
    required this.durationMs,
    required this.velocityPxPerSec,
    required this.acceleration,
    required this.jerk,
    required this.curvature,
    required this.straightnessRatio,
    required this.contactMajor,
    required this.contactMinor,
    required this.scrollMomentum,
  });

  final int timestampMs;
  final double startX;
  final double startY;
  final double endX;
  final double endY;
  final double durationMs;
  final double velocityPxPerSec;
  final double acceleration;
  final double jerk;
  final double curvature;
  final double straightnessRatio;
  final double contactMajor;
  final double contactMinor;
  final double scrollMomentum;
}

/// Inertial sensor sample (tri-axial accel, gyro, orientation). NO GPS.
class InertialSample {
  const InertialSample({
    required this.timestampMs,
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
    required this.pitchDeg,
    required this.rollDeg,
  });

  final int timestampMs;
  final double ax;
  final double ay;
  final double az;
  final double gx;
  final double gy;
  final double gz;
  final double pitchDeg;
  final double rollDeg;
}
