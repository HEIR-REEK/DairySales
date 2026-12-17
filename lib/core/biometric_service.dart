import 'package:local_auth/local_auth.dart';

/// Optional device unlock. This is not cloud authentication.
class BiometricService {
  BiometricService({LocalAuthentication? auth}) : _auth = auth ?? LocalAuthentication();
  final LocalAuthentication _auth;
  Future<bool> get canUseBiometrics async {
    try { return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics; }
    catch (_) { return false; }
  }
  Future<List<BiometricType>> get availableBiometrics async {
    try { return await _auth.getAvailableBiometrics(); }
    catch (_) { return const []; }
  }
  Future<bool> authenticate() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      return await _auth.authenticate(
        localizedReason: 'Unlock DairyTrack to access your farm records',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true, useErrorDialogs: true),
      );
    } catch (_) { return false; }
  }
}
