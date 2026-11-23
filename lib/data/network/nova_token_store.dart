import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// User and device credentials are stored separately: a revoked device must be
/// able to request a fresh QR without logging the user out.
///
/// The device has no refresh token. `POST /auth/device/refresh` takes the
/// expired-but-still-signed device JWT itself as the bearer credential.
abstract class NovaTokenStore {
  Future<String?> readUserAccess();
  Future<String?> readUserRefresh();
  Future<String?> readDeviceAccess();
  Future<void> saveUserTokens({required String access, required String refresh});
  Future<void> saveDeviceTokens({
    required String access,
    required String deviceId,
  });
  Future<String?> readDeviceId();
  Future<void> clearUser();
  Future<void> clearDevice();
}

class SecureTokenStore implements NovaTokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String userAccessKey = 'nova.user.access_token';
  static const String userRefreshKey = 'nova.user.refresh_token';
  static const String deviceAccessKey = 'nova.device.access_token';
  static const String deviceIdKey = 'nova.device.id';

  final FlutterSecureStorage _storage;

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on Object {
      // The secure keystore can be unavailable (tests, unsupported desktop).
      return null;
    }
  }

  Future<void> _write(Map<String, String> values) async {
    try {
      for (final entry in values.entries) {
        await _storage.write(key: entry.key, value: entry.value);
      }
    } on Object {
      // Never crash a flow because a token could not be persisted.
    }
  }

  Future<void> _delete(Iterable<String> keys) async {
    try {
      for (final key in keys) {
        await _storage.delete(key: key);
      }
    } on Object {
      // Ignore storage failures.
    }
  }

  @override
  Future<String?> readUserAccess() => _read(userAccessKey);

  @override
  Future<String?> readUserRefresh() => _read(userRefreshKey);

  @override
  Future<String?> readDeviceAccess() => _read(deviceAccessKey);

  @override
  Future<String?> readDeviceId() => _read(deviceIdKey);

  @override
  Future<void> saveUserTokens({required String access, required String refresh}) {
    return _write(<String, String>{
      userAccessKey: access,
      userRefreshKey: refresh,
    });
  }

  @override
  Future<void> saveDeviceTokens({
    required String access,
    required String deviceId,
  }) {
    return _write(<String, String>{
      deviceAccessKey: access,
      deviceIdKey: deviceId,
    });
  }

  @override
  Future<void> clearUser() => _delete(<String>[userAccessKey, userRefreshKey]);

  @override
  Future<void> clearDevice() => _delete(<String>[deviceAccessKey, deviceIdKey]);
}

/// In-memory implementation used by tests and for keyless sessions.
class InMemoryTokenStore implements NovaTokenStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> readUserAccess() async => _values[SecureTokenStore.userAccessKey];

  @override
  Future<String?> readUserRefresh() async => _values[SecureTokenStore.userRefreshKey];

  @override
  Future<String?> readDeviceAccess() async => _values[SecureTokenStore.deviceAccessKey];

  @override
  Future<String?> readDeviceId() async => _values[SecureTokenStore.deviceIdKey];

  @override
  Future<void> saveUserTokens({required String access, required String refresh}) async {
    _values[SecureTokenStore.userAccessKey] = access;
    _values[SecureTokenStore.userRefreshKey] = refresh;
  }

  @override
  Future<void> saveDeviceTokens({
    required String access,
    required String deviceId,
  }) async {
    _values[SecureTokenStore.deviceAccessKey] = access;
    _values[SecureTokenStore.deviceIdKey] = deviceId;
  }

  @override
  Future<void> clearUser() async {
    _values.remove(SecureTokenStore.userAccessKey);
    _values.remove(SecureTokenStore.userRefreshKey);
  }

  @override
  Future<void> clearDevice() async {
    _values.remove(SecureTokenStore.deviceAccessKey);
    _values.remove(SecureTokenStore.deviceIdKey);
  }
}
