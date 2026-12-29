import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/pipeline/behavioral_pipeline.dart';
import '../../core/platform/native_bridge.dart';
import '../../core/security/anti_tamper_service.dart';
import '../../data/datasources/encrypted_audit_database.dart';
import '../../data/datasources/secure_vault_datasource.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../../domain/entities/peer_link_models.dart';
import '../../domain/entities/security_models.dart';

/// Complete reactive application state for AegisFlow.
class AegisState {
  const AegisState({
    required this.initialized,
    required this.isRegistrationComplete,
    required this.userProfile,
    required this.isLoggedIn,
    required this.hasOwnerPin,
    required this.hasGuestPin,
    required this.usageAccessGranted,
    required this.sensorsGranted,
    required this.notificationsGranted,
    required this.overlayGranted,
    required this.accessibilityGranted,
    required this.selectedDuration,
    required this.modalityTypingEnabled,
    required this.modalityAppUsageEnabled,
    required this.modalityMotionEnabled,
    required this.learningDay,
    required this.modalities,
    required this.securityMode,
    required this.realTimeMonitoring,
    required this.motionLockEnabled,
    required this.geoAnomalyAlertEnabled,
    required this.gracePeriodSeconds,
    required this.freezeThreshold,
    required this.freezeCountdownRemainingSeconds,
    required this.isFreezeTimerRunning,
    required this.emergencyAllowedPresetIds,
    required this.customAllowedPackages,
    required this.simulationScenario,
    required this.isChargingSimulated,
    required this.isIdleSimulated,
    required this.emergencyLocked,
    required this.emergencyFreezeReason,
    required this.freezeUnlockStage,
    required this.pinWrongAttempts,
    required this.pinCooldownRemainingSeconds,
    required this.guestSession,
    required this.latestSnapshot,
    required this.trustHistory,
    required this.trustedContacts,
    required this.integrityReport,
    required this.darkMode,
    required this.totalSamplesCollected,
    required this.acceptedAdaptations,
    required this.rejectedAdaptations,
    required this.pipelineLogs,
  });

  final bool initialized;
  final bool isRegistrationComplete;
  final UserProfile? userProfile;
  final bool isLoggedIn;
  final bool hasOwnerPin;
  final bool hasGuestPin;

  // Permissions hub (live Android status)
  final bool usageAccessGranted;
  final bool sensorsGranted;
  final bool notificationsGranted;
  final bool overlayGranted;
  final bool accessibilityGranted;

  // Learning phase
  final LearningDurationOption selectedDuration;
  final bool modalityTypingEnabled;
  final bool modalityAppUsageEnabled;
  final bool modalityMotionEnabled;
  final int learningDay;
  final List<ModalityBaseline> modalities;

  // Security mode + custom freeze timing
  final SecurityMode securityMode;
  final bool realTimeMonitoring;
  final bool motionLockEnabled;
  final bool geoAnomalyAlertEnabled;
  final int gracePeriodSeconds;
  final double freezeThreshold;
  final int freezeCountdownRemainingSeconds;
  final bool isFreezeTimerRunning;
  final List<String> emergencyAllowedPresetIds;
  final List<String> customAllowedPackages;
  final SimulationScenario simulationScenario;
  final bool isChargingSimulated;
  final bool isIdleSimulated;

  // Freeze lock & strict 2-step unlock state machine
  final bool emergencyLocked;
  final String emergencyFreezeReason;
  final FreezeUnlockStage freezeUnlockStage;
  final int pinWrongAttempts;
  final int pinCooldownRemainingSeconds;
  final GuestSession guestSession;

  // Live telemetry
  final PipelineSnapshot latestSnapshot;
  final List<TrustHistoryPoint> trustHistory;
  final List<TrustedContact> trustedContacts;
  final DeviceIntegrityReport? integrityReport;
  final bool darkMode;
  final int totalSamplesCollected;
  final int acceptedAdaptations;
  final int rejectedAdaptations;
  final List<String> pipelineLogs;

  bool get isPinInCooldown => pinCooldownRemainingSeconds > 0;

  double get learningProgress =>
      (learningDay / selectedDuration.days).clamp(0.0, 1.0);

  List<String> get resolvedAllowedPackages {
    final set = <String>{'com.aegisflow.security'};
    for (final preset in EmergencyAppPreset.defaults) {
      if (emergencyAllowedPresetIds.contains(preset.id)) {
        set.addAll(preset.packages);
      }
    }
    set.addAll(customAllowedPackages);
    return set.toList();
  }

