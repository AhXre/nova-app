import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/nova_api_config.dart';
import '../models/assistant_settings.dart';
import '../models/conversation_turn.dart';
import '../models/paired_device.dart';
import '../network/nova_api_client.dart';
import '../network/nova_api_exception.dart';
import '../network/nova_connectivity.dart';
import '../network/nova_event_client.dart';
import '../network/nova_token_store.dart';
import '../outbox/nova_outbox.dart';

enum PairingStatus {
  idle,
  signingIn,
  registering,
  signingOut,
  pairing,
  success,
  invalidCode,
  conflict,
  pairingRequired,
  offlinePending,
  error,
}

/// Single source of truth for pairing, devices and settings.
///
/// The app never decides device state: `device.state` / `device.updated` events
/// are the only source of live state and identity changes from other clients.
class NovaRepository extends ChangeNotifier {
  NovaRepository({
    required this.api,
    required this.events,
    required this.connectivity,
    NovaTokenStore? tokens,
    NovaOutbox? outbox,
    this._origin = NovaOrigin.mobile,
  }) : tokens = tokens ?? InMemoryTokenStore(),
       outbox = outbox ?? NovaOutbox() {
    _connectivitySubscription = connectivity.onConnectionChanged.listen(
      _onConnectivity,
    );
    _eventSubscription = events.events.listen(_onRemoteEvent);
  }

