import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  const SessionStore();
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'mobile_access_token';
  static const _userKey = 'mobile_user_email';
  static const _nameKey = 'mobile_user_name';
  static const _organizationKey = 'mobile_organization_id';
  static const _deviceKey = 'mobile_device_id';
  static const _stockAlertsKey = 'mobile_stock_alerts_enabled';

  Future<String?> readToken() => _storage.read(key: _tokenKey);
  Future<String?> readEmail() => _storage.read(key: _userKey);
  Future<String?> readName() => _storage.read(key: _nameKey);
  Future<String?> readOrganizationId() => _storage.read(key: _organizationKey);
  Future<bool> readStockAlertsEnabled() async =>
      await _storage.read(key: _stockAlertsKey) == 'true';

  Future<void> saveStockAlertsEnabled(bool enabled) =>
      _storage.write(key: _stockAlertsKey, value: enabled.toString());

  Future<void> saveSession({
    required String token,
    required String email,
    required String name,
    required bool rememberMe,
  }) async {
    if (!rememberMe) {
      await clearSession();
      return;
    }
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: email);
    await _storage.write(key: _nameKey, value: name);
  }

  Future<void> saveOrganizationId(int organizationId) =>
      _storage.write(key: _organizationKey, value: organizationId.toString());

  Future<String> getOrCreateDeviceId() async {
    final saved = await _storage.read(key: _deviceKey);
    if (saved != null) return saved;
    final deviceId = List<int>.generate(
      32,
      (_) => _secureRandomByte(),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await _storage.write(key: _deviceKey, value: deviceId);
    return deviceId;
  }

  int _secureRandomByte() => _random.nextInt(256);
  static final _random = Random.secure();

  Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _nameKey);
    await _storage.delete(key: _organizationKey);
  }
}
