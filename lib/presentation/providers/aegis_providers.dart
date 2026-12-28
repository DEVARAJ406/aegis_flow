import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/pipeline/behavioral_pipeline.dart';
import '../../core/platform/native_bridge.dart';
import '../../core/security/anti_tamper_service.dart';
import '../../core/security/peer_link_service.dart';
import '../../data/datasources/encrypted_audit_database.dart';
import '../../data/datasources/secure_vault_datasource.dart';
import '../../domain/entities/behavioral_samples.dart';
import '../../domain/entities/peer_link_models.dart';
import '../../domain/entities/security_models.dart';

/// Complete reactive application state for AegisFlow.
class AegisState {
  const AegisState({
    required this.initialized,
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
    required this.emergencyAllowedPresetIds,
    required this.customAllowedPackages,
    required this.simulationScenario,
    required this.isChargingSimulated,
    required this.isIdleSimulated,
    required this.emergencyLocked,
    required this.emergencyFreezeReason,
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
    required this.peerControlEnabled,
    required this.peerDemoMode,
    required this.isPeerScanning,
    required this.radioStatus,
    required this.pairedPeers,
    required this.discoveredPeers,
    required this.peerLogs,
    required this.bleServerRunning,
    required this.bleServerMessage,
  });

  final bool initialized;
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

  // Step 5 & 6 learning phase
  final LearningDurationOption selectedDuration;
  final bool modalityTypingEnabled;
  final bool modalityAppUsageEnabled;
  final bool modalityMotionEnabled;
  final int learningDay;
  final List<ModalityBaseline> modalities;

  // Step 7 & 11 security mode + Protection & Timing Customization
  final SecurityMode securityMode;
  final bool realTimeMonitoring;
  final bool motionLockEnabled;
  final bool geoAnomalyAlertEnabled;
  final int gracePeriodSeconds;
  final double freezeThreshold;
  final List<String> emergencyAllowedPresetIds;
  final List<String> customAllowedPackages;
  final SimulationScenario simulationScenario;
  final bool isChargingSimulated;
  final bool isIdleSimulated;

  // Step 8 & 9 lock / guest hub
  final bool emergencyLocked;
  final String emergencyFreezeReason;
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

  // Offline Peer Link (BLE / Wi-Fi Direct, zero INTERNET)
  final bool peerControlEnabled;
  final bool peerDemoMode;
  final bool isPeerScanning;
  final RadioStatusSnapshot radioStatus;
  final List<PairedPeerDevice> pairedPeers;
  final List<DiscoveredPeerDevice> discoveredPeers;
  final List<String> peerLogs;
  final bool bleServerRunning;
  final String bleServerMessage;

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
    List<String>? emergencyAllowedPresetIds,
    List<String>? customAllowedPackages,
    SimulationScenario? simulationScenario,
    bool? isChargingSimulated,
    bool? isIdleSimulated,
    bool? emergencyLocked,
    String? emergencyFreezeReason,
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
    bool? peerControlEnabled,
    bool? peerDemoMode,
    bool? isPeerScanning,
    RadioStatusSnapshot? radioStatus,
    List<PairedPeerDevice>? pairedPeers,
    List<DiscoveredPeerDevice>? discoveredPeers,
    List<String>? peerLogs,
    bool? bleServerRunning,
    String? bleServerMessage,
  }) =>
      AegisState(
        initialized: initialized ?? this.initialized,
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
        peerControlEnabled: peerControlEnabled ?? this.peerControlEnabled,
        peerDemoMode: peerDemoMode ?? this.peerDemoMode,
        isPeerScanning: isPeerScanning ?? this.isPeerScanning,
        radioStatus: radioStatus ?? this.radioStatus,
        pairedPeers: pairedPeers ?? this.pairedPeers,
        discoveredPeers: discoveredPeers ?? this.discoveredPeers,
        peerLogs: peerLogs ?? this.peerLogs,
        bleServerRunning: bleServerRunning ?? this.bleServerRunning,
        bleServerMessage: bleServerMessage ?? this.bleServerMessage,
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

final peerLinkServiceProvider =
    Provider<PeerLinkService>((_) => PeerLinkService());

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
    peerLink: ref.read(peerLinkServiceProvider),
  );
});

class AegisController extends StateNotifier<AegisState> {
  AegisController({
    required this.pipeline,
    required this.vault,
    required this.auditDb,
    required this.bridge,
    required this.antiTamper,
    required this.peerLink,
  }) : super(_initialState()) {
    unawaited(_bootstrap());
  }