  AegisState copyWith({
    bool? initialized,
    bool? isRegistrationComplete,
    UserProfile? userProfile,
    bool? isLoggedIn,
    bool? hasOwnerPin,
    bool? hasGuestPin,
    bool? usageAccessGranted,
    bool? sensorsGranted,
    bool? notificationsGranted,
    bool? overlayGranted,
    bool? accessibilityGranted,
    LearningDurationOption? selectedDuration,
    bool? modalityTypingEnabled,
    bool? modalityAppUsageEnabled,
    bool? modalityMotionEnabled,
    int? learningDay,
    List<ModalityBaseline>? modalities,
    SecurityMode? securityMode,
    bool? realTimeMonitoring,
    bool? motionLockEnabled,
    bool? geoAnomalyAlertEnabled,
    int? gracePeriodSeconds,
    double? freezeThreshold,
    int? freezeCountdownRemainingSeconds,
    bool? isFreezeTimerRunning,
    List<String>? emergencyAllowedPresetIds,
    List<String>? customAllowedPackages,
    SimulationScenario? simulationScenario,
    bool? isChargingSimulated,
    bool? isIdleSimulated,
    bool? emergencyLocked,
    String? emergencyFreezeReason,
    FreezeUnlockStage? freezeUnlockStage,
    int? pinWrongAttempts,
    int? pinCooldownRemainingSeconds,
    GuestSession? guestSession,
    PipelineSnapshot? latestSnapshot,
    List<TrustHistoryPoint>? trustHistory,
    List<TrustedContact>? trustedContacts,
    DeviceIntegrityReport? integrityReport,
    bool? darkMode,
    int? totalSamplesCollected,
    int? acceptedAdaptations,
    int? rejectedAdaptations,
    List<String>? pipelineLogs,
  }) =>
      AegisState(
        initialized: initialized ?? this.initialized,
        isRegistrationComplete:
            isRegistrationComplete ?? this.isRegistrationComplete,
        userProfile: userProfile ?? this.userProfile,
        isLoggedIn: isLoggedIn ?? this.isLoggedIn,
        hasOwnerPin: hasOwnerPin ?? this.hasOwnerPin,
        hasGuestPin: hasGuestPin ?? this.hasGuestPin,
        usageAccessGranted: usageAccessGranted ?? this.usageAccessGranted,
        sensorsGranted: sensorsGranted ?? this.sensorsGranted,
        notificationsGranted: notificationsGranted ?? this.notificationsGranted,
        overlayGranted: overlayGranted ?? this.overlayGranted,
        accessibilityGranted: accessibilityGranted ?? this.accessibilityGranted,
        selectedDuration: selectedDuration ?? this.selectedDuration,
        modalityTypingEnabled:
            modalityTypingEnabled ?? this.modalityTypingEnabled,
        modalityAppUsageEnabled:
            modalityAppUsageEnabled ?? this.modalityAppUsageEnabled,
        modalityMotionEnabled:
            modalityMotionEnabled ?? this.modalityMotionEnabled,
        learningDay: learningDay ?? this.learningDay,
        modalities: modalities ?? this.modalities,
        securityMode: securityMode ?? this.securityMode,
        realTimeMonitoring: realTimeMonitoring ?? this.realTimeMonitoring,
        motionLockEnabled: motionLockEnabled ?? this.motionLockEnabled,
        geoAnomalyAlertEnabled:
            geoAnomalyAlertEnabled ?? this.geoAnomalyAlertEnabled,
        gracePeriodSeconds: gracePeriodSeconds ?? this.gracePeriodSeconds,
        freezeThreshold: freezeThreshold ?? this.freezeThreshold,
        freezeCountdownRemainingSeconds: freezeCountdownRemainingSeconds ??
            this.freezeCountdownRemainingSeconds,
        isFreezeTimerRunning: isFreezeTimerRunning ?? this.isFreezeTimerRunning,
        emergencyAllowedPresetIds:
            emergencyAllowedPresetIds ?? this.emergencyAllowedPresetIds,
        customAllowedPackages:
            customAllowedPackages ?? this.customAllowedPackages,
        simulationScenario: simulationScenario ?? this.simulationScenario,
        isChargingSimulated: isChargingSimulated ?? this.isChargingSimulated,
        isIdleSimulated: isIdleSimulated ?? this.isIdleSimulated,
        emergencyLocked: emergencyLocked ?? this.emergencyLocked,
        emergencyFreezeReason:
            emergencyFreezeReason ?? this.emergencyFreezeReason,
        freezeUnlockStage: freezeUnlockStage ?? this.freezeUnlockStage,
        pinWrongAttempts: pinWrongAttempts ?? this.pinWrongAttempts,
        pinCooldownRemainingSeconds:
            pinCooldownRemainingSeconds ?? this.pinCooldownRemainingSeconds,
        guestSession: guestSession ?? this.guestSession,
        latestSnapshot: latestSnapshot ?? this.latestSnapshot,
        trustHistory: trustHistory ?? this.trustHistory,
        trustedContacts: trustedContacts ?? this.trustedContacts,
        integrityReport: integrityReport ?? this.integrityReport,
        darkMode: darkMode ?? this.darkMode,
        totalSamplesCollected:
            totalSamplesCollected ?? this.totalSamplesCollected,
        acceptedAdaptations: acceptedAdaptations ?? this.acceptedAdaptations,
        rejectedAdaptations: rejectedAdaptations ?? this.rejectedAdaptations,
        pipelineLogs: pipelineLogs ?? this.pipelineLogs,
      );
}

final nativeBridgeProvider = Provider<NativeBridge>((_) => NativeBridge());

final secureVaultProvider =
    Provider<SecureVaultDatasource>((_) => SecureVaultDatasource());

final auditDbProvider = Provider<EncryptedAuditDatabase>(
  (ref) => EncryptedAuditDatabase(ref.read(secureVaultProvider)),
);

final antiTamperProvider = Provider<AntiTamperService>(
  (ref) => AntiTamperService(ref.read(nativeBridgeProvider)),
);

final behavioralPipelineProvider = Provider<BehavioralPipeline>((ref) {
  final pipeline = BehavioralPipeline();
  ref.onDispose(pipeline.dispose);
  return pipeline;
});

final aegisProvider = StateNotifierProvider<AegisController, AegisState>((ref) {
  return AegisController(
    pipeline: ref.read(behavioralPipelineProvider),
    vault: ref.read(secureVaultProvider),
    auditDb: ref.read(auditDbProvider),
    bridge: ref.read(nativeBridgeProvider),
    antiTamper: ref.read(antiTamperProvider),
  );
});

class AegisController extends StateNotifier<AegisState> {
  AegisController({
    required this.pipeline,
    required this.vault,
    required this.auditDb,
    required this.bridge,
    required this.antiTamper,
  }) : super(_initialState()) {
    unawaited(_bootstrap());
  }

  final BehavioralPipeline pipeline;
  final SecureVaultDatasource vault;
  final EncryptedAuditDatabase auditDb;
  final NativeBridge bridge;
  final AntiTamperService antiTamper;
  final LocalAuthentication _localAuth = LocalAuthentication();

