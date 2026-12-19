// The app PIN, kept on this phone only (never uploaded). Stored as a salted
// SHA-256 hash in the phone's secure storage (Android Keystore / iOS
// Keychain). Each phone has its own PIN; signing out forgets it.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class PinStore {
  Future<bool> hasPin();
  Future<void> setPin(String pin);
  Future<bool> check(String pin);
  Future<void> clear();
}

String _hash(String salt, String pin) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

String _newSalt() {
  final r = Random.secure();
  return base64Url.encode([for (var i = 0; i < 16; i++) r.nextInt(256)]);
}

class SecurePinStore implements PinStore {
  static const _key = 'asaalt_pin';
  final _storage = const FlutterSecureStorage();

  @override
  Future<bool> hasPin() async => (await _storage.read(key: _key)) != null;

  @override
  Future<void> setPin(String pin) async {
    final salt = _newSalt();
    await _storage.write(key: _key, value: '$salt\$${_hash(salt, pin)}');
  }

  @override
  Future<bool> check(String pin) async {
    final saved = await _storage.read(key: _key);
    if (saved == null) return false;
    final i = saved.indexOf(r'$');
    if (i < 0) return false;
    return _hash(saved.substring(0, i), pin) == saved.substring(i + 1);
  }

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// In memory. For tests.
class MemoryPinStore implements PinStore {
  String? _salt, _hashed;

  @override
  Future<bool> hasPin() async => _hashed != null;

  @override
  Future<void> setPin(String pin) async {
    _salt = _newSalt();
    _hashed = _hash(_salt!, pin);
  }

  @override
  Future<bool> check(String pin) async =>
      _hashed != null && _hash(_salt!, pin) == _hashed;

  @override
  Future<void> clear() async => _salt = _hashed = null;
}