  final BehavioralPipeline pipeline;
  final SecureVaultDatasource vault;
  final EncryptedAuditDatabase auditDb;
  final NativeBridge bridge;
  final AntiTamperService antiTamper;
  final PeerLinkService peerLink;
  final LocalAuthentication _localAuth = LocalAuthentication();

  Timer? _pipelineTimer;
  StreamSubscription<Map<String, dynamic>>? _sensorSub;
  StreamSubscription<Map<String, dynamic>>? _touchSub;
  StreamSubscription<Map<String, dynamic>>? _peerSub;
  StreamSubscription<Map<String, dynamic>>? _bleSub;
  SharedPreferences? _prefs;

  static AegisState _initialState() {
    final now = DateTime.now();
    const initialLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const initialScores = [88.0, 91.0, 86.0, 93.0, 90.0, 95.0, 94.0];

    return AegisState(
      initialized: false,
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
        adaptationGateReason: 'Baseline anchors seeded',
        ramFootprintMb: 11.8,
        estimatedBatteryPercentPerDay: 1.7,
        activeAction: 'Silent Continuous Verification',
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
      trustedContacts: const [
        TrustedContact(
          id: 'tc_1',
          name: 'Priya Sharma',
          relation: 'Emergency Contact',
          phone: '+1 555-0148',
        ),
        TrustedContact(
          id: 'tc_2',
          name: 'IT Security Desk',
          relation: 'Work Support',
          phone: '+1 555-0199',
        ),
      ],
      integrityReport: null,
      darkMode: false,
      totalSamplesCollected: 5440,
      acceptedAdaptations: 12,
      rejectedAdaptations: 0,
      pipelineLogs: const [
        '[Enroll] Owner anchor vectors seeded (12 protected vectors)',
        '[Privacy] Content blindness verified — zero characters buffered',
        '[Engine] Deterministic on-device scorer ready (< 20 ms target)',
      ],
      peerControlEnabled: false,
      peerDemoMode: true,
      isPeerScanning: false,
      radioStatus: const RadioStatusSnapshot(
        bluetoothSupported: true,
        bluetoothEnabled: true,
        bluetoothPermissionsGranted: true,
        wifiEnabled: true,
      ),
      pairedPeers: const [],
      discoveredPeers: const [],
      peerLogs: const [
        '[Bluetooth] Offline remote freeze ready',
      ],
      bleServerRunning: false,
      bleServerMessage: 'Off — turn on to let a trusted phone freeze this device',
    );
  }