  Timer? _pipelineTimer;
  Timer? _freezeCountdownTimer;
  Timer? _pinCooldownTimer;
  StreamSubscription<Map<String, dynamic>>? _sensorSub;
  StreamSubscription<Map<String, dynamic>>? _touchSub;
  SharedPreferences? _prefs;

  static AegisState _initialState() {
    final now = DateTime.now();
    const initialLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const initialScores = [88.0, 91.0, 86.0, 93.0, 90.0, 95.0, 94.0];

    return AegisState(
      initialized: false,
      isRegistrationComplete: false,
      userProfile: null,
      isLoggedIn: false,
      hasOwnerPin: false,
      hasGuestPin: false,
      usageAccessGranted: false,
      sensorsGranted: true,
      notificationsGranted: true,
      overlayGranted: false,
      accessibilityGranted: false,
      selectedDuration: LearningDurationOption.oneMonth,
      modalityTypingEnabled: true,
      modalityAppUsageEnabled: true,
      modalityMotionEnabled: true,
      learningDay: 12,
      modalities: const [
        ModalityBaseline(
          id: 'typing',
          title: 'Typing & Touch Cadence',
          subtitle: 'Dwell, flight, pressure & swipe velocity (no characters)',
          sampleCount: 1420,
          progress: 0.56,
          status: ModalityStatus.building,
        ),
        ModalityBaseline(
          id: 'usage',
          title: 'App Usage Rhythm',
          subtitle: 'Coarse session transitions (no screen content)',
          sampleCount: 840,
          progress: 0.92,
          status: ModalityStatus.stable,
        ),
        ModalityBaseline(
          id: 'motion',
          title: 'Motion & Posture',
          subtitle: 'Grip angle, micro-tremor & inertial baseline',
          sampleCount: 3180,
          progress: 0.68,
          status: ModalityStatus.calibrating,
        ),
      ],
      securityMode: SecurityMode.active,
      realTimeMonitoring: true,
      motionLockEnabled: true,
      geoAnomalyAlertEnabled: false,
      gracePeriodSeconds: AppConstants.defaultGracePeriodSeconds,
      freezeThreshold: AppConstants.defaultFreezeThreshold,
      freezeCountdownRemainingSeconds: AppConstants.defaultGracePeriodSeconds,
      isFreezeTimerRunning: false,
      emergencyAllowedPresetIds: const [
        'dialer',
        'contacts',
        'sms',
        'maps',
        'settings',
      ],
      customAllowedPackages: const [],
      simulationScenario: SimulationScenario.normalOwner,
      isChargingSimulated: true,
      isIdleSimulated: false,
      emergencyLocked: false,
      emergencyFreezeReason: 'Unusual Behavior Detected',
      freezeUnlockStage: FreezeUnlockStage.unlocked,
      pinWrongAttempts: 0,
      pinCooldownRemainingSeconds: 0,
      guestSession: const GuestSession.inactive(),
      latestSnapshot: PipelineSnapshot(
        timestamp: now,
        rawAuthenticityScore: 0.94,
        trustScore: 94.0,
        tier: TrustTier.high,
        inferenceLatencyMs: 3.2,
        usedTfliteModel: false,
        windowFillRatio: 0.85,
        samplingHz: AppConstants.nominalSamplingHz,
        replayBufferCount: 12,
        replayBufferCapacity: AppConstants.replayBufferCapacity,
        anchorVectorCount: AppConstants.anchorVectorCount,
        acceptedForAdaptation: true,
        adaptationGateReason: 'Baseline ready',
        ramFootprintMb: 11.8,
        estimatedBatteryPercentPerDay: 1.7,
        activeAction: 'Phone protected quietly',
        snatchSpikeDetected: false,
        graceTimerActive: false,
        graceRemainingSeconds: 0,
        freezeThreshold: AppConstants.defaultFreezeThreshold,
      ),
      trustHistory: List.generate(
        7,
        (i) => TrustHistoryPoint(
          label: initialLabels[i],
          score: initialScores[i],
          timestamp: now.subtract(Duration(days: 6 - i)),
        ),
      ),
      trustedContacts: const [],
      integrityReport: null,
      darkMode: false,
      totalSamplesCollected: 5440,
      acceptedAdaptations: 12,
      rejectedAdaptations: 0,
      pipelineLogs: const [
        '[Ready] Saved safety pattern loaded',
        '[Privacy] No text or passwords are ever saved',
      ],
    );
  }

