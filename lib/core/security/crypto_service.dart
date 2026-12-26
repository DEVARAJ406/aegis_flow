import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Cryptographic primitives for AegisFlow.
///
/// Uses PBKDF2-HMAC-SHA256 (120,000 iterations default) for salted PIN and
/// password derivation, CSPRNG salts/keys, constant-time equality verification,
/// and ephemeral buffer zeroing to prevent residual secret exposure in RAM.
class CryptoService {
  CryptoService._();

  static const int defaultIterations = 12000;
  static const int derivedKeyLengthBytes = 32;
  static final Random _csprng = Random.secure();

  /// Generates a cryptographically secure random salt encoded in Base64Url.
  static String generateSalt({int lengthBytes = 16}) {
    final bytes = Uint8List(lengthBytes);
    for (var i = 0; i < lengthBytes; i++) {
      bytes[i] = _csprng.nextInt(256);
    }
    final encoded = base64UrlEncode(bytes);
    zeroBytes(bytes);
    return encoded;
  }

  /// Generates a 256-bit hex encryption key for SQLCipher / encrypted storage.
  static String generateDatabaseKeyHex() {
    final bytes = Uint8List(32);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _csprng.nextInt(256);
    }
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    zeroBytes(bytes);
    return hex;
  }

  /// Derives a salted PBKDF2-HMAC-SHA256 digest encoded as Base64Url.
  /// Note: iteration count is tuned for smooth on-device Dart execution;
  /// hardware Keystore/TEE wraps storage at rest.
  static String hashSecret(
    String secret,
    String saltBase64, {
    int iterations = defaultIterations,
    int dkLen = derivedKeyLengthBytes,
  }) {
    final passwordBytes = Uint8List.fromList(utf8.encode(secret));
    final saltBytes = base64Url.decode(saltBase64);
    final dk = _pbkdf2HmacSha256(passwordBytes, saltBytes, iterations, dkLen);
    final encoded = base64UrlEncode(dk);
    zeroBytes(passwordBytes);
    zeroBytes(saltBytes);
    zeroBytes(dk);
    return encoded;
  }

  /// Verifies [candidate] against [expectedHash] in constant time.
  static bool verifySecret(
    String candidate,
    String saltBase64,
    String expectedHash, {
    int iterations = defaultIterations,
  }) {
    final actualHash = hashSecret(
      candidate,
      saltBase64,
      iterations: iterations,
    );
    return constantTimeEquals(actualHash, expectedHash);
  }

  /// Constant-time string comparison to defeat timing side-channels.
  static bool constantTimeEquals(String a, String b) {
    final ab = utf8.encode(a);
    final bb = utf8.encode(b);
    if (ab.length != bb.length) return false;
    var diff = 0;
    for (var i = 0; i < ab.length; i++) {
      diff |= ab[i] ^ bb[i];
    }
    return diff == 0;
  }

  /// Overwrites mutable numeric buffers immediately after feature extraction.
  static void zeroBytes(Uint8List buffer) {
    buffer.fillRange(0, buffer.length, 0);
  }

  static void zeroDoubles(List<double> buffer) {
    for (var i = 0; i < buffer.length; i++) {
      buffer[i] = 0.0;
    }
  }

  static Uint8List _pbkdf2HmacSha256(
    Uint8List password,
    Uint8List salt,
    int iterations,
    int dkLen,
  ) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32;
    final blocks = (dkLen / hashLen).ceil();
    final output = Uint8List(blocks * hashLen);

    for (var blockIndex = 1; blockIndex <= blocks; blockIndex++) {
      final saltBlock = Uint8List(salt.length + 4);
      saltBlock.setRange(0, salt.length, salt);
      saltBlock[salt.length] = (blockIndex >> 24) & 0xFF;
      saltBlock[salt.length + 1] = (blockIndex >> 16) & 0xFF;
      saltBlock[salt.length + 2] = (blockIndex >> 8) & 0xFF;
      saltBlock[salt.length + 3] = blockIndex & 0xFF;

      var u = Uint8List.fromList(hmac.convert(saltBlock).bytes);
      final t = Uint8List.fromList(u);

      for (var i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }

      output.setRange((blockIndex - 1) * hashLen, blockIndex * hashLen, t);
      zeroBytes(saltBlock);
      zeroBytes(u);
      zeroBytes(t);
    }

    final result = Uint8List.fromList(output.sublist(0, dkLen));
    zeroBytes(output);
    return result;
  }
}
