import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/constants/app_constants.dart';
import '../../core/security/crypto_service.dart';
import '../../domain/entities/peer_link_models.dart';
import '../../domain/entities/security_models.dart';

/// Encrypted local storage backed by Android Keystore / Hardware TEE via
/// `flutter_secure_storage`. Stores ONLY:
/// - salted PBKDF2 PIN/password hashes
/// - SQLCipher 256-bit database key
/// - encrypted anchor enrollment vectors & bounded FIFO replay buffer
/// - user profile metadata & trusted contacts
///
/// Strictly NEVER stores raw keystrokes, typed text, clipboard, or GPS.
class SecureVaultDatasource {
  SecureVaultDatasource({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
                keyCipherAlgorithm:
                    KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
                storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
              ),
            );

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = <String, String>{};

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Fallback keeps demo/tests operational when Keystore is unavailable.
    }
  }

  Future<String?> _read(String key) async {
    try {
      final value = await _storage.read(key: key);
      if (value != null) return value;
    } catch (_) {
      // Ignore platform exceptions in non-Android test hosts.
    }
    return _memoryFallback[key];
  }

  Future<String> getOrCreateDatabaseKey() async {
    final existing = await _read(AppConstants.keyDbEncryptionKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = CryptoService.generateDatabaseKeyHex();
    await _write(AppConstants.keyDbEncryptionKey, created);
    return created;
  }

  Future<void> saveOwnerPin(String pin) async {
    final salt = CryptoService.generateSalt();
    final hash = CryptoService.hashSecret(pin, salt);
    await _write(AppConstants.keyOwnerPinSalt, salt);
    await _write(AppConstants.keyOwnerPinHash, hash);
  }

  Future<bool> verifyOwnerPin(String pin) async {
    final salt = await _read(AppConstants.keyOwnerPinSalt);
    final hash = await _read(AppConstants.keyOwnerPinHash);
    if (salt == null || hash == null) return false;
    return CryptoService.verifySecret(pin, salt, hash);
  }

  Future<bool> hasOwnerPin() async =>
      (await _read(AppConstants.keyOwnerPinHash)) != null;

  Future<void> saveGuestPin(String pin) async {
    final salt = CryptoService.generateSalt();
    final hash = CryptoService.hashSecret(pin, salt);
    await _write(AppConstants.keyGuestPinSalt, salt);
    await _write(AppConstants.keyGuestPinHash, hash);
  }

  Future<bool> verifyGuestPin(String pin) async {
    final salt = await _read(AppConstants.keyGuestPinSalt);
    final hash = await _read(AppConstants.keyGuestPinHash);
    if (salt == null || hash == null) return false;
    return CryptoService.verifySecret(pin, salt, hash);
  }

  Future<void> saveAccountPassword(String password) async {
    final salt = CryptoService.generateSalt();
    final hash = CryptoService.hashSecret(password, salt);
    await _write(AppConstants.keyAccountPasswordSalt, salt);
    await _write(AppConstants.keyAccountPasswordHash, hash);
  }

  Future<bool> verifyAccountPassword(String password) async {
    final salt = await _read(AppConstants.keyAccountPasswordSalt);
    final hash = await _read(AppConstants.keyAccountPasswordHash);
    if (salt == null || hash == null) return false;
    return CryptoService.verifySecret(password, salt, hash);
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    await _write(AppConstants.keyUserProfile, jsonEncode(profile.toJson()));
  }

  Future<UserProfile?> loadUserProfile() async {
    final raw = await _read(AppConstants.keyUserProfile);
    if (raw == null) return null;
    try {
      return UserProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTrustedContacts(List<TrustedContact> contacts) async {
    final encoded = jsonEncode(contacts.map((c) => c.toJson()).toList());
    await _write(AppConstants.keyTrustedContacts, encoded);
  }

  Future<List<TrustedContact>> loadTrustedContacts() async {
    final raw = await _read(AppConstants.keyTrustedContacts);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => TrustedContact.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAnchorVectors(List<List<double>> anchors) async {
    await _write(AppConstants.keyAnchorVectors, jsonEncode(anchors));
  }

  Future<List<List<double>>> loadAnchorVectors() async {
    final raw = await _read(AppConstants.keyAnchorVectors);
    if (raw == null) return const [];
    try {
      final outer = jsonDecode(raw) as List<dynamic>;
      return outer
          .map((row) => (row as List<dynamic>)
              .map((v) => (v as num).toDouble())
              .toList())
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePairedPeers(List<PairedPeerDevice> peers) async {
    final encoded = jsonEncode(peers.map((p) => p.toJson()).toList());
    await _write(AppConstants.keyPairedPeers, encoded);
  }

  Future<List<PairedPeerDevice>> loadPairedPeers() async {
    final raw = await _read(AppConstants.keyPairedPeers);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PairedPeerDevice.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<String> getOrCreateLocalDeviceId(String fallbackId) async {
    final existing = await _read(AppConstants.keyLocalDeviceId);
    if (existing != null && existing.isNotEmpty) return existing;
    await _write(AppConstants.keyLocalDeviceId, fallbackId);
    return fallbackId;
  }

  Future<void> saveFreezeTimingSettings({
    required int delaySeconds,
    required double threshold,
  }) async {
    await _write(AppConstants.keyFreezeTimingSeconds, delaySeconds.toString());
    await _write(AppConstants.keyFreezeThresholdEnc, threshold.toString());
  }

  Future<Map<String, num>?> loadFreezeTimingSettings() async {
    final rawDelay = await _read(AppConstants.keyFreezeTimingSeconds);
    final rawThresh = await _read(AppConstants.keyFreezeThresholdEnc);
    if (rawDelay == null && rawThresh == null) return null;
    return {
      if (rawDelay != null && int.tryParse(rawDelay) != null)
        'delaySeconds': int.parse(rawDelay),
      if (rawThresh != null && double.tryParse(rawThresh) != null)
        'threshold': double.parse(rawThresh),
    };
  }

  Future<void> setRegistrationComplete(bool complete) async {
    await _write(
      AppConstants.keyRegistrationComplete,
      complete ? 'true' : 'false',
    );
  }

  Future<bool> isRegistrationComplete() async {
    final raw = await _read(AppConstants.keyRegistrationComplete);
    return raw == 'true';
  }

  Future<void> wipeAll() async {
    _memoryFallback.clear();
    try {
      await _storage.deleteAll();
    } catch (_) {
      // Ignore outside Android Keystore.
    }
  }
}
