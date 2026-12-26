/// Application-wide constants for AegisFlow.
///
/// Contains strict privacy-by-design invariants, trust-score thresholds,
/// pipeline window geometry, and platform channel identifiers.
class AppConstants {
  AppConstants._();

  static const String appName = 'AegisFlow';
  static const String appTagline = 'Protect Your Device Behaviorally';
  static const String privacyBadge = '100% On-Device';
  static const String versionLabel = 'v1.0.0 • Zero-Drift Engine';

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
  static const double adaptationTrustThreshold = 85.0; // tau_adapt = 0.85

  // EWMA smoothing parameters.
  static const double ewmaAlphaNormal = 0.24;
  static const double ewmaAlphaRapidDrop = 0.58;
  static const int hysteresisConsecutiveBreach = 2;
  static const int hysteresisConsecutiveRecover = 3;

  // Inference latency target.
  static const double targetMaxLatencyMs = 20.0;

  // Platform channel names (Kotlin Android bridge).
  static const String methodChannelName = 'com.aegisflow.security/bridge';
  static const String sensorEventChannelName = 'com.aegisflow.security/sensors';
  static const String touchEventChannelName = 'com.aegisflow.security/touch';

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
}
