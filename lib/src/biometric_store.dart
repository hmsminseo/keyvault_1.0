import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Stores the vault key in Android Keystore-backed storage.
///
/// `flutter_secure_storage` wraps the key with AES-GCM in the Android
/// Keystore, uses StrongBox when the device has it, and asks for a strong
/// biometric before a read. `local_auth` checks that biometrics exist and
/// confirms the user before the key is first stored. The master password
/// does not go through this path.
abstract class BiometricStore {
  Future<bool> get isAvailable;

  Future<bool> protect({
    required String title,
    required String reason,
    required String cancel,
    required Uint8List vaultKey,
  });

  Future<Uint8List?> reveal({
    required String title,
    required String reason,
    required String cancel,
  });

  Future<void> clear();
}

class UnavailableBiometric implements BiometricStore {
  @override
  Future<bool> get isAvailable async => false;

  @override
  Future<void> clear() async {}

  @override
  Future<bool> protect({
    required String title,
    required String reason,
    required String cancel,
    required Uint8List vaultKey,
  }) async {
    return false;
  }

  @override
  Future<Uint8List?> reveal({
    required String title,
    required String reason,
    required String cancel,
  }) async {
    return null;
  }
}

class PlatformBiometric implements BiometricStore {
  PlatformBiometric({LocalAuthentication? auth, FlutterSecureStorage? storage})
    : _auth = auth ?? LocalAuthentication(),
      _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'vault_key_b64';
  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  AndroidOptions _options({
    required String title,
    required String reason,
    required String cancel,
  }) {
    return AndroidOptions.biometric(
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      biometricPromptTitle: title,
      biometricPromptSubtitle: reason,
      biometricPromptNegativeButton: cancel,
      preferencesKeyPrefix: 'keyvault',
      storageNamespace: 'keyvault_vault_key',
    );
  }

  @override
  Future<bool> get isAvailable async {
    try {
      final supported = await _auth.isDeviceSupported();
      final biometrics = await _auth.canCheckBiometrics;
      return supported && biometrics;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> protect({
    required String title,
    required String reason,
    required String cancel,
    required Uint8List vaultKey,
  }) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!ok) {
        return false;
      }
      await _storage.write(
        key: _key,
        value: base64Encode(vaultKey),
        aOptions: _options(title: title, reason: reason, cancel: cancel),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Uint8List?> reveal({
    required String title,
    required String reason,
    required String cancel,
  }) async {
    try {
      final stored = await _storage.read(
        key: _key,
        aOptions: _options(title: title, reason: reason, cancel: cancel),
      );
      if (stored == null || stored.isEmpty) {
        return null;
      }
      return Uint8List.fromList(base64Decode(stored));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(
        key: _key,
        aOptions: const AndroidOptions.biometric(
          enforceBiometrics: false,
          preferencesKeyPrefix: 'keyvault',
          storageNamespace: 'keyvault_vault_key',
        ),
      );
    } catch (_) {}
  }
}

void wipeBytes(Uint8List bytes) {
  bytes.fillRange(0, bytes.length, 0);
}