  factory NovaRepository.createDefault() {
    final tokens = SecureTokenStore();
    final api = NovaApiClient(tokenStore: tokens);
    final origin = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => NovaOrigin.mobile,
      _ => NovaOrigin.desktop,
    };
    final events = NovaEventClient();
    final repository = NovaRepository(
      api: api,
      events: events,
      connectivity: PluginConnectivity(),
      tokens: tokens,
      outbox: NovaOutbox(storage: SecureOutboxStorage()),
      origin: origin,
    );
    api.onDeviceRevoked = () => unawaited(repository.handleDeviceRevoked());
    api.onUserSessionExpired = repository.handleUserSessionExpired;
    events.deviceTokenProvider = repository.refreshDeviceTokenForEvents;
    events.onUnauthorized = () => unawaited(repository.handleDeviceRevoked());
    return repository;
  }

  final NovaApiClient api;
  final NovaEventClient events;
  final NovaConnectivity connectivity;
  final NovaTokenStore tokens;
  final NovaOutbox outbox;
  final NovaOrigin _origin;

  StreamSubscription<bool>? _connectivitySubscription;
  StreamSubscription<NovaEvent>? _eventSubscription;

  List<PairedDevice> _devices = <PairedDevice>[];
  NovaAssistantSettings? _settings;
  PairingStatus _pairingStatus = PairingStatus.idle;
  String? _message;
  String? _settingsMessage;
  bool _isOnline = true;
  bool _isUserAuthenticated = false;
  bool _replaying = false;
  String? _deviceId;
  String? _lastReminderId;
  static const int _seenFireIdLimit = 200;
  final Set<String> _seenFireIds = <String>{};

  /// Conversation history comes only from `/sync` `turn` changes. It is kept
  /// ordered by `created_at` and capped to the display limit of 200 turns;
  /// dedupe is by `aggregate_id`, never by change id or version.
  static const int maxVisibleTurns = 200;
  static const String initialSyncCursor = '0';
  final List<NovaTurn> _turns = <NovaTurn>[];
  final Set<String> _seenTurnIds = <String>{};
  String _syncCursor = initialSyncCursor;
  bool _syncingChanges = false;

  List<PairedDevice> get devices => List<PairedDevice>.unmodifiable(_devices);
  NovaAssistantSettings? get settings => _settings;
  PairingStatus get pairingStatus => _pairingStatus;
  String? get pairingMessage => _message;
  String? get settingsMessage => _settingsMessage;
  bool get isOnline => _isOnline;
  bool get isUserAuthenticated => _isUserAuthenticated;
  bool get isDevicePaired => _deviceId != null;
  String? get deviceId => _deviceId;
  int get pendingCount => outbox.count;
  String? get lastReminderId => _lastReminderId;
  NovaOrigin get origin => _origin;

  /// Chat bubbles consumed by both phone and desktop. At most 200 interactions
  /// are exposed, oldest first.
  List<NovaTurn> get turns => List<NovaTurn>.unmodifiable(_turns);
  String get syncCursor => _syncCursor;

  PairedDevice? deviceById(String id) {
    for (final device in _devices) {
      if (device.id == id) return device;
    }
    return null;
  }

  Future<void> restore() async {
    await outbox.restore();
    _isOnline = await connectivity.isOnline();
    _isUserAuthenticated = (await tokens.readUserAccess())?.isNotEmpty ?? false;
    _deviceId = await tokens.readDeviceId();
    notifyListeners();

    if (_deviceId != null) await connectEvents();
    if (_isUserAuthenticated) {
      await Future.wait<void>(<Future<void>>[loadDevices(), loadSettings()]);
    }
    if (_isOnline && outbox.isNotEmpty) await replayOutbox();
  }

  Future<void> signIn(String email, String password) async {
    _setPairingStatus(PairingStatus.signingIn, 'Iniciando sesión…');
    try {
      await api.login(email, password);
      _isUserAuthenticated = true;
      _setPairingStatus(PairingStatus.idle, null);
      await Future.wait<void>(<Future<void>>[loadDevices(), loadSettings()]);
      // signOut() closes the socket but deliberately keeps the device token,
      // so a subsequent sign-in must bring the live event stream back.
      if (_deviceId != null) await connectEvents();
    } on NovaApiException catch (error) {
      _setPairingStatus(
        PairingStatus.error,
        _accountError(error, registering: false),
      );
    }
  }

  /// Registers the account and immediately signs in with the same credentials,
  /// so the pairing flow can keep its single `isUserAuthenticated` gate.
  Future<void> signUp(String email, String password) async {
    _setPairingStatus(PairingStatus.registering, 'Creando cuenta…');
    try {
      await api.register(email, password);
    } on NovaApiException catch (error) {
      _setPairingStatus(
        PairingStatus.error,
        _accountError(error, registering: true),
      );
      return;
    }
    await signIn(email, password);
  }

  /// Ends the user session without touching device credentials: a revoked
  /// device would otherwise need a fresh QR even though it is still paired.
  Future<void> signOut() async {
    _setPairingStatus(PairingStatus.signingOut, 'Cerrando sesión…');
    try {
      await api.logout();
    } on Object {
      // Local sign-out must complete even if the backend is unreachable.
    }
    await tokens.clearUser();
    // Queued mutations are user-scoped: replaying them after another account
    // signs in would act on the wrong owner's devices and settings.
    outbox.clear();
    events.disconnect();
    _isUserAuthenticated = false;
    _devices = <PairedDevice>[];
    _settings = NovaAssistantSettings.defaults(_origin);
    _settingsMessage = null;
    _lastReminderId = null;
    _clearSeenFireIds();
    _clearConversation();
    _setPairingStatus(PairingStatus.idle, null);
  }

  String _accountError(NovaApiException error, {required bool registering}) {
    return switch (error.kind) {
      NovaApiErrorKind.authentication => 'Correo o contraseña incorrectos.',
      NovaApiErrorKind.rateLimited => error.message,
      NovaApiErrorKind.conflict =>
        registering ? 'Ya existe una cuenta con ese correo.' : error.message,
      NovaApiErrorKind.validation =>
        registering
            ? 'Revisa el correo y usa una contraseña de al menos 8 caracteres.'
            : error.message,
      NovaApiErrorKind.offline =>
        'Sin conexión. No se pudo completar la acción de cuenta.',
      _ => error.message,
    };
  }

  Future<void> pair({
    required String code,
    required String name,
    required String appVersion,
  }) async {
    final request = NovaPairRequest(
      code: code,
      name: name,
      appVersion: appVersion,
    );
    _setPairingStatus(PairingStatus.pairing, 'Vinculando con el backend…');
    try {
      await _performPair(request);
    } on NovaApiException catch (error) {
      switch (error.kind) {
        case NovaApiErrorKind.offline:
          outbox.enqueue(
            NovaOutboxOperation.pair,
            request.toJson(),
            id: 'pair',
          );
          _setPairingStatus(
            PairingStatus.offlinePending,
            'Sin conexión: la vinculación se completará al reconectar.',
          );
        case NovaApiErrorKind.invalidCode:
          _setPairingStatus(PairingStatus.invalidCode, error.message);
        case NovaApiErrorKind.conflict:
          _setPairingStatus(PairingStatus.conflict, error.message);
        case NovaApiErrorKind.pairingRequired:
          outbox.clear();
          await handleDeviceRevoked();
        case NovaApiErrorKind.authentication:
          handleUserSessionExpired();
        case NovaApiErrorKind.rateLimited:
        case NovaApiErrorKind.validation:
        case NovaApiErrorKind.server:
        case NovaApiErrorKind.unknown:
          _setPairingStatus(PairingStatus.error, error.message);
      }
    }
  }

  Future<void> _performPair(NovaPairRequest request) async {
    final result = await api.pair(request);
    _deviceId = result.deviceId;
    outbox.remove('pair');
    _setPairingStatus(
      PairingStatus.success,
      'Dispositivo vinculado correctamente.',
    );
    await connectEvents();
    await loadDevices();
  }

  /// Renews the device JWT through REST before every WSS connect. The returned
  /// token is what the event client sends as the `bearer` subprotocol value.
  Future<String?> refreshDeviceTokenForEvents() async {
    try {
      final current = await tokens.readDeviceAccess();
      if (current == null || current.isEmpty) return null;
      return await api.refreshDeviceToken();
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.pairingRequired &&
          error.statusCode == 401) {
        rethrow;
      }
      return null;
    } on Object {
      return null;
    }
  }

  Future<void> connectEvents() async {
    if (!await connectivity.isOnline()) return;
    try {
      await events.connect();
    } on Object {
      // The event client owns bounded backoff; this catch keeps callers safe.
    }
  }

  Future<void> loadDevices() async {
    try {
      final devices = await api.listDevices();
      _devices = devices;
      notifyListeners();
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.offline) return;
      _message = error.message;
      notifyListeners();
    }
  }

  Future<void> loadSettings() async {
    try {
      _settings = await api.getSettings();
      _settingsMessage = null;
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.offline) return;
      _settingsMessage = error.message;
    }
    _settings ??= NovaAssistantSettings.defaults(_origin);
    notifyListeners();
  }

  Future<void> renameDevice(String deviceId, String name) async {
    final device = deviceById(deviceId);
    if (device == null) return;
    final previousName = device.name;
    _updateDevice(device.copyWith(name: name));

    try {
      await api.renameDevice(deviceId, name);
      outbox.remove('rename-$deviceId');
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.offline) {
        outbox.enqueue(NovaOutboxOperation.renameDevice, <String, dynamic>{
          'device_id': deviceId,
          'name': name,
        }, id: 'rename-$deviceId');
        return;
      }
      _updateDevice(device.copyWith(name: previousName));
      _message = error.message;
      notifyListeners();
    }
  }

  Future<void> revokeDevice(String deviceId) async {
    final device = deviceById(deviceId);
    if (device == null) return;
    _removeDevice(deviceId);
    try {
      await api.revokeDevice(deviceId);
      outbox.remove('revoke-$deviceId');
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.offline) {
        outbox.enqueue(NovaOutboxOperation.revokeDevice, <String, dynamic>{
          'device_id': deviceId,
        }, id: 'revoke-$deviceId');
        return;
      }
      _devices = <PairedDevice>[..._devices, device];
      _message = error.message;
      notifyListeners();
      return;
    }
    if (deviceId == _deviceId) await handleDeviceRevoked();
  }

  Future<void> saveSettings(
    NovaAssistantSettings draft, {
    NovaTimeZoneValidator? timeZoneValidator,
  }) async {
    final validationMessage = draft.validationError(timeZoneValidator);
    if (validationMessage != null) {
      _settingsMessage = validationMessage;
      notifyListeners();
      return;
    }

    final payload = draft.toJson();
    payload['if_match'] = _settings?.version ?? 0;
    try {
      final saved = await api.putSettings(
        draft.copyWith(origin: _origin),
        ifMatchVersion: _settings?.version ?? 0,
      );
      _settings = saved;
      _settingsMessage = null;
      outbox.remove('settings');
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.offline) {
        outbox.enqueue(
          NovaOutboxOperation.saveSettings,
          payload,
          id: 'settings',
        );
        _settings = draft.copyWith(origin: _origin);
        _settingsMessage =
            'Sin conexión: los ajustes se aplicarán al reconectar.';
      } else {
        _settingsMessage = error.message;
        if (error.kind == NovaApiErrorKind.conflict) await loadSettings();
      }
    } finally {
      notifyListeners();
    }
  }

  Future<void> replayOutbox() async {
    if (_replaying || outbox.isEmpty) return;
    _replaying = true;
    try {
      for (final entry in outbox.entries) {
        if (!await connectivity.isOnline()) break;
        try {
          await _dispatch(entry);
          outbox.remove(entry.id);
        } on NovaApiException catch (error) {
          if (error.kind == NovaApiErrorKind.offline) break;
          if (error.isPermanent) {
            outbox.remove(entry.id);
            _message = error.message;
            if (entry.operation == NovaOutboxOperation.saveSettings) {
              _settingsMessage = error.message;
            }
            if (entry.operation == NovaOutboxOperation.pair) {
              _pairingStatus = error.kind == NovaApiErrorKind.conflict
                  ? PairingStatus.conflict
                  : PairingStatus.invalidCode;
            }
            notifyListeners();
          } else {
            outbox.markAttempt(entry.id);
          }
        }
      }
      if (outbox.isEmpty && _deviceId != null) await connectEvents();
      // Catch-up after replay; syncChanges is a no-op when offline or signed out.
      await syncChanges();
    } finally {
      _replaying = false;
      notifyListeners();
    }
  }

  Future<void> _dispatch(OutboxEntry entry) async {
    switch (entry.operation) {
      case NovaOutboxOperation.pair:
        await _performPair(
          NovaPairRequest(
            code: (entry.payload['code'] ?? '').toString(),
            name: (entry.payload['name'] ?? 'Nova Sala').toString(),
            appVersion: (entry.payload['app_version'] ?? NovaAppInfo.appVersion)
                .toString(),
          ),
        );
      case NovaOutboxOperation.renameDevice:
        await api.renameDevice(
          (entry.payload['device_id'] ?? '').toString(),
          (entry.payload['name'] ?? '').toString(),
        );
      case NovaOutboxOperation.revokeDevice:
        final id = (entry.payload['device_id'] ?? '').toString();
        await api.revokeDevice(id);
        if (id == _deviceId) await handleDeviceRevoked();
      case NovaOutboxOperation.saveSettings:
        final draft = NovaAssistantSettings.fromJson(entry.payload);
        final saved = await api.putSettings(
          draft,
          ifMatchVersion: int.tryParse(
            entry.payload['if_match']?.toString() ?? '',
          ),
        );
        _settings = saved;
        _settingsMessage = null;
    }
  }

  /// Handles `device.state`, `device.updated`, `settings.updated`, `reminder.fired`.
  void handleRemoteEvent(NovaEvent event) => _onRemoteEvent(event);

  /// The backend republishes `reminder.fired` for idempotent retries. A plain
  /// Set literal keeps insertion order, so evicting `first` drops the oldest.
  void _rememberFireId(String fireId) {
    if (_seenFireIds.add(fireId) && _seenFireIds.length > _seenFireIdLimit) {
      _seenFireIds.remove(_seenFireIds.first);
    }
  }

  void _clearSeenFireIds() => _seenFireIds.clear();

  /// Applies `aggregate_type == "turn"` changes from `/sync`. The cursor moves
  /// forward only after every change in the page has been applied; failures
  /// leave both the cursor and the already-applied turns intact, so the next
  /// attempt dedupes by `aggregate_id`.
  Future<void> syncChanges() async {
    if (_syncingChanges || !_isOnline) return;
    final access = await tokens.readUserAccess();
    if (access == null || access.isEmpty) return;
    _syncingChanges = true;
    try {
      final page = await api.syncPage(_syncCursor);
      _applyTurnChanges(page.changes);
      if (_isNewerCursor(page.nextCursor)) {
        _syncCursor = page.nextCursor;
        notifyListeners();
      }
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.authentication) {
        handleUserSessionExpired();
      }
      // Network/server failures keep the previous cursor for the next replay.
    } on Object {
      // A malformed page must not consume the cursor.
    } finally {
      _syncingChanges = false;
    }
  }

  bool _isNewerCursor(String next) {
    final candidate = int.tryParse(next);
    final current = int.tryParse(_syncCursor);
    if (candidate == null || current == null) return next != _syncCursor;
    return candidate > current;
  }

  void _applyTurnChanges(List<Map<String, dynamic>> changes) {
    final additions = <NovaTurn>[];
    for (final change in changes) {
      if (change['aggregate_type']?.toString() != 'turn') continue;
      final payload = change['payload'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(change['payload'] as Map<String, dynamic>)
          : <String, dynamic>{};
      final fromAggregate = change['aggregate_id']?.toString();
      final rawId = fromAggregate != null && fromAggregate.isNotEmpty
          ? fromAggregate
          : (payload['id'] ?? payload['turn_id'])?.toString();
      if (rawId == null || rawId.isEmpty || _seenTurnIds.contains(rawId)) {
        continue;
      }
      final turn = NovaTurn.fromSyncChange(change);
      if (!_seenTurnIds.add(turn.id)) continue;
      additions.add(turn);
    }
    if (additions.isEmpty) return;

    _turns
      ..addAll(additions)
      ..sort(_compareTurns);
    if (_turns.length > maxVisibleTurns) {
      _turns.removeRange(0, _turns.length - maxVisibleTurns);
    }
    notifyListeners();
  }

  int _compareTurns(NovaTurn a, NovaTurn b) {
    final byDate = a.createdAt.compareTo(b.createdAt);
    return byDate != 0 ? byDate : a.id.compareTo(b.id);
  }

  void _clearConversation() {
    _turns.clear();
    _seenTurnIds.clear();
    _syncCursor = initialSyncCursor;
  }

  void _onRemoteEvent(NovaEvent event) {
    switch (event.type) {
      case 'device.state':
        final id =
            (event.payload['device_id'] ??
                    event.payload['aggregate_id'] ??
                    _deviceId)
                ?.toString();
        if (id == null) return;
        final device = deviceById(id);
        if (device == null) return;
        final state = (event.payload['new_state'] ?? event.payload['state'])
            ?.toString();
        // DeviceStateChanged carries only device_id/user_id/state. Keep the
        // server-provided last_seen_at from the device list; never fabricate it.
        final rawSeen = event.payload['last_seen_at']?.toString();
        final seen = rawSeen == null ? null : DateTime.tryParse(rawSeen);
        _updateDevice(
          device.copyWith(
            lastState: state,
            lastSeenAt: seen ?? device.lastSeenAt,
          ),
        );
      case 'device.updated':
        final id =
            (event.payload['id'] ??
                    event.payload['device_id'] ??
                    event.payload['aggregate_id'])
                ?.toString();
        if (id == null) return;
        final existing = deviceById(id);
        if (existing == null) {
          final incoming = PairedDevice.fromJson(event.payload);
          if (incoming.id.isNotEmpty) {
            _devices = <PairedDevice>[..._devices, incoming];
            notifyListeners();
          }
          return;
        }
        _updateDevice(
          existing.copyWith(
            name: event.payload['name']?.toString() ?? existing.name,
            appVersion:
                event.payload['app_version']?.toString() ?? existing.appVersion,
            lastState:
                event.payload['last_state']?.toString() ?? existing.lastState,
            revokedAt: event.payload['revoked_at'] == null
                ? existing.revokedAt
                : DateTime.tryParse(event.payload['revoked_at'].toString()),
          ),
        );
      case 'settings.updated':
        _settings = NovaAssistantSettings.fromJson(event.payload);
        _settingsMessage = null;
        notifyListeners();
      case 'reminder.fired':
        final fireId = event.payload['fire_id']?.toString();
        // Old events have no fire_id; keep notifying those as before.
        if (fireId != null && fireId.isNotEmpty) {
          if (_seenFireIds.contains(fireId)) return;
          _rememberFireId(fireId);
        }
        _lastReminderId = event.payload['reminder_id']?.toString();
        notifyListeners();
    }
  }

  Future<void> handleDeviceRevoked() async {
    // Dedupe is device/user scoped: a freshly paired device must see replays.
    _clearSeenFireIds();
    if (_deviceId == null && _pairingStatus == PairingStatus.pairingRequired) {
      return;
    }
    await tokens.clearDevice();
    events.disconnect();
    _deviceId = null;
    _setPairingStatus(
      PairingStatus.pairingRequired,
      'Necesitas volver a vincular el dispositivo con un QR nuevo.',
    );
  }

  void handleUserSessionExpired() {
    _clearSeenFireIds();
    _clearConversation();
    _isUserAuthenticated = false;
    _setPairingStatus(
      PairingStatus.error,
      'Tu sesión expiró. Inicia sesión de nuevo.',
    );
  }

  void _onConnectivity(bool isOnline) {
    _isOnline = isOnline;
    notifyListeners();
    if (!isOnline) return;
    // Outbox replay is not a prerequisite for WSS: an empty queue still needs
    // to bring the live event stream back after the network returns.
    unawaited(replayOutbox());
    unawaited(connectEvents());
    unawaited(syncChanges());
  }

  void _setPairingStatus(PairingStatus status, String? message) {
    _pairingStatus = status;
    _message = message;
    notifyListeners();
  }

  void _updateDevice(PairedDevice updated) {
    _devices = _devices
        .map(
          (PairedDevice device) => device.id == updated.id ? updated : device,
        )
        .toList();
    notifyListeners();
  }

  void _removeDevice(String id) {
    _devices = _devices
        .where((PairedDevice device) => device.id != id)
        .toList();
    notifyListeners();
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _eventSubscription?.cancel();
    events.dispose();
    connectivity.dispose();
    super.dispose();
  }
}
