import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/nova_api_config.dart';
import '../models/assistant_settings.dart';
import '../models/paired_device.dart';
import '../models/reminder.dart';
import 'nova_api_exception.dart';
import 'nova_token_store.dart';

enum _Bearer { none, user, device }

/// Canonical health-probe timeout from the robustness contract (Epic 11 §3.1).
/// Overridable in tests; production builds always use the 3 s value.
const Duration novaHealthProbeTimeout = Duration(seconds: 3);

/// Every 2xx status is a success, including 200 retries and 201 creations.
bool _isSuccess(int status) => status >= 200 && status < 300;

/// Passive result of probing the existing `GET /api/v1/health` route.
///
/// `attempts` is the number of HTTP attempts actually made (1 on first
/// success, 2 when the single retry was needed). A connectivity short-circuit
/// makes no request and reports 0 attempts.
class NovaHealthProbe {
  const NovaHealthProbe({
    required this.healthy,
    required this.statusCode,
    required this.attempts,
  });

  final bool healthy;
  final int? statusCode;
  final int attempts;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'healthy': healthy,
    'status_code': statusCode,
    'attempts': attempts,
  };
}

class NovaDeviceTokens {
  const NovaDeviceTokens({required this.accessToken, required this.deviceId});

  final String accessToken;
  final String deviceId;
}

/// One page of `/sync`. `nextCursor` mirrors the backend `next_cursor`, so the
/// repository only advances its stored cursor after applying the page.
class NovaSyncPage {
  const NovaSyncPage({
    required this.changes,
    required this.nextCursor,
  });

  final List<Map<String, dynamic>> changes;
  final String nextCursor;
}

/// Small REST client for all `/api/v1` endpoints used by the apps.
///
/// A 401 on a bearer-protected call triggers one refresh and a single retry.
/// Concurrent 401s share the same refresh future, so queued work is not lost.
class NovaApiClient {
  NovaApiClient({
    http.Client? httpClient,
    String? baseUrl,
    NovaTokenStore? tokenStore,
    this.onDeviceRevoked,
    this.onUserSessionExpired,
    this.healthTimeout = novaHealthProbeTimeout,
  }) : _http = httpClient ?? http.Client(),
       _baseUrl = (baseUrl ?? NovaApiConfig.baseUrl).replaceFirst(
         RegExp(r'/+$'),
         '',
       ),
       _tokens = tokenStore ?? SecureTokenStore();

  final http.Client _http;
  final String _baseUrl;
  final NovaTokenStore _tokens;

  /// Timeout for each health attempt; the default is the canonical 3 s.
  final Duration healthTimeout;

  /// Assigned by the repository so auth recovery can invalidate UI state.
  void Function()? onDeviceRevoked;
  void Function()? onUserSessionExpired;

  Future<bool>? _userRefresh;
  Future<NovaDeviceTokens>? _deviceRefresh;

