import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// App lock: biometrics (fingerprint / face) with a PIN fallback.
///
/// The PIN is never stored. We keep a PBKDF2-HMAC-SHA256 hash (210k
/// iterations, random salt) in the Android Keystore / iOS Keychain via
/// flutter_secure_storage, and rate-limit attempts.
class AppLockService {
  AppLockService({FlutterSecureStorage? storage, LocalAuthentication? auth})
      : _storage = storage ?? const FlutterSecureStorage(),
        _auth = auth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _auth;
  static const _kPin = 'applock.pin.v1';
  static const _kFails = 'applock.fails';
  static const _kLockedUntil = 'applock.lockedUntil';
  static const iterations = 210000;

  Future<bool> hasPin() async => (await _storage.read(key: _kPin)) != null;

  Future<void> setPin(String pin) async {
    final salt = Uint8List.fromList(List.generate(16, (_) => Random.secure().nextInt(256)));
    final hash = await hashPin(pin, salt);
    await _storage.write(key: _kPin, value: jsonEncode({'s': base64Encode(salt), 'h': base64Encode(hash), 'i': iterations}));
  }

  Future<void> clearPin() => _storage.delete(key: _kPin);

  static Future<List<int>> hashPin(String pin, List<int> salt, {int iter = iterations}) async {
    final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iter, bits: 256);
    final key = await kdf.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    return key.extractBytes();
  }

  /// Remaining lockout after repeated wrong PINs (exponential backoff).
  Future<Duration> lockoutRemaining() async {
    final until = int.tryParse(await _storage.read(key: _kLockedUntil) ?? '');
    if (until == null) return Duration.zero;
    final d = DateTime.fromMillisecondsSinceEpoch(until).difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  Future<bool> verifyPin(String pin) async {
    if (await lockoutRemaining() > Duration.zero) return false;
    final raw = await _storage.read(key: _kPin);
    if (raw == null) return false;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final expected = base64Decode(j['h'] as String);
    final got = await hashPin(pin, base64Decode(j['s'] as String), iter: j['i'] as int);
    var diff = expected.length ^ got.length;
    for (var i = 0; i < min(expected.length, got.length); i++) {
      diff |= expected[i] ^ got[i];
    }
    if (diff == 0) {
      await _storage.delete(key: _kFails);
      return true;
    }
    final fails = int.parse(await _storage.read(key: _kFails) ?? '0') + 1;
    await _storage.write(key: _kFails, value: '$fails');
    if (fails >= 5) {
      final wait = Duration(seconds: 30 * (1 << min(fails - 5, 6)));
      await _storage.write(key: _kLockedUntil, value: '${DateTime.now().add(wait).millisecondsSinceEpoch}');
    }
    return false;
  }

  Future<bool> biometricsAvailable() async {
    try {
      return await _auth.canCheckBiometrics && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateBiometric(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, biometricOnly: true);
    } catch (_) {
      return false;
    }
  }
}
