import 'dart:convert';

/// Static application identity sent to the backend during pairing and settings.
abstract final class NovaAppInfo {
  /// Keep in sync with `version:` in pubspec.yaml (build number excluded).
  static const String appVersion = '1.0.0';
}

/// Endpoint configuration. Override at build time with
/// `--dart-define=NOVA_API_BASE_URL=https://host:port/api/v1`.
abstract final class NovaApiConfig {
  static const String _defaultBaseUrl = 'http://10.0.2.2:8000/api/v1';

  static String get baseUrl {
    final configured = const String.fromEnvironment(
      'NOVA_API_BASE_URL',
      defaultValue: _defaultBaseUrl,
    );
    return configured.replaceFirst(RegExp(r'/+$'), '');
  }

  /// The WebSocket endpoint is deliberately outside `/api/v1`.
  static String get webSocketUrl {
    final httpUrl = baseUrl.replaceFirst(RegExp(r'/api/v1$'), '');
    final wsUrl = httpUrl.replaceFirst(RegExp(r'^http'), 'ws');
    return '$wsUrl/ws/v1/events';
  }

  /// Device-token renewal route. No body: the expired-but-still-signed device
  /// JWT is sent as the bearer. Response: `{"access_token": "...", "device_id": "..."}`.
  static const String deviceRefreshPath = '/auth/device/refresh';
}

/// Where a local change originated. The backend accepts `mobile|desktop|device`.
enum NovaOrigin {
  mobile('mobile'),
  desktop('desktop'),
  device('device');

  const NovaOrigin(this.wireValue);

  final String wireValue;

  static NovaOrigin parse(String? value) {
    return NovaOrigin.values.firstWhere(
      (NovaOrigin origin) => origin.wireValue == value,
      orElse: () => NovaOrigin.mobile,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'origin': wireValue};
}

/// Decodes a JSON object defensively; torn/bad payloads must not crash the UI.
Map<String, dynamic>? novaJsonObject(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is String) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return null;
    }
  }
  return null;
}
