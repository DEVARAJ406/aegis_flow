/// Application-wide constants for AegisFlow.
///
/// Contains strict privacy-by-design invariants, trust-score thresholds,
/// pipeline window geometry, and platform channel identifiers.
class AppConstants {
  AppConstants._();

  static const String appName = 'AegisFlow';
  static const String appTagline = 'Protect Your Device Behaviorally';
  static const String privacyBadge = '100% On-Device';
  static const String versionLabel = 'v1.1.0 • Zero-Drift + Peer Link';

  // Feature vector contract shared with TFLite flatbuffer.
  static const int featureVectorSize = 32;
  static const String tfliteModelAssetPath =
      'assets/models/aegisflow_quant_int8.tflite';

  // Pipeline sliding window geometry (2-5s frames per spec).
  static const int windowDurationMs = 3000;
  static const int windowStrideMs = 1500;
  static const int nominalSamplingHz = 30;
  static const int elevatedSamplingHz = 50;
  static const int replayBufferCapacity = 64;
  static const int anchorVectorCount = 12;

  // Trust Score Engine thresholds (T_t in [0, 100]).
  static const double highTrustThreshold = 70.0;
  static const double criticalRiskThreshold = 40.0;
  static const double minFreezeThreshold = 20.0;
  static const double maxFreezeThreshold = 70.0;
  static const double defaultFreezeThreshold = 40.0;
  static const double adaptationTrustThreshold = 85.0; // tau_adapt = 0.85

  // Custom freeze timing presets (seconds): 5s, 10s, 30s, 1m, 5m, 10m.
  static const List<int> gracePeriodPresetsSeconds = [5, 10, 30, 60, 300, 600];
  static const int defaultGracePeriodSeconds = 30;

  // EWMA smoothing parameters.
  static const double ewmaAlphaNormal = 0.24;
  static const double ewmaAlphaRapidDrop = 0.58;
  static const int hysteresisConsecutiveBreach = 2;
  static const int hysteresisConsecutiveRecover = 3;

  // Inference latency target.
  static const double targetMaxLatencyMs = 20.0;

  // Offline Bluetooth (BLE) Remote Freeze GATT UUIDs.
  static const int peerPacketMaxSkewSeconds = 120;
  static const String peerServiceUuid = '7f94c1a0-5b82-4e11-9d2c-ae615f10b001';
  static const String bleFreezeServiceUuid =
      '7f94c1a0-5b82-4e11-9d2c-ae615f10b001';
  static const String bleFreezeCharacteristicUuid =
      '7f94c1a0-5b82-4e11-9d2c-ae615f10b002';

  // Platform channel names (Kotlin Android bridge).
  static const String methodChannelName = 'com.aegisflow.security/bridge';
  static const String sensorEventChannelName = 'com.aegisflow.security/sensors';
  static const String touchEventChannelName = 'com.aegisflow.security/touch';
  static const String peerEventChannelName = 'com.aegisflow.security/peer';
  static const String bleMethodChannelName = 'com.aegisflow.security/ble';
  static const String bleEventChannelName = 'com.aegisflow.security/ble_events';

  // Default emergency-allowed Android packages when device is frozen.
  static const List<String> defaultEmergencyAllowedApps = [
    'com.aegisflow.security',
    'com.android.dialer',
    'com.google.android.dialer',
    'com.samsung.android.dialer',
    'com.android.contacts',
    'com.google.android.contacts',
    'com.android.mms',
    'com.google.android.apps.messaging',
    'com.android.settings',
    'com.android.emergency',
  ];

  // SharedPreferences keys (non-secret UX config).
  static const String prefGracePeriodSeconds = 'af_grace_period_sec';
  static const String prefFreezeThreshold = 'af_freeze_threshold';
  static const String prefEmergencyAllowedApps = 'af_emergency_allowed_apps';
  static const String prefCustomAllowedPackages = 'af_custom_allowed_pkgs';
  static const String prefPeerControlEnabled = 'af_peer_control_enabled';
  static const String prefPeerDemoMode = 'af_peer_demo_mode';
  static const String prefDarkMode = 'af_dark_mode';

  // Secure storage keys (Android Keystore / Hardware TEE backed).
  static const String keyOwnerPinHash = 'af_owner_pin_hash';
  static const String keyOwnerPinSalt = 'af_owner_pin_salt';
  static const String keyGuestPinHash = 'af_guest_pin_hash';
  static const String keyGuestPinSalt = 'af_guest_pin_salt';
  static const String keyAccountPasswordHash = 'af_acct_pwd_hash';
  static const String keyAccountPasswordSalt = 'af_acct_pwd_salt';
  static const String keyDbEncryptionKey = 'af_sqlcipher_key';
  static const String keyAnchorVectors = 'af_anchor_vectors_enc';
  static const String keyReplayBuffer = 'af_replay_buffer_enc';
  static const String keyUserProfile = 'af_user_profile_enc';
  static const String keyTrustedContacts = 'af_trusted_contacts_enc';
  static const String keyPairedPeers = 'af_paired_peers_enc';
  static const String keyLocalDeviceId = 'af_local_device_id';
  static const String keyFreezeTimingSeconds = 'af_freeze_timing_sec_enc';
  static const String keyFreezeThresholdEnc = 'af_freeze_threshold_enc';
}
