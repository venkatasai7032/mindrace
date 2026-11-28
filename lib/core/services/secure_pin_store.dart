import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../utils/pin_hasher.dart';

/// Stores the salted hash of the parent PIN in the Android Keystore-backed
/// secure storage, namespaced per parent account (a shared family phone may be
/// signed into more than one account over time).
class SecurePinStore {
  SecurePinStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  String _saltKey(String uid) => 'mindrace.pin.salt.$uid';
  String _hashKey(String uid) => 'mindrace.pin.hash.$uid';

  Future<void> savePin({required String uid, required String pin}) async {
    final salt = PinHasher.newSalt();
    final hash = PinHasher.hash(pin: pin, salt: salt);
    await _storage.write(key: _saltKey(uid), value: salt);
    await _storage.write(key: _hashKey(uid), value: hash);
  }

  Future<bool> hasPin(String uid) async {
    final hash = await _storage.read(key: _hashKey(uid));
    return hash != null && hash.isNotEmpty;
  }

  Future<bool> verifyPin({required String uid, required String pin}) async {
    final salt = await _storage.read(key: _saltKey(uid));
    final hash = await _storage.read(key: _hashKey(uid));
    if (salt == null || hash == null) return false;
    return PinHasher.constantTimeEquals(
      PinHasher.hash(pin: pin, salt: salt),
      hash,
    );
  }

  Future<void> clear(String uid) async {
    await _storage.delete(key: _saltKey(uid));
    await _storage.delete(key: _hashKey(uid));
  }
}