  static Map<String, String> get _jsonHeaders => <String, String>{
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Map<String, dynamic> _decode(http.Response response) {
    if (response.body.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Return an empty map and let the status check report the problem.
    }
    return <String, dynamic>{};
  }

  Future<http.Response> _sendOnce(
    String method,
    String path, {
    _Bearer bearer = _Bearer.none,
    Object? body,
    Map<String, String> extraHeaders = const <String, String>{},
  }) async {
    final headers = <String, String>{..._jsonHeaders, ...extraHeaders};
    if (bearer != _Bearer.none) {
      final token = bearer == _Bearer.user
          ? await _tokens.readUserAccess()
          : await _tokens.readDeviceAccess();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    try {
      return switch (method) {
        'GET' => await _http.get(_uri(path), headers: headers),
        'POST' => await _http.post(
          _uri(path),
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        ),
        'PUT' => await _http.put(
          _uri(path),
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        ),
        'PATCH' => await _http.patch(
          _uri(path),
          headers: headers,
          body: body == null ? null : jsonEncode(body),
        ),
        'DELETE' => await _http.delete(_uri(path), headers: headers),
        _ => throw ArgumentError.value(
          method,
          'method',
          'Unsupported HTTP method',
        ),
      };
    } on http.ClientException {
      throw const NovaApiException(
        NovaApiErrorKind.offline,
        'No se pudo conectar con el servidor. Verifica que el backend esté activo e inténtalo de nuevo.',
      );
    }
  }

  Future<http.Response> _request(
    String method,
    String path, {
    _Bearer bearer = _Bearer.none,
    Object? body,
    Map<String, String> extraHeaders = const <String, String>{},
    bool retryOn401 = true,
  }) async {
    var response = await _sendOnce(
      method,
      path,
      bearer: bearer,
      body: body,
      extraHeaders: extraHeaders,
    );
    if (response.statusCode != 401 || !retryOn401 || bearer == _Bearer.none) {
      return response;
    }

    // A 401 with "pairing code" is an invalid/expired QR, not an expired user
    // JWT. Refreshing the user session here would hide the real error.
    final detail = _decode(response)['detail']?.toString().toLowerCase() ?? '';
    if (bearer == _Bearer.user && detail.contains('pairing code')) {
      return response;
    }

    final refreshed = bearer == _Bearer.user
        ? await _refreshUserOnce()
        : await _doRefreshDevice();
    if (!refreshed) return response;

    final retried = await _sendOnce(
      method,
      path,
      bearer: bearer,
      body: body,
      extraHeaders: extraHeaders,
    );
    if (retried.statusCode == 401 && bearer == _Bearer.user) {
      final retryDetail =
          _decode(retried)['detail']?.toString().toLowerCase() ?? '';
      // A second 401 after a successful refresh means the session is gone.
      // An invalid QR keeps its dedicated "pairing code" 401 mapping.
      if (!retryDetail.contains('pairing code')) {
        await _tokens.clearUser();
        onUserSessionExpired?.call();
        throw const NovaApiException(
          NovaApiErrorKind.authentication,
          'Tu sesión expiró. Inicia sesión de nuevo.',
          statusCode: 401,
        );
      }
    }
    return retried;
  }

  Future<bool> _refreshUserOnce() {
    final pending = _userRefresh;
    if (pending != null) return pending;
    final future = _doRefreshUser();
    _userRefresh = future;
    return future.whenComplete(() {
      _userRefresh = null;
    });
  }

  Future<bool> _doRefreshUser() async {
    final refreshToken = await _tokens.readUserRefresh();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    final response = await _sendOnce(
      'POST',
      '/auth/refresh',
      body: <String, dynamic>{'refresh_token': refreshToken},
    );
    if (_isSuccess(response.statusCode)) {
      final data = _decode(response);
      final access = data['access_token']?.toString() ?? '';
      final refresh = data['refresh_token']?.toString() ?? refreshToken;
      if (access.isEmpty) return false;
      await _tokens.saveUserTokens(access: access, refresh: refresh);
      return true;
    }
    await _tokens.clearUser();
    onUserSessionExpired?.call();
    // Do not let endpoint-specific 401 mapping (for example "invalid pairing
    // code") overwrite an explicit session-expired error.
    throw NovaApiException(
      NovaApiErrorKind.authentication,
      'Tu sesión expiró. Inicia sesión de nuevo.',
      statusCode: response.statusCode,
    );
  }

  Future<NovaDeviceTokens> _refreshDeviceOnce() {
    final pending = _deviceRefresh;
    if (pending != null) return pending;
    final future = _fetchRefreshedDeviceTokens();
    _deviceRefresh = future;
    return future.whenComplete(() {
      _deviceRefresh = null;
    });
  }

  /// Explicit renewal used by the WSS client before it connects (and after a
  /// 4401 close). The expired-but-still-signed device JWT travels as bearer and
  /// the request has no body. Failures are surfaced to the caller so the
  /// repository can distinguish a revoked device from a transient outage.
  Future<String> refreshDeviceToken() async {
    final tokens = await _refreshDeviceOnce();
    return tokens.accessToken;
  }

  Future<NovaDeviceTokens> _fetchRefreshedDeviceTokens() async {
    // The backend dependency accepts the expired but still signed device JWT
    // and rejects revoked devices with 401 "pairing required".
    final deviceToken = await _tokens.readDeviceAccess();
    if (deviceToken == null || deviceToken.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.pairingRequired,
        'Necesitas volver a vincular el dispositivo con un QR nuevo.',
        statusCode: 401,
      );
    }
    final response = await _sendOnce(
      'POST',
      NovaApiConfig.deviceRefreshPath,
      bearer: _Bearer.device,
    );
    if (!_isSuccess(response.statusCode)) {
      throw novaExceptionFromStatus(
        response.statusCode,
        _decode(response)['detail']?.toString() ??
            'No se pudo renovar el token del dispositivo.',
      );
    }
    final data = _decode(response);
    final access = data['access_token']?.toString() ?? '';
    if (access.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.server,
        'El servidor no devolvió un token de dispositivo válido.',
      );
    }
    final deviceId =
        data['device_id']?.toString() ?? await _tokens.readDeviceId() ?? '';
    final refreshed = NovaDeviceTokens(accessToken: access, deviceId: deviceId);
    await _tokens.saveDeviceTokens(
      access: refreshed.accessToken,
      deviceId: refreshed.deviceId,
    );
    return refreshed;
  }

