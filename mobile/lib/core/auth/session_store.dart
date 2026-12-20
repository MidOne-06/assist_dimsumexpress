import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'mobile_session.dart';

class SessionStore {
  static const _tokenKey = 'mobile_token';
  static const _nameKey = 'mobile_name';
  static const _markKey = 'mobile_can_mark';
  static const _visitKey = 'mobile_can_visit';
  static const _installationKey = 'mobile_installation_id';
  static const _pinKey = 'mobile_quick_pin';
  static const _pinTokenKey = 'mobile_pin_token';
  static const _pinNameKey = 'mobile_pin_name';
  static const _pinMarkKey = 'mobile_pin_can_mark';
  static const _pinVisitKey = 'mobile_pin_can_visit';

  const SessionStore(this._storage);

  final FlutterSecureStorage _storage;

  Future<MobileSession?> read() async {
    final token = await _storage.read(key: _tokenKey);
    final name = await _storage.read(key: _nameKey);
    if (token == null || name == null) return null;

    return MobileSession(
      token: token,
      name: name,
      canMark: await _storage.read(key: _markKey) == 'true',
      canVisit: await _storage.read(key: _visitKey) == 'true',
    );
  }

  Future<void> write(MobileSession session) async {
    await Future.wait([
      _storage.write(key: _tokenKey, value: session.token),
      _storage.write(key: _nameKey, value: session.name),
      _storage.write(key: _markKey, value: session.canMark.toString()),
      _storage.write(key: _visitKey, value: session.canVisit.toString()),
    ]);
  }

  /// Identifica una instalación, no al teléfono ni a la persona.
  /// Se conserva al cerrar sesión para que cada celular tenga su propio token.
  Future<String> installationId() async {
    final existing = await _storage.read(key: _installationKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final random = Random.secure();
    final value =
        'dimsum-${List.generate(24, (_) => random.nextInt(256)).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join()}';
    await _storage.write(key: _installationKey, value: value);
    return value;
  }

  Future<void> clear() => Future.wait([
    _storage.delete(key: _tokenKey),
    _storage.delete(key: _nameKey),
    _storage.delete(key: _markKey),
    _storage.delete(key: _visitKey),
  ]);

  Future<void> saveQuickPin(String pin) =>
      _storage.write(key: _pinKey, value: pin);

  Future<bool> hasQuickPin() async => (await _storage.read(key: _pinKey)) != null;
  Future<String?> readQuickPin() => _storage.read(key: _pinKey);

  Future<void> savePinSession(MobileSession session) => Future.wait([
    _storage.write(key: _pinTokenKey, value: session.token),
    _storage.write(key: _pinNameKey, value: session.name),
    _storage.write(key: _pinMarkKey, value: session.canMark.toString()),
    _storage.write(key: _pinVisitKey, value: session.canVisit.toString()),
  ]);

  Future<MobileSession?> readPinSession() async {
    final token = await _storage.read(key: _pinTokenKey);
    final name = await _storage.read(key: _pinNameKey);
    if (token == null || name == null || !await hasQuickPin()) return null;
    return MobileSession(token: token, name: name,
      canMark: await _storage.read(key: _pinMarkKey) == 'true',
      canVisit: await _storage.read(key: _pinVisitKey) == 'true');
  }

  Future<void> clearQuickAccess() => Future.wait([
    _storage.delete(key: _pinKey),
    _storage.delete(key: _pinTokenKey),
    _storage.delete(key: _pinNameKey),
    _storage.delete(key: _pinMarkKey),
    _storage.delete(key: _pinVisitKey),
  ]);
}