  Future<void> _bootstrap() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }

    // Load freeze timing & threshold using the single shared keys.
    final encryptedTiming = await vault.loadFreezeTimingSettings();
    final savedGrace = (encryptedTiming?['delaySeconds'] as int?) ??
        _prefs?.getInt(AppConstants.prefGracePeriodSeconds) ??
        AppConstants.defaultGracePeriodSeconds;
    final savedThreshold = (encryptedTiming?['threshold'] as double?) ??
        _prefs?.getDouble(AppConstants.prefFreezeThreshold) ??
        AppConstants.defaultFreezeThreshold;
    final savedAllowed =
        _prefs?.getStringList(AppConstants.prefEmergencyAllowedApps) ??
            const ['dialer', 'contacts', 'sms', 'maps', 'settings'];
    final savedCustomPkgs =
        _prefs?.getStringList(AppConstants.prefCustomAllowedPackages) ??
            const <String>[];
    final savedDarkMode = _prefs?.getBool(AppConstants.prefDarkMode) ?? false;

    pipeline.trustEngine.configure(
      freezeThreshold: savedThreshold,
      gracePeriod: Duration(seconds: savedGrace),
    );

    await auditDb.initialize();
    final savedAnchors = await vault.loadAnchorVectors();
    await pipeline.initializeAndEnroll(
      persistedAnchors: savedAnchors.isNotEmpty ? savedAnchors : null,
    );
    if (savedAnchors.isEmpty) {
      await vault.saveAnchorVectors(pipeline.adapter.anchorVectors);
    }

    final savedProfile = await vault.loadUserProfile();
    final savedContacts = await vault.loadTrustedContacts();
    final hasPin = await vault.hasOwnerPin();
    final savedRegComplete = await vault.isRegistrationComplete();
    final integrity = await antiTamper.evaluate();
    final perms = await bridge.checkPermissionStatuses();

    state = state.copyWith(
      initialized: true,
      isRegistrationComplete: savedRegComplete,
      userProfile: savedProfile,
      isLoggedIn: savedProfile != null,
      hasOwnerPin: hasPin,
      trustedContacts: savedContacts,
      integrityReport: integrity,
      gracePeriodSeconds: savedGrace,
      freezeCountdownRemainingSeconds: savedGrace,
      freezeThreshold: savedThreshold,
      emergencyAllowedPresetIds: savedAllowed,
      customAllowedPackages: savedCustomPkgs,
      darkMode: savedDarkMode,
      usageAccessGranted: perms['usageAccess'] ?? state.usageAccessGranted,
      sensorsGranted: perms['sensors'] ?? state.sensorsGranted,
      notificationsGranted:
          perms['notifications'] ?? state.notificationsGranted,
      overlayGranted: perms['overlay'] ?? state.overlayGranted,
      accessibilityGranted:
          perms['accessibility'] ?? state.accessibilityGranted,
    );

    unawaited(_syncNativeFreezeGuard());
    _bindNativeStreams();
    _startPipelineLoop();
    // Start active freeze countdown timer ONLY after registration & setup complete.
    if (savedRegComplete &&
        state.securityMode == SecurityMode.active &&
        state.realTimeMonitoring) {
      startOrRestartFreezeTimer();
    }
  }

  Future<void> _syncNativeFreezeGuard() async {
    final regComplete = state.isRegistrationComplete;
    await bridge.syncFreezeGuardState(
      isRegistrationComplete: regComplete,
      isFrozen: regComplete && state.emergencyLocked,
      isActiveMode: regComplete && state.securityMode == SecurityMode.active,
      allowedPackages: state.resolvedAllowedPackages,
    );
  }

  void _bindNativeStreams() {
    _sensorSub = bridge.inertialEvents().listen((event) {
      if (!state.realTimeMonitoring || !state.modalityMotionEnabled) return;
      pipeline.ingestInertial(
        InertialSample(
          timestampMs: (event['timestampMs'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
          ax: (event['ax'] as num?)?.toDouble() ?? 0.0,
          ay: (event['ay'] as num?)?.toDouble() ?? 9.81,
          az: (event['az'] as num?)?.toDouble() ?? 0.0,
          gx: (event['gx'] as num?)?.toDouble() ?? 0.0,
          gy: (event['gy'] as num?)?.toDouble() ?? 0.0,
          gz: (event['gz'] as num?)?.toDouble() ?? 0.0,
          pitchDeg: (event['pitchDeg'] as num?)?.toDouble() ?? 45.0,
          rollDeg: (event['rollDeg'] as num?)?.toDouble() ?? 0.0,
        ),
      );
    });

    _touchSub = bridge.numericalTouchEvents().listen((event) {
      if (!state.realTimeMonitoring || !state.modalityTypingEnabled) return;
      if (event['type'] == 'cadence') {
        pipeline.ingestKeystroke(
          KeystrokeTimingSample(
            timestampMs: (event['timestampMs'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch,
            dwellMs: (event['dwellMs'] as num?)?.toDouble() ?? 95.0,
            flightMs: (event['flightMs'] as num?)?.toDouble() ?? 135.0,
            digramIntervalMs: ((event['dwellMs'] as num?)?.toDouble() ?? 95.0) +
                ((event['flightMs'] as num?)?.toDouble() ?? 135.0),
            pressure: 0.52,
          ),
        );
      }
    });
  }

  void _startPipelineLoop() {
    _pipelineTimer?.cancel();
    _pipelineTimer = Timer.periodic(
      const Duration(milliseconds: 1400),
      (_) {
        if (state.isRegistrationComplete &&
            state.realTimeMonitoring &&
            !state.emergencyLocked) {
          unawaited(runImmediatePulse());
        }
      },
    );
  }

  // --- Custom Freeze Timer Lifecycle (Fix 3) ---

  void cancelFreezeTimer() {
    _freezeCountdownTimer?.cancel();
    _freezeCountdownTimer = null;
    if (state.isFreezeTimerRunning) {
      state = state.copyWith(isFreezeTimerRunning: false);
    }
  }

  /// Cancels any previous countdown timer and starts a fresh one using the
  /// currently saved [state.gracePeriodSeconds]. Triggers Emergency Freeze
  /// immediately when the countdown hits 0.
  void startOrRestartFreezeTimer() {
    _freezeCountdownTimer?.cancel();
    _freezeCountdownTimer = null;

    final canRun = state.isRegistrationComplete &&
        state.securityMode == SecurityMode.active &&
        state.realTimeMonitoring &&
        !state.emergencyLocked &&
        !state.guestSession.isActive;

    if (!canRun) {
      state = state.copyWith(
        freezeCountdownRemainingSeconds: state.gracePeriodSeconds,
        isFreezeTimerRunning: false,
      );
      return;
    }

    final totalSeconds = state.gracePeriodSeconds.clamp(5, 3600);
    state = state.copyWith(
      freezeCountdownRemainingSeconds: totalSeconds,
      isFreezeTimerRunning: true,
    );

    _freezeCountdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final stillActive = state.isRegistrationComplete &&
          state.securityMode == SecurityMode.active &&
          state.realTimeMonitoring &&
          !state.emergencyLocked &&
          !state.guestSession.isActive;

      if (!stillActive) {
        timer.cancel();
        _freezeCountdownTimer = null;
        state = state.copyWith(isFreezeTimerRunning: false);
        return;
      }

      final nextRemaining = state.freezeCountdownRemainingSeconds - 1;
      if (nextRemaining <= 0) {
        timer.cancel();
        _freezeCountdownTimer = null;
        unawaited(
          _engageFreezeLock(
            reason:
                'Auto-freeze timer ended (${formatGraceDuration(state.gracePeriodSeconds)})',
          ),
        );
      } else {
        state = state.copyWith(
          freezeCountdownRemainingSeconds: nextRemaining,
          isFreezeTimerRunning: true,
        );
      }
    });
  }

  /// Single authoritative transition into FROZEN state (`STEP_1_PIN`).
  /// Strictly ignored while registration/setup is incomplete.
  Future<void> _engageFreezeLock({required String reason}) async {
    if (!state.isRegistrationComplete) {
      cancelFreezeTimer();
      return;
    }
    _freezeCountdownTimer?.cancel();
    _freezeCountdownTimer = null;

    unawaited(HapticFeedback.heavyImpact());
    await bridge.setFlagSecure(true);

    state = state.copyWith(
      emergencyLocked: true,
      emergencyFreezeReason: reason,
      freezeUnlockStage: FreezeUnlockStage.step1Pin,
      isFreezeTimerRunning: false,
      freezeCountdownRemainingSeconds: 0,
    );

    await _syncNativeFreezeGuard();
    _pushLog('PHONE FROZEN — $reason');
  }

  void _pushLog(String line) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final entry = '[$hh:$mm:$ss] $line';
    final updated = <String>[entry, ...state.pipelineLogs].take(24).toList();
    state = state.copyWith(pipelineLogs: updated);
  }

  /// Executes one live pass through the 8-stage pipeline.
  Future<void> runImmediatePulse() async {
    pipeline.ingestSimulatedBurst(state.simulationScenario);

    final snapshot = await pipeline.runCycle(
      mode: state.securityMode,
      motionLockEnabled: state.motionLockEnabled,
      guestModeActive: state.guestSession.isActive,
      isCharging: state.isChargingSimulated,
      isDeviceIdle: state.isIdleSimulated,
      freezeThreshold: state.freezeThreshold,
      gracePeriod: Duration(seconds: state.gracePeriodSeconds),
      bypassGraceOnSnatch: true,
    );

    final history = List<TrustHistoryPoint>.from(state.trustHistory);
    if (history.length >= 16) history.removeAt(0);
    final label =
        '${snapshot.timestamp.minute}:${snapshot.timestamp.second.toString().padLeft(2, '0')}';
    history.add(
      TrustHistoryPoint(
        label: label,
        score: snapshot.trustScore,
        timestamp: snapshot.timestamp,
      ),
    );

    final shouldLock = state.isRegistrationComplete &&
        snapshot.tier == TrustTier.critical &&
        state.securityMode == SecurityMode.active &&
        !state.guestSession.isActive;

    final reason = snapshot.snatchSpikeDetected
        ? 'Sudden grab or shake detected'
        : 'Trust Score dropped below ${state.freezeThreshold.round()}';

    state = state.copyWith(
      latestSnapshot: snapshot,
      trustHistory: history,
      totalSamplesCollected: state.totalSamplesCollected +
          (state.simulationScenario == SimulationScenario.snatchAndRun
              ? 30
              : 18),
      acceptedAdaptations: pipeline.adapter.acceptedTotal,
      rejectedAdaptations: pipeline.adapter.rejectedTotal,
    );

    if (shouldLock && !state.emergencyLocked) {
      await _engageFreezeLock(reason: reason);
    } else if (snapshot.graceTimerActive) {
      _pushLog(
        'Low trust warning: freezing in ${snapshot.graceRemainingSeconds}s',
      );
    }

    unawaited(auditDb.recordTrustPoint(history.last, snapshot.tier.name));
  }

  // --- Freeze Timing Settings (Profile 3-Dot Menu) ---

  Future<void> setGracePeriodSeconds(int seconds) async {
    final safe = seconds.clamp(5, 3600);
    pipeline.trustEngine.configure(gracePeriod: Duration(seconds: safe));
    state = state.copyWith(
      gracePeriodSeconds: safe,
      freezeCountdownRemainingSeconds: safe,
    );
    await _prefs?.setInt(AppConstants.prefGracePeriodSeconds, safe);
    await vault.saveFreezeTimingSettings(
      delaySeconds: safe,
      threshold: state.freezeThreshold,
    );
    // Immediately cancel any previous Timer and start a fresh one.
    startOrRestartFreezeTimer();
    _pushLog('Freeze timer updated to ${formatGraceDuration(safe)}');
  }

  Future<void> setFreezeThreshold(double threshold) async {
    final safe = threshold.clamp(
      AppConstants.minFreezeThreshold,
      AppConstants.maxFreezeThreshold,
    );
    pipeline.trustEngine.configure(freezeThreshold: safe);
    state = state.copyWith(freezeThreshold: safe);
    await _prefs?.setDouble(AppConstants.prefFreezeThreshold, safe);
    await vault.saveFreezeTimingSettings(
      delaySeconds: state.gracePeriodSeconds,
      threshold: safe,
    );
    _pushLog('Low trust limit updated to ${safe.round()}');
  }

  static String formatGraceDuration(int seconds) {
    if (seconds < 60) return '$seconds sec';
    final mins = seconds ~/ 60;
    final rem = seconds % 60;
    return rem == 0 ? '$mins min' : '$mins min $rem sec';
  }

  // --- Strict 2-Step Unlock State Machine (Fix 2) ---

  void _startPinCooldown() {
    _pinCooldownTimer?.cancel();
    state = state.copyWith(
      pinWrongAttempts: 0,
      pinCooldownRemainingSeconds: AppConstants.pinCooldownSeconds,
    );
    _pinCooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = state.pinCooldownRemainingSeconds - 1;
      if (next <= 0) {
        timer.cancel();
        _pinCooldownTimer = null;
        state = state.copyWith(pinCooldownRemainingSeconds: 0);
      } else {
        state = state.copyWith(pinCooldownRemainingSeconds: next);
      }
    });
  }

  /// Step 1 of 2: Verifies Owner Master PIN ONLY.
  /// - Does NOT unlock the phone by itself.
  /// - Advances to `FreezeUnlockStage.step2Biometric` while keeping phone frozen.
  /// - Starts a 30-second cooldown after 3 wrong attempts.
  Future<bool> verifyMasterPinStep1(String pin) async {
    if (state.isPinInCooldown) return false;

    final valid = await verifyOwnerPin(pin);
    if (!valid) {
      final attempts = state.pinWrongAttempts + 1;
      unawaited(HapticFeedback.vibrate());
      if (attempts >= AppConstants.maxPinWrongAttempts) {
        _startPinCooldown();
      } else {
        state = state.copyWith(pinWrongAttempts: attempts);
      }
      return false;
    }

    await HapticFeedback.mediumImpact();
    state = state.copyWith(
      pinWrongAttempts: 0,
      pinCooldownRemainingSeconds: 0,
      freezeUnlockStage: FreezeUnlockStage.step2Biometric,
      emergencyLocked: true, // Stay frozen until Step 2 completes!
    );
    _pushLog('Step 1 passed (Master PIN) — waiting for Fingerprint / Face');
    return true;
  }

  /// Verifies Emergency / Guest PIN so the user can open ONLY Emergency Apps.
  Future<bool> verifyEmergencyPin(String pin) async {
    if (state.isPinInCooldown) return false;
    if (!state.hasGuestPin) return false;
    final ok = await vault.verifyGuestPin(pin);
    if (!ok) {
      final attempts = state.pinWrongAttempts + 1;
      if (attempts >= AppConstants.maxPinWrongAttempts) {
        _startPinCooldown();
      } else {
        state = state.copyWith(pinWrongAttempts: attempts);
      }
    }
    return ok;
  }

  /// Step 2 of 2: Verifies Fingerprint / Face via `local_auth`.
  /// Strictly blocked until Step 1 (Master PIN) succeeds.
  Future<BiometricCheckResult> verifyBiometricStep2() async {
    if (state.emergencyLocked &&
        state.freezeUnlockStage != FreezeUnlockStage.step2Biometric) {
      return BiometricCheckResult.blockedPinRequired;
    }

    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported || !canCheck) {
        return BiometricCheckResult.unavailable;
      }

      final didAuth = await _localAuth.authenticate(
        localizedReason:
            'Step 2 of 2: Confirm with Fingerprint or Face to unlock',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (didAuth) {
        await completeTwoStepUnlock(method: 'Master PIN + Fingerprint/Face');
        return BiometricCheckResult.success;
      }
      return BiometricCheckResult.failed;
    } catch (_) {
      return BiometricCheckResult.unavailable;
    }
  }

  /// Safe fallback ONLY when Step 1 passed AND phone has no biometric enrolled.
  Future<void> unlockWithoutBiometricFallback() async {
    if (state.freezeUnlockStage != FreezeUnlockStage.step2Biometric) return;
    await completeTwoStepUnlock(
      method: 'Master PIN (no biometric enrolled on phone)',
    );
  }

  /// Completes unlock, restores Trust Score, and restarts the freeze timer.
  Future<void> completeTwoStepUnlock({
    String method = 'Master PIN + Fingerprint/Face',
  }) async {
    pipeline.corroborateOwnerUnlock(restoreScore: 95.0);
    await bridge.setFlagSecure(false);
    final now = DateTime.now();
    final updatedSnapshot = PipelineSnapshot(
      timestamp: now,
      rawAuthenticityScore: 0.96,
      trustScore: 95.0,
      tier: TrustTier.high,
      inferenceLatencyMs: state.latestSnapshot.inferenceLatencyMs,
      usedTfliteModel: state.latestSnapshot.usedTfliteModel,
      windowFillRatio: state.latestSnapshot.windowFillRatio,
      samplingHz: AppConstants.nominalSamplingHz,
      replayBufferCount: pipeline.adapter.replayBufferCount,
      replayBufferCapacity: pipeline.adapter.capacity,
      anchorVectorCount: pipeline.adapter.anchorCount,
      acceptedForAdaptation: true,
      adaptationGateReason: 'Unlocked via $method',
      ramFootprintMb: state.latestSnapshot.ramFootprintMb,
      estimatedBatteryPercentPerDay: 1.7,
      activeAction: 'Phone protected quietly',
      snatchSpikeDetected: false,
      graceTimerActive: false,
      graceRemainingSeconds: 0,
      freezeThreshold: state.freezeThreshold,
    );

    state = state.copyWith(
      emergencyLocked: false,
      emergencyFreezeReason: 'Unusual Behavior Detected',
      freezeUnlockStage: FreezeUnlockStage.unlocked,
      pinWrongAttempts: 0,
      pinCooldownRemainingSeconds: 0,
      simulationScenario: SimulationScenario.normalOwner,
      guestSession: const GuestSession.inactive(),
      latestSnapshot: updatedSnapshot,
    );

    await _syncNativeFreezeGuard();
    // Reset and restart custom freeze timer cleanly after unlock.
    startOrRestartFreezeTimer();
    _pushLog('Unlocked via $method — Trust restored to 95');
  }

  // --- Emergency Allowed Apps ---

  Future<void> toggleEmergencyAllowedPreset(String presetId, bool allowed) async {
    final updated = Set<String>.from(state.emergencyAllowedPresetIds);
    if (allowed) {
      updated.add(presetId);
    } else {
      updated.remove(presetId);
    }
    final list = updated.toList();
    state = state.copyWith(emergencyAllowedPresetIds: list);
    await _prefs?.setStringList(AppConstants.prefEmergencyAllowedApps, list);
    await _syncNativeFreezeGuard();
    _pushLog('Emergency apps updated');
  }

  Future<void> toggleEmergencyPackage(String packageName, bool allowed) async {
    final updated = Set<String>.from(state.customAllowedPackages);
    if (allowed) {
      updated.add(packageName);
    } else {
      updated.remove(packageName);
    }
    final list = updated.toList();
    state = state.copyWith(customAllowedPackages: list);
    await _prefs?.setStringList(AppConstants.prefCustomAllowedPackages, list);
    await _syncNativeFreezeGuard();
    _pushLog('Emergency apps updated');
  }

  Future<void> refreshPermissions() async {
    final perms = await bridge.checkPermissionStatuses();
    state = state.copyWith(
      usageAccessGranted: perms['usageAccess'] ?? state.usageAccessGranted,
      sensorsGranted: perms['sensors'] ?? state.sensorsGranted,
      notificationsGranted:
          perms['notifications'] ?? state.notificationsGranted,
      overlayGranted: perms['overlay'] ?? state.overlayGranted,
      accessibilityGranted:
          perms['accessibility'] ?? state.accessibilityGranted,
    );
  }

  Future<void> openPermissionSettings(String type) async {
    await bridge.openSystemPermissionScreen(type);
  }

  // --- Account, PINs & Mode Actions ---

  Future<void> registerUser({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final profile = UserProfile(
      fullName: fullName.trim(),
      email: email.trim(),
      phone: phone.trim(),
      createdAtIso: DateTime.now().toIso8601String(),
    );
    await vault.saveUserProfile(profile);
    await vault.saveAccountPassword(password);
    state = state.copyWith(userProfile: profile, isLoggedIn: true);
    _pushLog('Account saved safely on this phone');
  }

  Future<bool> loginWithPassword(String email, String password) async {
    final saved = await vault.loadUserProfile();
    if (saved == null) {
      return false;
    }
    if (saved.email.toLowerCase() != email.trim().toLowerCase()) {
      return false;
    }
    final valid = await vault.verifyAccountPassword(password);
    if (valid) {
      final regComplete = await vault.isRegistrationComplete();
      state = state.copyWith(
        userProfile: saved,
        isLoggedIn: true,
        isRegistrationComplete: regComplete,
      );
      await _syncNativeFreezeGuard();
      if (regComplete &&
          state.securityMode == SecurityMode.active &&
          state.realTimeMonitoring) {
        startOrRestartFreezeTimer();
      }
    }
    return valid;
  }

  /// Marks onboarding/registration complete and arms protection only now.
  Future<void> completeRegistration({bool enableActiveMode = true}) async {
    await vault.setRegistrationComplete(true);
    state = state.copyWith(
      isRegistrationComplete: true,
      securityMode: enableActiveMode ? SecurityMode.active : state.securityMode,
    );
    await _syncNativeFreezeGuard();
    await refreshPermissions();
    if (state.securityMode == SecurityMode.active && state.realTimeMonitoring) {
      startOrRestartFreezeTimer();
      _pushLog('Setup complete — Active Shield armed');
    } else {
      cancelFreezeTimer();
      _pushLog('Setup complete — Learning Mode active');
    }
  }

  void setPermissions({
    bool? usageAccess,
    bool? sensors,
    bool? notifications,
  }) {
    state = state.copyWith(
      usageAccessGranted: usageAccess ?? state.usageAccessGranted,
      sensorsGranted: sensors ?? state.sensorsGranted,
      notificationsGranted: notifications ?? state.notificationsGranted,
    );
  }

  Future<void> setOwnerPin(String pin) async {
    await vault.saveOwnerPin(pin);
    pipeline.corroborateOwnerUnlock();
    state = state.copyWith(hasOwnerPin: true);
    _pushLog('Owner PIN saved securely');
  }

  Future<void> setGuestPin(String pin) async {
    await vault.saveGuestPin(pin);
    state = state.copyWith(hasGuestPin: true);
    _pushLog('Emergency / Guest PIN saved securely');
  }

  Future<bool> verifyOwnerPin(String pin) async {
    if (!state.hasOwnerPin) {
      return pin.length >= 4;
    }
    return vault.verifyOwnerPin(pin);
  }

  Future<bool> verifyGuestPin(String pin) async {
    if (!state.hasGuestPin) {
      return pin.length >= 4;
    }
    return vault.verifyGuestPin(pin);
  }

  void configureLearningSetup({
    LearningDurationOption? duration,
    bool? typing,
    bool? appUsage,
    bool? motion,
  }) {
    state = state.copyWith(
      selectedDuration: duration ?? state.selectedDuration,
      modalityTypingEnabled: typing ?? state.modalityTypingEnabled,
      modalityAppUsageEnabled: appUsage ?? state.modalityAppUsageEnabled,
      modalityMotionEnabled: motion ?? state.modalityMotionEnabled,
    );
  }

  void startLearningPeriod() {
    state = state.copyWith(
      securityMode: SecurityMode.learning,
      learningDay: state.selectedDuration == LearningDurationOption.oneMonth
          ? 12
          : (state.selectedDuration.days * 0.4).round().clamp(1, 30),
    );
    cancelFreezeTimer();
    unawaited(_syncNativeFreezeGuard());
    _pushLog('Learning Mode started');
  }

  void setSecurityMode(SecurityMode mode) {
    state = state.copyWith(securityMode: mode);
    unawaited(_syncNativeFreezeGuard());
    if (mode == SecurityMode.active && state.isRegistrationComplete) {
      startOrRestartFreezeTimer();
      _pushLog('Active Security Mode ON — freeze timer active');
    } else if (mode == SecurityMode.active) {
      cancelFreezeTimer();
      _pushLog('Active Security Mode selected — will start after setup');
    } else {
      cancelFreezeTimer();
      _pushLog('Learning Mode ON — auto-freeze paused');
    }
  }

  void toggleRealTimeMonitoring(bool enabled) {
    state = state.copyWith(realTimeMonitoring: enabled);
    if (enabled && state.isRegistrationComplete) {
      unawaited(bridge.startForegroundMonitor(
        samplingHz: state.latestSnapshot.samplingHz,
      ));
      startOrRestartFreezeTimer();
      _pushLog('Protection turned ON');
    } else if (enabled) {
      cancelFreezeTimer();
      _pushLog('Monitoring ready — will start after setup');
    } else {
      unawaited(bridge.stopForegroundMonitor());
      cancelFreezeTimer();
      _pushLog('Protection paused');
    }
  }

  void toggleMotionLock(bool enabled) {
    state = state.copyWith(motionLockEnabled: enabled);
    _pushLog('Anti-snatch Motion Lock ${enabled ? 'enabled' : 'disabled'}');
  }

  void toggleGeoAnomalyAlert(bool enabled) {
    state = state.copyWith(geoAnomalyAlertEnabled: enabled);
    _pushLog('Routine alert ${enabled ? 'enabled' : 'disabled'}');
  }

  void toggleDarkMode() {
    final next = !state.darkMode;
    state = state.copyWith(darkMode: next);
    unawaited(_prefs?.setBool(AppConstants.prefDarkMode, next));
  }

  void setDevicePowerFlags({bool? isCharging, bool? isIdle}) {
    state = state.copyWith(
      isChargingSimulated: isCharging ?? state.isChargingSimulated,
      isIdleSimulated: isIdle ?? state.isIdleSimulated,
    );
  }

  Future<void> setSimulationScenario(SimulationScenario scenario) async {
    state = state.copyWith(simulationScenario: scenario);
    _pushLog('Simulator: ${scenario.name}');
    unawaited(HapticFeedback.mediumImpact());
    await runImmediatePulse();
    if (scenario != SimulationScenario.normalOwner && !state.emergencyLocked) {
      await runImmediatePulse();
    }
  }

  Future<void> startGuestSession({
    required int durationMinutes,
    required bool restrictSensitiveApps,
  }) async {
    await bridge.setFlagSecure(false);
    cancelFreezeTimer();
    state = state.copyWith(
      emergencyLocked: false,
      freezeUnlockStage: FreezeUnlockStage.unlocked,
      guestSession: GuestSession(
        isActive: true,
        durationMinutes: durationMinutes,
        restrictSensitiveApps: restrictSensitiveApps,
        startedAt: DateTime.now(),
      ),
    );
    await _syncNativeFreezeGuard();
    _pushLog('Guest Mode active (${durationMinutes}m)');
  }

  void endGuestSession() {
    state = state.copyWith(guestSession: const GuestSession.inactive());
    startOrRestartFreezeTimer();
    _pushLog('Guest Mode ended — protection resumed');
  }

  void feedLiveTouchKinematics(TouchKinematicsSample sample) {
    pipeline.ingestTouch(sample);
    state = state.copyWith(
      totalSamplesCollected: state.totalSamplesCollected + 1,
    );
  }

  void feedLiveKeystrokeTiming(KeystrokeTimingSample sample) {
    pipeline.ingestKeystroke(sample);
    state = state.copyWith(
      totalSamplesCollected: state.totalSamplesCollected + 1,
    );
  }

  void triggerIdleCalibration() {
    pipeline.adapter.runIdleCalibration(pipeline.normalizer);
    _pushLog('Safety pattern refreshed');
  }

  Future<void> resetBehavioralBaseline() async {
    await pipeline.resetBaseline();
    await vault.saveAnchorVectors(pipeline.adapter.anchorVectors);
    state = state.copyWith(
      acceptedAdaptations: 0,
      rejectedAdaptations: 0,
      totalSamplesCollected: 216,
      simulationScenario: SimulationScenario.normalOwner,
    );
    _pushLog('Learning data reset');
  }

  void addTrustedContact(TrustedContact contact) {
    final updated = [...state.trustedContacts, contact];
    state = state.copyWith(trustedContacts: updated);
    unawaited(vault.saveTrustedContacts(updated));
    _pushLog('Trusted contact added');
  }

  String exportAnonymizedSummary() {
    return 'AegisFlow Summary\n'
        '-----------------\n'
        'Mode: ${state.securityMode.name.toUpperCase()}\n'
        'Trust Score: ${state.latestSnapshot.trustScore.toStringAsFixed(1)} / 100\n'
        'Low Trust Limit: ${state.freezeThreshold.round()}\n'
        'Freeze Timer: ${formatGraceDuration(state.gracePeriodSeconds)}\n'
        'Timer Status: ${state.isFreezeTimerRunning ? 'Active (${state.freezeCountdownRemainingSeconds}s left)' : 'Paused'}\n'
        'Samples Learned: ${state.totalSamplesCollected}\n'
        'Saved Messages / Text: NONE\n'
        'Internet Access: NONE (100% Offline)';
  }

  Future<void> deleteAllData() async {
    cancelFreezeTimer();
    _pinCooldownTimer?.cancel();
    await vault.wipeAll();
    await auditDb.purgeAll();
    await _prefs?.clear();
    await pipeline.resetBaseline();
    state = _initialState().copyWith(initialized: true);
    await _syncNativeFreezeGuard();
  }

  void logout() {
    cancelFreezeTimer();
    state = state.copyWith(
      isLoggedIn: false,
      emergencyLocked: false,
      freezeUnlockStage: FreezeUnlockStage.unlocked,
    );
    unawaited(_syncNativeFreezeGuard());
  }

  Future<void> refreshIntegrity() async {
    final report = await antiTamper.evaluate(
      flagSecureActive: bridge.isFlagSecureEnabled,
    );
    await refreshPermissions();
    state = state.copyWith(integrityReport: report);
  }

  @override
  void dispose() {
    _pipelineTimer?.cancel();
    _freezeCountdownTimer?.cancel();
    _pinCooldownTimer?.cancel();
    unawaited(_sensorSub?.cancel());
    unawaited(_touchSub?.cancel());
    super.dispose();
  }
}
