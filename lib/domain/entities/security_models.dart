import 'behavioral_samples.dart';

/// User profile persisted locally in encrypted storage (never transmitted).
class UserProfile {
  const UserProfile({
    required this.fullName,
    required this.email,
    required this.phone,
    required this.createdAtIso,
    this.isVerified = true,
  });

  final String fullName;
  final String email;
  final String phone;
  final String createdAtIso;
  final bool isVerified;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'createdAtIso': createdAtIso,
        'isVerified': isVerified,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        fullName: json['fullName'] as String? ?? 'Alex Morgan',
        email: json['email'] as String? ?? 'alex.morgan@local.device',
        phone: json['phone'] as String? ?? '+1 555-0192',
        createdAtIso:
            json['createdAtIso'] as String? ?? DateTime.now().toIso8601String(),
        isVerified: json['isVerified'] as bool? ?? true,
      );
}

/// Trusted contact for Emergency Freeze Alert fallback call action.
class TrustedContact {
  const TrustedContact({
    required this.id,
    required this.name,
    required this.relation,
    required this.phone,
  });

  final String id;
  final String name;
  final String relation;
  final String phone;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'phone': phone,
      };

  factory TrustedContact.fromJson(Map<String, dynamic> json) => TrustedContact(
        id: json['id'] as String,
        name: json['name'] as String,
        relation: json['relation'] as String,
        phone: json['phone'] as String,
      );
}

/// Daily historical Trust Score stability sample for the 7-day chart.
class TrustHistoryPoint {
  const TrustHistoryPoint({
    required this.label,
    required this.score,
    required this.timestamp,
  });

  final String label;
  final double score;
  final DateTime timestamp;
}

/// Result produced by a single execution of the 8-stage pipeline.
class PipelineSnapshot {
  const PipelineSnapshot({
    required this.timestamp,
    required this.rawAuthenticityScore,
    required this.trustScore,
    required this.tier,
    required this.inferenceLatencyMs,
    required this.usedTfliteModel,
    required this.windowFillRatio,
    required this.samplingHz,
    required this.replayBufferCount,
    required this.replayBufferCapacity,
    required this.anchorVectorCount,
    required this.acceptedForAdaptation,
    required this.adaptationGateReason,
    required this.ramFootprintMb,
    required this.estimatedBatteryPercentPerDay,
    required this.activeAction,
    required this.snatchSpikeDetected,
    this.graceTimerActive = false,
    this.graceRemainingSeconds = 0,
    this.freezeThreshold = 40.0,
  });

  final DateTime timestamp;
  final double rawAuthenticityScore; // s_t in [0, 1]
  final double trustScore; // T_t in [0, 100]
  final TrustTier tier;
  final double inferenceLatencyMs;
  final bool usedTfliteModel;
  final double windowFillRatio; // 0..1
  final int samplingHz;
  final int replayBufferCount;
  final int replayBufferCapacity;
  final int anchorVectorCount;
  final bool acceptedForAdaptation;
  final String adaptationGateReason;
  final double ramFootprintMb;
  final double estimatedBatteryPercentPerDay;
  final String activeAction;
  final bool snatchSpikeDetected;
  final bool graceTimerActive;
  final int graceRemainingSeconds;
  final double freezeThreshold;
}

/// Guest mode session state when phone is safely lent out (Step 9).
class GuestSession {
  const GuestSession({
    required this.isActive,
    required this.durationMinutes,
    required this.restrictSensitiveApps,
    this.startedAt,
  });

  const GuestSession.inactive()
      : isActive = false,
        durationMinutes = 30,
        restrictSensitiveApps = true,
        startedAt = null;

  final bool isActive;
  final int durationMinutes;
  final bool restrictSensitiveApps;
  final DateTime? startedAt;

  DateTime? get expiresAt =>
      startedAt?.add(Duration(minutes: durationMinutes));
}

/// Modality calibration progress card model (Step 6).
class ModalityBaseline {
  const ModalityBaseline({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.sampleCount,
    required this.progress,
    required this.status,
  });

  final String id;
  final String title;
  final String subtitle;
  final int sampleCount;
  final double progress;
  final ModalityStatus status;

  ModalityBaseline copyWith({
    int? sampleCount,
    double? progress,
    ModalityStatus? status,
  }) =>
      ModalityBaseline(
        id: id,
        title: title,
        subtitle: subtitle,
        sampleCount: sampleCount ?? this.sampleCount,
        progress: progress ?? this.progress,
        status: status ?? this.status,
      );
}
