import 'package:local_auth/local_auth.dart';
import 'package:flutter/services.dart';

/// Result of a biometric authentication attempt.
enum BiometricResult {
  success,
  failure,
  notAvailable, // device has no biometrics enrolled/supported
  lockedOut,    // too many failed attempts
  cancelled,    // user dismissed
}

class BiometricService {
  BiometricService._();
  static final instance = BiometricService._();

  final _auth = LocalAuthentication();

  /// Returns true if the device supports AND has biometrics enrolled.
  Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      if (!canCheck || !isSupported) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Returns the type label for display ("Fingerprint", "Face ID", etc.).
  Future<String> getBiometricLabel() async {
    try {
      final enrolled = await _auth.getAvailableBiometrics();
      if (enrolled.contains(BiometricType.face)) return 'Face ID';
      if (enrolled.contains(BiometricType.fingerprint)) return 'Fingerprint';
      if (enrolled.contains(BiometricType.iris)) return 'Iris Scan';
      return 'Biometrics';
    } catch (_) {
      return 'Biometrics';
    }
  }

  /// Prompts the system biometric dialog and returns the result.
  Future<BiometricResult> authenticate({
    String reason = 'Verify your identity to access FORGE',
  }) async {
    try {
      final success = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,          // allow PIN/pattern fallback
        sensitiveTransaction: true,
        persistAcrossBackgrounding: true, // keep dialog alive if app is backgrounded
      );
      return success ? BiometricResult.success : BiometricResult.failure;
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.noCredentialsSet:
        case LocalAuthExceptionCode.noBiometricsEnrolled:
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
          return BiometricResult.notAvailable;
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          return BiometricResult.lockedOut;
        default:
          return BiometricResult.cancelled;
      }
    } on PlatformException {
      return BiometricResult.cancelled;
    } catch (_) {
      return BiometricResult.failure;
    }
  }
}