  Future<bool> _doRefreshDevice() async {
    try {
      await _refreshDeviceOnce();
      return true;
    } on Object {
      // A failed renewal on a REST call invalidates the stored device
      // credentials. WSS uses [refreshDeviceToken] instead so it can apply the
      // narrower "pairing required" rule.
      await _tokens.clearDevice();
      onDeviceRevoked?.call();
      return false;
    }
  }

  void _ensureSuccess(
    http.Response response, {
    String fallback = 'No se pudo completar la solicitud.',
  }) {
    if (_isSuccess(response.statusCode)) return;
    final data = _decode(response);
    final detail = data['detail']?.toString();
    throw novaExceptionFromStatus(response.statusCode, detail ?? fallback);
  }

  /// Passive probe of the existing `GET /api/v1/health` route.
  ///
  /// No bearer, no payload and no new endpoint. Each attempt has the canonical
  /// 3 s timeout and a failed attempt is retried exactly once; transport errors,
  /// timeouts and non-2xx statuses all count as an unhealthy attempt. The
  /// result is data only: the app never publishes state or mutates the server.
  Future<NovaHealthProbe> probeHealth() async {
    int? lastStatus;
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        final response = await _sendOnce('GET', '/health').timeout(healthTimeout);
        lastStatus = response.statusCode;
        if (_isSuccess(lastStatus)) {
          return NovaHealthProbe(
            healthy: true,
            statusCode: lastStatus,
            attempts: attempt,
          );
        }
      } on Object {
        // Timeouts and transport failures fall through to the single retry.
      }
    }
    return NovaHealthProbe(
      healthy: false,
      statusCode: lastStatus,
      attempts: 2,
    );
  }

  /// Creates an account. Registration does not issue tokens; the caller signs
  /// in afterwards with the same credentials (Story 14.1).
  Future<String> register(String email, String password) async {
    final response = await _request(
      'POST',
      '/auth/register',
      body: <String, dynamic>{'email': email.trim(), 'password': password},
    );
    if (response.statusCode == 409) {
      throw const NovaApiException(
        NovaApiErrorKind.conflict,
        'Ya existe una cuenta con ese correo.',
        statusCode: 409,
      );
    }
    if (response.statusCode == 422) {
      throw const NovaApiException(
        NovaApiErrorKind.validation,
        'Revisa el correo y usa una contraseña de al menos 8 caracteres.',
        statusCode: 422,
      );
    }
    _ensureSuccess(response, fallback: 'No se pudo crear la cuenta.');
    final userId = _decode(response)['user_id']?.toString() ?? '';
    if (userId.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.server,
        'El servidor no devolvió el identificador de la cuenta.',
      );
    }
    return userId;
  }

  Future<NovaUserTokens> login(String email, String password) async {
    final response = await _request(
      'POST',
      '/auth/login',
      body: <String, dynamic>{'email': email.trim(), 'password': password},
    );
    // A 401 here means bad credentials, not an invalid/expired pairing code.
    if (response.statusCode == 401) {
      throw const NovaApiException(
        NovaApiErrorKind.authentication,
        'Correo o contraseña incorrectos.',
        statusCode: 401,
      );
    }
    if (response.statusCode == 429) {
      throw const NovaApiException(
        NovaApiErrorKind.rateLimited,
        'Demasiados intentos. Espera un momento y vuelve a intentarlo.',
        statusCode: 429,
      );
    }
    _ensureSuccess(response, fallback: 'Correo o contraseña incorrectos.');
    final data = _decode(response);
    final access = data['access_token']?.toString() ?? '';
    final refresh = data['refresh_token']?.toString() ?? '';
    if (access.isEmpty || refresh.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.server,
        'El servidor no devolvió credenciales de usuario válidas.',
      );
    }
    await _tokens.saveUserTokens(access: access, refresh: refresh);
    return NovaUserTokens(access: access, refresh: refresh);
  }

  /// Revokes the current user refresh token. A failed request is surfaced to
  /// the repository, which clears local credentials regardless (Story 14.3).
  Future<void> logout() async {
    final refresh = await _tokens.readUserRefresh();
    if (refresh == null || refresh.isEmpty) return;
    final response = await _sendOnce(
      'POST',
      '/auth/logout',
      body: <String, dynamic>{'refresh_token': refresh},
    );
    if (_isSuccess(response.statusCode)) return;
    throw novaExceptionFromStatus(
      response.statusCode,
      _decode(response)['detail']?.toString() ?? 'No se pudo cerrar la sesión.',
    );
  }

  Future<NovaPairResult> pair(NovaPairRequest request) async {
    final response = await _request(
      'POST',
      '/auth/pair',
      bearer: _Bearer.user,
      body: request.toJson(),
    );
    if (response.statusCode == 401) {
      throw const NovaApiException(
        NovaApiErrorKind.invalidCode,
        'El código no es válido o ya expiró.',
        statusCode: 401,
      );
    }
    if (response.statusCode == 409) {
      throw const NovaApiException(
        NovaApiErrorKind.conflict,
        'Este dispositivo pertenece a otra cuenta o ya está vinculado.',
        statusCode: 409,
      );
    }
    _ensureSuccess(response, fallback: 'No se pudo vincular el dispositivo.');
    final data = _decode(response);
    final access = data['access_token']?.toString() ?? '';
    final deviceId = data['device_id']?.toString() ?? '';
    if (access.isEmpty || deviceId.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.server,
        'El servidor no devolvió credenciales de dispositivo.',
      );
    }
    // DeviceTokenResponse = {access_token, device_id}; renewal reuses this JWT.
    await _tokens.saveDeviceTokens(access: access, deviceId: deviceId);
    return NovaPairResult(accessToken: access, deviceId: deviceId);
  }

  Future<List<PairedDevice>> listDevices() async {
    final response = await _request('GET', '/devices', bearer: _Bearer.user);
    _ensureSuccess(
      response,
      fallback: 'No se pudo cargar la lista de dispositivos.',
    );
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return <PairedDevice>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(PairedDevice.fromJson)
          .toList();
    } on FormatException {
      return <PairedDevice>[];
    }
  }

  Future<void> renameDevice(String deviceId, String name) async {
    final response = await _request(
      'PATCH',
      '/devices/${Uri.encodeComponent(deviceId)}',
      bearer: _Bearer.user,
      body: <String, dynamic>{'name': name},
    );
    _ensureSuccess(response, fallback: 'No se pudo renombrar el dispositivo.');
  }

  Future<void> revokeDevice(String deviceId) async {
    final response = await _request(
      'DELETE',
      '/devices/${Uri.encodeComponent(deviceId)}',
      bearer: _Bearer.user,
    );
    _ensureSuccess(
      response,
      fallback: 'No se pudo desvincular el dispositivo.',
    );
  }

  Future<NovaAssistantSettings> getSettings() async {
    final response = await _request('GET', '/settings', bearer: _Bearer.user);
    _ensureSuccess(response, fallback: 'No se pudieron cargar los ajustes.');
    return NovaAssistantSettings.fromJson(_decode(response));
  }

  Future<NovaAssistantSettings> putSettings(
    NovaAssistantSettings settings, {
    int? ifMatchVersion,
  }) async {
    final headers = <String, String>{};
    final version = ifMatchVersion ?? settings.version;
    if (version > 0) headers['If-Match'] = version.toString();

    final response = await _request(
      'PUT',
      '/settings',
      bearer: _Bearer.user,
      body: settings.toJson(),
      extraHeaders: headers,
    );
    if (response.statusCode == 409) {
      throw const NovaApiException(
        NovaApiErrorKind.conflict,
        'Los ajustes cambiaron en otro cliente. Recarga antes de guardar.',
        statusCode: 409,
      );
    }
    if (response.statusCode == 422) {
      throw NovaApiException(
        NovaApiErrorKind.validation,
        _decode(response)['detail']?.toString() ??
            'Revisa los valores introducidos.',
        statusCode: 422,
      );
    }
    _ensureSuccess(response, fallback: 'No se pudieron guardar los ajustes.');
    return NovaAssistantSettings.fromJson(_decode(response));
  }

  /// Backwards-compatible read of `/sync`; callers that need to persist the
  /// cursor should use [syncPage] instead.
  Future<List<Map<String, dynamic>>> sync(String cursor) async =>
      (await syncPage(cursor)).changes;

  /// GET `/sync?since=<cursor>` with the user bearer, including `next_cursor`.
  /// Older/mocked payloads without `next_cursor` fall back to the largest
  /// change id, which is what the backend uses as the cursor.
  Future<NovaSyncPage> syncPage(String cursor) async {
    final response = await _request(
      'GET',
      '/sync?since=${Uri.encodeComponent(cursor)}',
      bearer: _Bearer.user,
    );
    _ensureSuccess(response, fallback: 'No se pudo sincronizar.');
    final data = _decode(response);
    final changes = data['changes'] ?? data['items'];
    final list = changes is List
        ? changes.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    final rawNext = data['next_cursor'];
    if (rawNext != null) {
      return NovaSyncPage(changes: list, nextCursor: rawNext.toString());
    }
    var highest = int.tryParse(cursor) ?? 0;
    for (final change in list) {
      final id = int.tryParse(change['id']?.toString() ?? '');
      if (id != null && id > highest) highest = id;
    }
    return NovaSyncPage(changes: list, nextCursor: highest.toString());
  }

  Future<void> patchDeviceState(String state, {String? appVersion}) async {
    final response = await _request(
      'PATCH',
      '/devices/me/state',
      bearer: _Bearer.device,
      body: <String, dynamic>{'state': state, 'app_version': ?appVersion},
    );
    _ensureSuccess(response, fallback: 'No se pudo actualizar el estado.');
  }

  /// Existing backend endpoint; the body is `{"token": "..."}` and the device
  /// JWT is the bearer. The app owns no native push provider, so callers pass
  /// the token through an injectable port or skip the call entirely.
  Future<void> registerPushToken(String token) async {
    final response = await _request(
      'PATCH',
      '/devices/me/push-token',
      bearer: _Bearer.device,
      body: <String, dynamic>{'token': token},
    );
    _ensureSuccess(
      response,
      fallback: 'No se pudo registrar el token de notificaciones.',
    );
  }

  Future<List<NovaReminder>> listReminders({int limit = 100, int offset = 0}) async {
    final response = await _request(
      'GET',
      '/reminders?limit=$limit&offset=$offset',
      bearer: _Bearer.user,
    );
    _ensureSuccess(
      response,
      fallback: 'No se pudieron cargar los recordatorios.',
    );
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return <NovaReminder>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(NovaReminder.fromJson)
          .toList();
    } on FormatException {
      return <NovaReminder>[];
    }
  }

  Future<NovaReminder> getReminder(String reminderId) async {
    final response = await _request(
      'GET',
      '/reminders/${Uri.encodeComponent(reminderId)}',
      bearer: _Bearer.user,
    );
    if (response.statusCode == 404) {
      throw const NovaApiException(
        NovaApiErrorKind.validation,
        'El recordatorio ya no existe.',
        statusCode: 404,
      );
    }
    _ensureSuccess(
      response,
      fallback: 'No se pudo cargar el recordatorio.',
    );
    return NovaReminder.fromJson(_decode(response));
  }

  /// POST accepts both 201 (first write) and 200 (idempotent retry with the
  /// same client [id]). A 409 means another owner used that id.
  Future<NovaReminder> createReminder(
    NovaReminder reminder, {
    NovaReminderOrigin? origin,
  }) async {
    final response = await _request(
      'POST',
      '/reminders',
      bearer: _Bearer.user,
      body: reminder.toCreateJson(origin: origin),
    );
    if (response.statusCode == 409) {
      throw const NovaApiException(
        NovaApiErrorKind.conflict,
        'Ya existe un recordatorio con ese identificador. Se recargó la versión del servidor.',
        statusCode: 409,
      );
    }
    if (response.statusCode == 422) {
      throw NovaApiException(
        NovaApiErrorKind.validation,
        _decode(response)['detail']?.toString() ??
            'Revisa el contenido y la fecha del recordatorio.',
        statusCode: 422,
      );
    }
    _ensureSuccess(
      response,
      fallback: 'No se pudo crear el recordatorio.',
    );
    return NovaReminder.fromJson(_decode(response));
  }

  Future<NovaReminder> updateReminder(
    String reminderId, {
    required String content,
    required DateTime dueAt,
    String? recurrence,
    String? seriesId,
    required int expectedVersion,
  }) async {
    final response = await _request(
      'PATCH',
      '/reminders/${Uri.encodeComponent(reminderId)}',
      bearer: _Bearer.user,
      body: <String, dynamic>{
        'content': content,
        'due_at': dueAt.toUtc().toIso8601String(),
        'recurrence': recurrence,
        'expected_version': expectedVersion,
        if (seriesId != null && seriesId.isNotEmpty) 'series_id': seriesId,
      },
    );
    _throwReminderMutationError(
      response,
      'No se pudo actualizar el recordatorio.',
      conflictMessage:
          'Otro cliente actualizó este recordatorio. Se recargó la versión aceptada por el servidor; revisa tus cambios y vuelve a guardar.',
    );
    return NovaReminder.fromJson(_decode(response));
  }

  Future<void> deleteReminder(String reminderId) async {
    final response = await _request(
      'DELETE',
      '/reminders/${Uri.encodeComponent(reminderId)}',
      bearer: _Bearer.user,
    );
    _throwReminderMutationError(
      response,
      'No se pudo borrar el recordatorio.',
      conflictMessage:
          'Otro cliente cambió este recordatorio. Se recargó la versión del servidor; revisa antes de borrar.',
    );
  }

  Future<NovaReminder> snoozeReminder(
    String reminderId, {
    required DateTime snoozeUntil,
    int? expectedVersion,
  }) async {
    final response = await _request(
      'POST',
      '/reminders/${Uri.encodeComponent(reminderId)}/snooze',
      bearer: _Bearer.user,
      body: <String, dynamic>{
        'snooze_until': snoozeUntil.toUtc().toIso8601String(),
        'expected_version': ?expectedVersion,
      },
    );
    _throwReminderMutationError(
      response,
      'No se pudo posponer el recordatorio.',
      conflictMessage:
          'Otro cliente cambió este recordatorio. Se recargó la versión del servidor.',
    );
    return NovaReminder.fromJson(_decode(response));
  }

  /// The backend may answer 204; in that case the caller reloads the snapshot.
  Future<NovaReminder?> markReminderDone(String reminderId) async {
    final response = await _request(
      'POST',
      '/reminders/${Uri.encodeComponent(reminderId)}/done',
      bearer: _Bearer.user,
    );
    _throwReminderMutationError(
      response,
      'No se pudo completar el recordatorio.',
      conflictMessage:
          'Otro cliente cambió este recordatorio. Se recargó la versión del servidor.',
    );
    if (response.body.isEmpty) return null;
    return NovaReminder.fromJson(_decode(response));
  }

  void _throwReminderMutationError(
    http.Response response,
    String fallback, {
    required String conflictMessage,
  }) {
    if (_isSuccess(response.statusCode)) return;
    if (response.statusCode == 409) {
      throw NovaApiException(
        NovaApiErrorKind.conflict,
        conflictMessage,
        statusCode: 409,
      );
    }
    if (response.statusCode == 422) {
      throw NovaApiException(
        NovaApiErrorKind.validation,
        _decode(response)['detail']?.toString() ?? 'Revisa los datos introducidos.',
        statusCode: 422,
      );
    }
    throw novaExceptionFromStatus(
      response.statusCode,
      _decode(response)['detail']?.toString() ?? fallback,
    );
  }
}

class NovaUserTokens {
  const NovaUserTokens({required this.access, required this.refresh});

  final String access;
  final String refresh;
}
