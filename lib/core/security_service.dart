import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'biometric_service.dart';

class PinResult {
  const PinResult(
      {required this.ok, this.lockSeconds = 0, this.attemptsLeft = 0});
  final bool ok;
  final int lockSeconds;
  final int attemptsLeft;
}

/// PIN + optional biometrics. Only a salted, iterated hash of the PIN is stored,
/// in Android Keystore-backed secure storage. Wrong guesses trigger lockouts.
class SecurityService {
  SecurityService._();
  static final SecurityService i = SecurityService._();
  static const pinLength = 4;
  static const legacyPinLength = 6;
  static const _maxFree = 5;

  /// Existing installs predate the stored length and used six-digit PINs.
  Future<int> get savedPinLength async =>
      int.tryParse(await _s.read(key: 'pin_length') ?? '') ?? legacyPinLength;

  final _s = const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));
  final bio = BiometricService();

  Future<bool> get hasPin async => (await _s.read(key: 'pin_hash')) != null;
  Future<bool> get biometricsEnabled async =>
      (await _s.read(key: 'bio')) == '1';
  Future<void> setBiometrics(bool on) =>
      _s.write(key: 'bio', value: on ? '1' : '0');

  String _hash(String salt, String pin) {
    List<int> bytes = utf8.encode('$salt:$pin');
    for (var k = 0; k < 5000; k++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  Future<void> setPin(String pin) async {
    final r = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
    await _s.write(key: 'pin_salt', value: salt);
    await _s.write(key: 'pin_hash', value: _hash(salt, pin));
    await _s.write(key: 'pin_length', value: pin.length.toString());
    await _s.write(key: 'fails', value: '0');
    await _s.delete(key: 'lock_until');
  }

  Future<PinResult> verify(String pin) async {
    final until = DateTime.tryParse(await _s.read(key: 'lock_until') ?? '');
    if (until != null && until.isAfter(DateTime.now())) {
      return PinResult(
          ok: false,
          lockSeconds: until.difference(DateTime.now()).inSeconds + 1);
    }
    final salt = await _s.read(key: 'pin_salt') ?? '';
    final stored = await _s.read(key: 'pin_hash');
    if (stored != null && _hash(salt, pin) == stored) {
      await _s.write(key: 'fails', value: '0');
      await _s.delete(key: 'lock_until');
      return const PinResult(ok: true);
    }
    final fails = (int.tryParse(await _s.read(key: 'fails') ?? '0') ?? 0) + 1;
    await _s.write(key: 'fails', value: '$fails');
    if (fails >= _maxFree) {
      final secs = min(900, 30 * pow(2, fails - _maxFree).toInt());
      await _s.write(
          key: 'lock_until',
          value: DateTime.now().add(Duration(seconds: secs)).toIso8601String());
      return PinResult(ok: false, lockSeconds: secs);
    }
    return PinResult(ok: false, attemptsLeft: _maxFree - fails);
  }
}