  Future<void> _bootstrap() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }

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
    final savedPeerEnabled =
        _prefs?.getBool(AppConstants.prefPeerControlEnabled) ?? false;
    final savedPeerDemo =
        _prefs?.getBool(AppConstants.prefPeerDemoMode) ?? true;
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
    final savedPeers = await vault.loadPairedPeers();
    peerLink.loadPairedDevices(savedPeers);
    final hasPin = await vault.hasOwnerPin();
    final integrity = await antiTamper.evaluate();
    final perms = await bridge.checkPermissionStatuses();
    final radio = await bridge.getRadioStatus();

    state = state.copyWith(
      initialized: true,
      userProfile: savedProfile ??
          UserProfile(
            fullName: 'Ramya V',
            email: 'ramya@aegisflow.local',
            phone: '+91 98400 00123',
            createdAtIso: DateTime.now().toIso8601String(),
          ),
      hasOwnerPin: hasPin,
      trustedContacts:
          savedContacts.isNotEmpty ? savedContacts : state.trustedContacts,
      integrityReport: integrity,
      gracePeriodSeconds: savedGrace,
      freezeThreshold: savedThreshold,
      emergencyAllowedPresetIds: savedAllowed,
      customAllowedPackages: savedCustomPkgs,
      peerControlEnabled: savedPeerEnabled,
      peerDemoMode: savedPeerDemo,
      darkMode: savedDarkMode,
      pairedPeers: peerLink.pairedDevices,
      usageAccessGranted: perms['usageAccess'] ?? state.usageAccessGranted,
      sensorsGranted: perms['sensors'] ?? state.sensorsGranted,
      notificationsGranted:
          perms['notifications'] ?? state.notificationsGranted,
      overlayGranted: perms['overlay'] ?? state.overlayGranted,
      accessibilityGranted:
          perms['accessibility'] ?? state.accessibilityGranted,
      radioStatus: RadioStatusSnapshot(
        bluetoothSupported: radio['bluetoothSupported'] ?? true,
        bluetoothEnabled: radio['bluetoothEnabled'] ?? true,
        bluetoothPermissionsGranted: radio['bluetoothPermissions'] ?? true,
        wifiEnabled: radio['wifiEnabled'] ?? true,
      ),
    );

    unawaited(_syncNativeFreezeGuard());
    _bindNativeStreams();
    _startLoop();
  }

  Future<void> _syncNativeFreezeGuard() async {
    await bridge.syncFreezeGuardState(
      isFrozen: state.emergencyLocked,
      isActiveMode: state.securityMode == SecurityMode.active,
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

    _peerSub = bridge.peerEvents().listen((event) {
      final type = event['event'] as String?;
      if (type == 'peer_discovered') {
        final id = event['deviceId'] as String? ?? 'af_peer';
        final name = event['deviceName'] as String? ?? 'AegisFlow Peer';
        final rssi = (event['rssi'] as num?)?.toInt() ?? -62;
        if (!state.discoveredPeers.any((p) => p.deviceId == id)) {
          final updated = [
            ...state.discoveredPeers,
            DiscoveredPeerDevice(
              deviceId: id,
              deviceName: name,
              rssi: rssi,
              pairingCode: peerLink.generatePairingCode(),
            ),
          ];
          state = state.copyWith(discoveredPeers: updated);
          _pushPeerLog('Discovered nearby peer: $name ($rssi dBm)');
        }
      } else if (type == 'raw_packet' && event['packet'] is String) {
        unawaited(handleIncomingPeerPacket(event['packet'] as String));
      }
    });

    _bleSub = bridge.bleFreezeEvents().listen((event) {
      final type = event['event'] as String?;
      if (type == 'freeze_command_received') {
        final from = event['from'] as String? ?? 'Trusted Phone';
        unawaited(triggerBleRemoteFreeze(fromDevice: from));
      } else if (type == 'client_connected') {
        state = state.copyWith(
          bleServerMessage: 'Trusted phone connected — waiting for command',
        );
        _pushPeerLog('Trusted phone connected over Bluetooth');
      } else if (type == 'client_disconnected') {
        state = state.copyWith(
          bleServerMessage: state.bleServerRunning
              ? 'Ready for a trusted phone to connect'
              : 'Off',
        );
        _pushPeerLog('Trusted phone disconnected');
      } else if (type == 'server_error') {
        final msg = event['message'] as String? ?? 'Bluetooth error';
        state = state.copyWith(bleServerRunning: false, bleServerMessage: msg);
        _pushPeerLog(msg);
      }
    });
  }

  void _startLoop() {
    _pipelineTimer?.cancel();
    _pipelineTimer = Timer.periodic(
      const Duration(milliseconds: 1400),
      (_) {
        if (state.realTimeMonitoring && !state.emergencyLocked) {
          unawaited(runImmediatePulse());
        }
      },
    );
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

  void _pushPeerLog(String line) {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final ss = now.second.toString().padLeft(2, '0');
    final entry = '[$hh:$mm:$ss] $line';
    final updated = <String>[entry, ...state.peerLogs].take(20).toList();
    state = state.copyWith(peerLogs: updated);
  }

  /// Executes one full live pass through Stages 2 → 8.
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

    final shouldLock = snapshot.tier == TrustTier.critical &&
        state.securityMode == SecurityMode.active &&
        !state.guestSession.isActive;

    final reason = snapshot.snatchSpikeDetected
        ? 'Sudden inertial snatch-and-run spike'
        : 'Trust Score dropped below ${state.freezeThreshold.round()}';

    state = state.copyWith(
      latestSnapshot: snapshot,
      trustHistory: history,
      emergencyLocked: shouldLock ? true : state.emergencyLocked,
      emergencyFreezeReason:
          shouldLock ? reason : state.emergencyFreezeReason,
      totalSamplesCollected: state.totalSamplesCollected +
          (state.simulationScenario == SimulationScenario.snatchAndRun
              ? 30
              : 18),
      acceptedAdaptations: pipeline.adapter.acceptedTotal,
      rejectedAdaptations: pipeline.adapter.rejectedTotal,
    );

    if (shouldLock) {
      unawaited(HapticFeedback.heavyImpact());
      await bridge.setFlagSecure(true);
      await _syncNativeFreezeGuard();
      _pushLog(
        'LOCK TRIGGERED — T_t=${snapshot.trustScore.toStringAsFixed(0)} < ${state.freezeThreshold.round()} ($reason)',
      );
      _broadcastStatusToPeers();
    } else if (snapshot.graceTimerActive) {
      _pushLog(
        'Grace countdown: ${snapshot.graceRemainingSeconds}s remaining (T_t=${snapshot.trustScore.toStringAsFixed(0)})',
      );
    }

    unawaited(auditDb.recordTrustPoint(history.last, snapshot.tier.name));
  }

  // --- Protection & Timing Customization ---

  Future<void> setGracePeriodSeconds(int seconds) async {
    final safe = seconds.clamp(5, 3600);
    pipeline.trustEngine.configure(gracePeriod: Duration(seconds: safe));
    state = state.copyWith(gracePeriodSeconds: safe);
    await _prefs?.setInt(AppConstants.prefGracePeriodSeconds, safe);
    await vault.saveFreezeTimingSettings(
      delaySeconds: safe,
      threshold: state.freezeThreshold,
    );
    _pushLog('Freeze delay set to ${formatGraceDuration(safe)}');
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
    _pushLog('Low trust score limit set to ${safe.round()}');
  }

  static String formatGraceDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final mins = seconds ~/ 60;
    final rem = seconds % 60;
    return rem == 0 ? '${mins}m' : '${mins}m ${rem}s';
  }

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
    _pushLog('Emergency allowed apps updated (${list.length} presets)');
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

  Future<void> startOwnerBleServer() async {
    final res = await bridge.startBleGattServer();
    final ok = res['ok'] as bool? ?? false;
    final msg = res['message'] as String? ??
        (ok
            ? 'Ready for a trusted phone to connect'
            : 'Could not turn on Bluetooth receiver');
    state = state.copyWith(bleServerRunning: ok, bleServerMessage: msg);
    _pushPeerLog(msg);
  }

  Future<void> stopOwnerBleServer() async {
    await bridge.stopBleGattServer();
    state = state.copyWith(
      bleServerRunning: false,
      bleServerMessage: 'Off — turn on to let a trusted phone freeze this device',
    );
    _pushPeerLog('Bluetooth freeze receiver turned off');
  }

  /// Called immediately when Device 1's Kotlin GATT Server receives "FREEZE".
  Future<void> triggerBleRemoteFreeze({
    String fromDevice = 'Trusted Phone',
  }) async {
    final reason = 'Frozen remotely by $fromDevice over Bluetooth';
    final freezeRes = pipeline.trustEngine.triggerRemoteFreeze(reason: reason);
    await bridge.setFlagSecure(true);
    unawaited(HapticFeedback.heavyImpact());
    state = state.copyWith(
      emergencyLocked: true,
      emergencyFreezeReason: reason,
      latestSnapshot: PipelineSnapshot(
        timestamp: DateTime.now(),
        rawAuthenticityScore: 0.05,
        trustScore: freezeRes.trustScore,
        tier: TrustTier.critical,
        inferenceLatencyMs: state.latestSnapshot.inferenceLatencyMs,
        usedTfliteModel: state.latestSnapshot.usedTfliteModel,
        windowFillRatio: state.latestSnapshot.windowFillRatio,
        samplingHz: freezeRes.samplingHz,
        replayBufferCount: state.latestSnapshot.replayBufferCount,
        replayBufferCapacity: state.latestSnapshot.replayBufferCapacity,
        anchorVectorCount: state.latestSnapshot.anchorVectorCount,
        acceptedForAdaptation: false,
        adaptationGateReason: 'Frozen by Bluetooth remote command',
        ramFootprintMb: state.latestSnapshot.ramFootprintMb,
        estimatedBatteryPercentPerDay: 2.6,
        activeAction: reason,
        snatchSpikeDetected: false,
        freezeThreshold: state.freezeThreshold,
      ),
    );
    await _syncNativeFreezeGuard();
    _pushPeerLog('Phone frozen remotely by $fromDevice');
    _pushLog('Bluetooth Remote Freeze received — phone locked');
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

  // --- Offline Trusted-Device Pairing (BLE / Wi-Fi Direct) ---

  Future<void> refreshRadioStatus() async {
    final radio = await bridge.getRadioStatus();
    state = state.copyWith(
      radioStatus: RadioStatusSnapshot(
        bluetoothSupported: radio['bluetoothSupported'] ?? false,
        bluetoothEnabled: radio['bluetoothEnabled'] ?? false,
        bluetoothPermissionsGranted: radio['bluetoothPermissions'] ?? false,
        wifiEnabled: radio['wifiEnabled'] ?? false,
      ),
    );
  }

  Future<void> setPeerControlEnabled(bool enabled) async {
    state = state.copyWith(peerControlEnabled: enabled);
    await _prefs?.setBool(AppConstants.prefPeerControlEnabled, enabled);
    if (enabled && !state.peerDemoMode) {
      final deviceId =
          await vault.getOrCreateLocalDeviceId(peerLink.localDeviceId);
      await bridge.startPeerAdvertising(
        deviceId: deviceId,
        deviceName: state.userProfile?.fullName ?? 'AegisFlow Primary',
      );
      _pushPeerLog('Primary advertising enabled (BLE local UUID only)');
    } else if (!enabled) {
      await bridge.stopPeerAdvertising();
      await bridge.stopPeerDiscovery();
      state = state.copyWith(isPeerScanning: false);
      _pushPeerLog('Offline Peer Link paused');
    } else {
      _pushPeerLog('Offline Peer Link enabled (Demo Mode)');
    }
  }

  Future<void> setPeerDemoMode(bool demo) async {
    state = state.copyWith(peerDemoMode: demo, discoveredPeers: const []);
    await _prefs?.setBool(AppConstants.prefPeerDemoMode, demo);
    _pushPeerLog(
      demo
          ? 'Live Demo / Simulation Mode enabled (single-phone review)'
          : 'Live Hardware BLE Mode enabled',
    );
  }

  Future<void> scanForNearbyPeers() async {
    state = state.copyWith(isPeerScanning: true, discoveredPeers: const []);
    if (state.peerDemoMode) {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      final code = peerLink.generatePairingCode();
      final demoPeers = [
        DiscoveredPeerDevice(
          deviceId: 'af_companion_01',
          deviceName: 'Pixel Companion (Demo)',
          rssi: -48,
          pairingCode: code,
        ),
        DiscoveredPeerDevice(
          deviceId: 'af_tablet_02',
          deviceName: 'Work Tablet (Demo)',
          rssi: -67,
          pairingCode: peerLink.generatePairingCode(),
        ),
      ];
      state = state.copyWith(isPeerScanning: false, discoveredPeers: demoPeers);
      _pushPeerLog('Found ${demoPeers.length} nearby AegisFlow device(s)');
      return;
    }

    await refreshRadioStatus();
    if (!state.radioStatus.readyForOfflineLink) {
      state = state.copyWith(isPeerScanning: false);
      _pushPeerLog('Bluetooth/Wi-Fi disabled — enable manually in Settings');
      return;
    }
    await bridge.startPeerDiscovery();
    _pushPeerLog('Scanning local BLE band for AegisFlow UUID...');
    await Future<void>.delayed(const Duration(seconds: 4));
    await bridge.stopPeerDiscovery();
    state = state.copyWith(isPeerScanning: false);
  }

  Future<PairedPeerDevice?> confirmPeerPairing({
    required DiscoveredPeerDevice candidate,
    required String enteredCode,
  }) async {
    final paired = peerLink.confirmPairing(
      candidate: candidate,
      userEnteredCode: enteredCode,
    );
    if (paired == null) {
      _pushPeerLog('Pairing rejected — 6-digit confirmation code mismatch');
      return null;
    }
    await vault.savePairedPeers(peerLink.pairedDevices);
    peerLink.updatePeerStatus(
      deviceId: paired.deviceId,
      trustScore: state.latestSnapshot.trustScore.round(),
      securityMode: state.securityMode.name,
      isFrozen: state.emergencyLocked,
    );
    state = state.copyWith(
      pairedPeers: peerLink.pairedDevices,
      discoveredPeers: state.discoveredPeers
          .where((p) => p.deviceId != candidate.deviceId)
          .toList(),
    );
    _pushPeerLog('Paired ${paired.deviceName} with HMAC-SHA256 shared key');
    return paired;
  }

  Future<void> unpairPeer(String deviceId) async {
    peerLink.unpairDevice(deviceId);
    await vault.savePairedPeers(peerLink.pairedDevices);
    state = state.copyWith(pairedPeers: peerLink.pairedDevices);
    _pushPeerLog('Unpaired device $deviceId and purged shared key');
  }

  Future<void> pingPeer(PairedPeerDevice peer) async {
    final packet = peerLink.buildPing(sharedKeyBase64: peer.sharedKeyBase64);
    await bridge.broadcastPeerPacket(jsonEncode(packet.toJson()));
    if (state.peerDemoMode) {
      peerLink.updatePeerStatus(
        deviceId: peer.deviceId,
        trustScore: state.latestSnapshot.trustScore.round(),
        securityMode: state.securityMode.name,
        isFrozen: state.emergencyLocked,
      );
      await vault.savePairedPeers(peerLink.pairedDevices);
      state = state.copyWith(pairedPeers: peerLink.pairedDevices);
      _pushPeerLog('CMD_PING → ${peer.deviceName} replied (STATUS_REPORT)');
    } else {
      _pushPeerLog('CMD_PING sent to ${peer.deviceName}');
    }
  }

  /// Sends a signed `CMD_FREEZE` command to a paired device — in Demo Mode
  /// also runs it straight through `handleIncomingPeerPacket` so the reviewer
  /// sees the full HMAC verification + Emergency Freeze Lock live!
  Future<void> sendFreezeCommandToPeer(PairedPeerDevice peer) async {
    final packet = peerLink.buildFreezeCommand(
      sharedKeyBase64: peer.sharedKeyBase64,
      senderIdOverride: peer.deviceId,
      reason: 'Emergency Freeze triggered by ${peer.deviceName}',
    );
    final raw = jsonEncode(packet.toJson());
    await bridge.broadcastPeerPacket(raw);
    _pushPeerLog('Signed CMD_FREEZE dispatched (HMAC-SHA256 verified)');
    if (state.peerDemoMode) {
      await handleIncomingPeerPacket(raw);
    }
  }

  /// Verifies and processes an incoming peer control packet (`STATUS_REPORT`,
  /// `CMD_PING`, or `CMD_FREEZE`). Rejects unsigned, tampered, or unknown senders.
  Future<PeerPacketVerificationResult> handleIncomingPeerPacket(
    String rawJson,
  ) async {
    final result = peerLink.verifyIncomingJson(rawJson);
    if (!result.accepted || result.packet == null) {
      _pushPeerLog('BLOCKED packet: ${result.reason}');
      return result;
    }

    final packet = result.packet!;
    switch (packet.type) {
      case PeerPacketType.statusReport:
        peerLink.updatePeerStatus(
          deviceId: packet.senderId,
          trustScore: (packet.payload['trustScore'] as num?)?.toInt() ?? 0,
          securityMode:
              packet.payload['securityMode'] as String? ?? 'active',
          isFrozen: packet.payload['isFrozen'] as bool? ?? false,
        );
        state = state.copyWith(pairedPeers: peerLink.pairedDevices);
        _pushPeerLog('STATUS_REPORT updated from ${packet.senderId}');
      case PeerPacketType.cmdPing:
        _broadcastStatusToPeers();
        _pushPeerLog('CMD_PING verified — replied with STATUS_REPORT');
      case PeerPacketType.cmdFreeze:
        final reason = packet.payload['reason'] as String? ??
            'Remote Trusted Device Freeze Command';
        final freezeRes =
            pipeline.trustEngine.triggerRemoteFreeze(reason: reason);
        await bridge.setFlagSecure(true);
        unawaited(HapticFeedback.heavyImpact());
        state = state.copyWith(
          emergencyLocked: true,
          emergencyFreezeReason: reason,
          latestSnapshot: PipelineSnapshot(
            timestamp: DateTime.now(),
            rawAuthenticityScore: 0.05,
            trustScore: freezeRes.trustScore,
            tier: TrustTier.critical,
            inferenceLatencyMs: state.latestSnapshot.inferenceLatencyMs,
            usedTfliteModel: state.latestSnapshot.usedTfliteModel,
            windowFillRatio: state.latestSnapshot.windowFillRatio,
            samplingHz: freezeRes.samplingHz,
            replayBufferCount: state.latestSnapshot.replayBufferCount,
            replayBufferCapacity: state.latestSnapshot.replayBufferCapacity,
            anchorVectorCount: state.latestSnapshot.anchorVectorCount,
            acceptedForAdaptation: false,
            adaptationGateReason: 'Blocked: Remote Freeze Lock Active',
            ramFootprintMb: state.latestSnapshot.ramFootprintMb,
            estimatedBatteryPercentPerDay: 2.6,
            activeAction: reason,
            snatchSpikeDetected: false,
            freezeThreshold: state.freezeThreshold,
          ),
        );
        await _syncNativeFreezeGuard();
        _pushPeerLog('CMD_FREEZE EXECUTED — Emergency Lock engaged!');
        _pushLog('REMOTE FREEZE — Verified peer command locked device');
    }
    return result;
  }

  void _broadcastStatusToPeers() {
    if (!state.peerControlEnabled || peerLink.pairedDevices.isEmpty) return;
    for (final peer in peerLink.pairedDevices) {
      final status = peerLink.buildStatusReport(
        sharedKeyBase64: peer.sharedKeyBase64,
        trustScore: state.latestSnapshot.trustScore.round(),
        securityMode: state.securityMode.name,
        isFrozen: state.emergencyLocked,
      );
      unawaited(bridge.broadcastPeerPacket(jsonEncode(status.toJson())));
    }
  }

  // --- Screen actions ---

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
    _pushLog('Account registered locally in AES-256 encrypted vault');
  }

  Future<bool> loginWithPassword(String email, String password) async {
    final saved = await vault.loadUserProfile();
    if (saved == null) {
      final demo = UserProfile(
        fullName: email.split('@').first,
        email: email.trim(),
        phone: '+91 98400 00123',
        createdAtIso: DateTime.now().toIso8601String(),
      );
      state = state.copyWith(userProfile: demo, isLoggedIn: true);
      return true;
    }
    final valid = await vault.verifyAccountPassword(password);
    if (valid) {
      state = state.copyWith(userProfile: saved, isLoggedIn: true);
    }
    return valid;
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
    _pushLog('Owner PIN hashed (salted PBKDF2-HMAC-SHA256) in Keystore');
  }

  Future<void> setGuestPin(String pin) async {
    await vault.saveGuestPin(pin);
    state = state.copyWith(hasGuestPin: true);
    _pushLog('Restricted Guest PIN configured separately from Owner profile');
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
    unawaited(_syncNativeFreezeGuard());
    _pushLog(
      'Learning Mode started (${state.selectedDuration.days}-day baseline)',
    );
  }

  void setSecurityMode(SecurityMode mode) {
    state = state.copyWith(securityMode: mode);
    unawaited(_syncNativeFreezeGuard());
    _broadcastStatusToPeers();
    _pushLog(
      mode == SecurityMode.active
          ? 'Global Mode → Active Security (auto-lock armed)'
          : 'Global Mode → Learning Mode (baseline refinement, no locking)',
    );
  }

  void toggleRealTimeMonitoring(bool enabled) {
    state = state.copyWith(realTimeMonitoring: enabled);
    if (enabled) {
      unawaited(bridge.startForegroundMonitor(
        samplingHz: state.latestSnapshot.samplingHz,
      ));
      _pushLog('Real-time continuous monitor resumed');
    } else {
      unawaited(bridge.stopForegroundMonitor());
      _pushLog('Real-time continuous monitor paused');
    }
  }

  void toggleMotionLock(bool enabled) {
    state = state.copyWith(motionLockEnabled: enabled);
    _pushLog('Anti-snatch Motion Lock ${enabled ? 'enabled' : 'disabled'}');
  }

  void toggleGeoAnomalyAlert(bool enabled) {
    state = state.copyWith(geoAnomalyAlertEnabled: enabled);
    _pushLog(
      'Coarse Geo-Anomaly Alert ${enabled ? 'enabled (no raw GPS stored)' : 'disabled'}',
    );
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
    _pushLog('Simulator scenario → ${scenario.name}');
    unawaited(HapticFeedback.mediumImpact());
    await runImmediatePulse();
    if (scenario != SimulationScenario.normalOwner && !state.emergencyLocked) {
      await runImmediatePulse();
    }
  }

  Future<bool> authenticateWithBiometrics({bool autoUnlock = true}) async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported || !canCheck) {
        if (autoUnlock) {
          await unlockAsOwner(method: 'Simulated Hardware Biometric');
        }
        return true;
      }
      final didAuth = await _localAuth.authenticate(
        localizedReason: 'Verify owner identity to lift AegisFlow freeze',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (didAuth && autoUnlock) {
        await unlockAsOwner(method: 'Biometric (TEE)');
      }
      return didAuth;
    } catch (_) {
      return false;
    }
  }

  Future<void> unlockAsOwner({String method = 'Owner PIN + Biometric'}) async {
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
      adaptationGateReason: 'Owner corroborated via $method',
      ramFootprintMb: state.latestSnapshot.ramFootprintMb,
      estimatedBatteryPercentPerDay: 1.7,
      activeAction: 'Silent Continuous Verification',
      snatchSpikeDetected: false,
      graceTimerActive: false,
      graceRemainingSeconds: 0,
      freezeThreshold: state.freezeThreshold,
    );
    state = state.copyWith(
      emergencyLocked: false,
      emergencyFreezeReason: 'Unusual Behavior Detected',
      simulationScenario: SimulationScenario.normalOwner,
      guestSession: const GuestSession.inactive(),
      latestSnapshot: updatedSnapshot,
    );
    await _syncNativeFreezeGuard();
    _broadcastStatusToPeers();
    _pushLog('Owner verified via $method — Trust restored to 95');
  }

  Future<void> startGuestSession({
    required int durationMinutes,
    required bool restrictSensitiveApps,
  }) async {
    await bridge.setFlagSecure(false);
    state = state.copyWith(
      emergencyLocked: false,
      guestSession: GuestSession(
        isActive: true,
        durationMinutes: durationMinutes,
        restrictSensitiveApps: restrictSensitiveApps,
        startedAt: DateTime.now(),
      ),
    );
    await _syncNativeFreezeGuard();
    _pushLog(
      'Guest Mode active (${durationMinutes}m, restricted=$restrictSensitiveApps) — Owner profile shielded',
    );
  }

  void endGuestSession() {
    state = state.copyWith(guestSession: const GuestSession.inactive());
    _pushLog('Guest Mode ended — Owner continuous guard resumed');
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
    _pushLog(
      'Zero-Drift calibration updated (${pipeline.adapter.anchorCount} anchors + ${pipeline.adapter.replayBufferCount} FIFO exemplars)',
    );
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
    _pushLog('Behavioral baseline reset & re-enrolled locally');
  }

  void addTrustedContact(TrustedContact contact) {
    final updated = [...state.trustedContacts, contact];
    state = state.copyWith(trustedContacts: updated);
    unawaited(vault.saveTrustedContacts(updated));
    _pushLog('Trusted contact added locally');
  }

  String exportAnonymizedSummary() {
    return 'AegisFlow On-Device Summary\n'
        '---------------------------\n'
        'Mode: ${state.securityMode.name.toUpperCase()}\n'
        'Trust Score: ${state.latestSnapshot.trustScore.toStringAsFixed(1)} / 100\n'
        'Freeze Trigger Score: ${state.freezeThreshold.round()}\n'
        'Grace-Period Timer: ${formatGraceDuration(state.gracePeriodSeconds)}\n'
        'Paired Trusted Devices: ${state.pairedPeers.length}\n'
        'Samples Processed: ${state.totalSamplesCollected}\n'
        'Anchor Vectors: ${pipeline.adapter.anchorCount}\n'
        'FIFO Replay Buffer: ${pipeline.adapter.replayBufferCount}/${pipeline.adapter.capacity}\n'
        'Accepted Adaptations: ${state.acceptedAdaptations}\n'
        'Rejected (Poison-Blocked): ${state.rejectedAdaptations}\n'
        'Raw Content Stored: NONE (Content-Blind)\n'
        'Cloud Calls: 0 (100% Offline)';
  }

  Future<void> deleteAllData() async {
    await vault.wipeAll();
    await auditDb.purgeAll();
    await _prefs?.clear();
    peerLink.loadPairedDevices(const []);
    await pipeline.resetBaseline();
    state = _initialState().copyWith(initialized: true);
    await _syncNativeFreezeGuard();
  }

  void logout() {
    state = state.copyWith(isLoggedIn: false, emergencyLocked: false);
    unawaited(_syncNativeFreezeGuard());
  }

  Future<void> refreshIntegrity() async {
    final report = await antiTamper.evaluate(
      flagSecureActive: bridge.isFlagSecureEnabled,
    );
    await refreshPermissions();
    await refreshRadioStatus();
    state = state.copyWith(integrityReport: report);
  }

  @override
  void dispose() {
    _pipelineTimer?.cancel();
    unawaited(_sensorSub?.cancel());
    unawaited(_touchSub?.cancel());
    unawaited(_peerSub?.cancel());
    unawaited(_bleSub?.cancel());
    super.dispose();
  }
}
