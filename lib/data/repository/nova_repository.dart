import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/nova_api_config.dart';
import '../models/assistant_settings.dart';
import '../models/conversation_turn.dart';
import '../models/log_entry.dart';
import '../models/paired_device.dart';
import '../models/reminder.dart';
import '../network/nova_api_client.dart';
import '../network/nova_api_exception.dart';
import '../network/nova_connectivity.dart';
import '../network/nova_event_client.dart';
import '../network/nova_push_token_provider.dart';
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

/// Health of the app's own passive `/health` probe. `degraded` is an app-side
/// signal only: it never becomes an eighth device state and is never published.
enum NovaHealthStatus { unknown, healthy, degraded }

bool _isErrorState(String? state) => state?.toUpperCase() == 'ERROR';

/// A local fire notification shown by the app while it is open. Deduplication
/// is by the backend `fire_id`, never by reminder id.
class NovaFireEvent {
  const NovaFireEvent({
    required this.fireId,
    required this.reminderId,
    required this.dueAt,
    required this.receivedAt,
  });

  final String fireId;
  final String reminderId;
  final DateTime? dueAt;
  final DateTime receivedAt;
}

/// Explicitly retriable local edit. A 409 never reapplies this draft by
/// itself: the user has to confirm the retry after seeing the server version.
class NovaReminderDraft {
  const NovaReminderDraft({
    this.id,
    required this.content,
    required this.dueAt,
    this.recurrence,
    this.seriesId,
    this.expectedVersion,
    required this.isUpdate,
  });

  final String? id;
  final String content;
  final DateTime dueAt;
  final String? recurrence;
  final String? seriesId;
  final int? expectedVersion;
  final bool isUpdate;

  Map<String, dynamic> toPayload(NovaReminderOrigin origin) =>
      <String, dynamic>{
        'id': id,
        'content': content,
        'due_at': dueAt.toUtc().toIso8601String(),
        'recurrence': recurrence,
        'series_id': seriesId,
        'expected_version': expectedVersion,
        'origin': novaReminderOriginName(origin),
      };

  factory NovaReminderDraft.fromPayload(Map<String, dynamic> payload) {
    final rawDue = payload['due_at']?.toString() ?? '';
    return NovaReminderDraft(
      id: payload['id']?.toString(),
      content: (payload['content'] ?? '').toString(),
      dueAt: DateTime.tryParse(rawDue)?.toUtc() ?? DateTime.now().toUtc(),
      recurrence: payload['recurrence']?.toString(),
      seriesId: payload['series_id']?.toString(),
      expectedVersion: int.tryParse(payload['expected_version']?.toString() ?? ''),
      isUpdate: payload['is_update'] == true ||
          payload['expected_version'] != null,
    );
  }
}

/// Single source of truth for pairing, devices, settings and shared reminders.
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
    NovaPushTokenProvider? pushTokenProvider,
    this._origin = NovaOrigin.mobile,
  }) : tokens = tokens ?? InMemoryTokenStore(),
       outbox = outbox ?? NovaOutbox(),
       _pushTokenProvider =
           pushTokenProvider ?? const NoNativePushTokenProvider() {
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
      pushTokenProvider: const NoNativePushTokenProvider(),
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

  NovaReminderOrigin get _reminderOrigin => novaReminderOrigin(_origin.wireValue);

  StreamSubscription<bool>? _connectivitySubscription;
  StreamSubscription<NovaEvent>? _eventSubscription;

  List<PairedDevice> _devices = <PairedDevice>[];
  NovaAssistantSettings? _settings;
  PairingStatus _pairingStatus = PairingStatus.idle;
  String? _message;
  String? _settingsMessage;
  bool _isOnline = true;
  NovaHealthStatus _healthStatus = NovaHealthStatus.unknown;
  NovaHealthProbe? _lastHealthProbe;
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

  /// Reminders come from REST and `/sync`; the local copy is a cache, never the
  /// source of truth. Deleted reminders disappear but their version is kept as
  /// a tombstone so a late change cannot resurrect them.
  static const int maxVisibleEvents = 60;
  static const int syncPageSize = 100;
  final List<NovaReminder> _reminders = <NovaReminder>[];
  final Map<String, int> _reminderVersions = <String, int>{};
  final Set<String> _seenReminderChangeIds = <String>{};
  final List<NovaFireEvent> _fireEvents = <NovaFireEvent>[];
  final List<LogEntry> _recentEvents = <LogEntry>[];
  final NovaPushTokenProvider _pushTokenProvider;
  String _pushTokenStatus = 'Sin proveedor nativo: registro no-op';
  String? _reminderNotice;
  NovaReminderDraft? _pendingReminderDraft;

  List<PairedDevice> get devices => List<PairedDevice>.unmodifiable(_devices);
  NovaAssistantSettings? get settings => _settings;
  PairingStatus get pairingStatus => _pairingStatus;
  String? get pairingMessage => _message;
  String? get settingsMessage => _settingsMessage;
  bool get isOnline => _isOnline;

  /// Health is derived from the passive probe *and* the existing connectivity
  /// signal. Offline always means degraded, even if the last probe was healthy.
  NovaHealthStatus get healthStatus => _isOnline
      ? _healthStatus
      : NovaHealthStatus.degraded;
  NovaHealthProbe? get lastHealthProbe => _lastHealthProbe;
  bool get isDegraded => healthStatus == NovaHealthStatus.degraded;
  String get healthLabel => switch (healthStatus) {
    NovaHealthStatus.healthy => 'Saludable',
    NovaHealthStatus.degraded => 'Degradado',
    NovaHealthStatus.unknown => 'Sin verificar',
  };

  /// Persistent, passive explanation of an authoritative `device.state=ERROR`.
  /// It uses only signals already present on the device projection: `state` and
  /// `last_seen_at`. There is no restart channel in WSS/REST, so no restart
  /// count or event is inferred here.
  String? get deviceErrorMessage {
    if (!_isErrorState(lastState)) return null;
    final seen = lastSeenAt?.toLocal().toString() ?? 'desconocida';
    return 'El dispositivo está en ERROR (última conexión: $seen).';
  }

  bool get isUserAuthenticated => _isUserAuthenticated;
  bool get isDevicePaired => _deviceId != null;
  String? get deviceId => _deviceId;
  int get pendingCount => outbox.count;
  String? get lastReminderId => _lastReminderId;
  NovaOrigin get origin => _origin;

  /// Live state is always read from the paired device projection updated by
  /// `device.state` / REST; the app never derives it locally.
  String? get lastState {
    final paired = deviceId;
    for (final device in _devices) {
      if (paired == null || device.id == paired) return device.lastState;
    }
    return null;
  }

  DateTime? get lastSeenAt {
    final paired = deviceId;
    for (final device in _devices) {
      if (paired == null || device.id == paired) return device.lastSeenAt;
    }
    return null;
  }

  bool get isEventStreamConnected => events.isConnected;

  /// Chat bubbles consumed by both phone and desktop. At most 200 interactions
  /// are exposed, oldest first.
  List<NovaTurn> get turns => List<NovaTurn>.unmodifiable(_turns);
  String get syncCursor => _syncCursor;

  /// Synced reminders, ordered by due date. `Reminder.toPresentation()` is the
  /// only bridge to the shared cards and editor.
  List<NovaReminder> get reminders => List<NovaReminder>.from(_reminders)
    ..sort((NovaReminder a, NovaReminder b) => a.dueAt.compareTo(b.dueAt));

  int get pendingReminderCount =>
      _reminders.where((NovaReminder reminder) => reminder.isPending).length;

  bool hasReminder(String id) => _reminderById(id) != null;

  List<NovaReminder> remindersOn(DateTime day) => reminders.where((reminder) {
        final local = reminder.dueAt.toLocal();
        return local.year == day.year &&
            local.month == day.month &&
            local.day == day.day;
      }).toList();

  List<NovaFireEvent> get fireEvents =>
      List<NovaFireEvent>.unmodifiable(_fireEvents);
  List<LogEntry> get recentEvents => List<LogEntry>.unmodifiable(_recentEvents);
  String get pushTokenStatus => _pushTokenStatus;
  String? get reminderNotice => _reminderNotice;
  bool get hasPendingReminderRetry => _pendingReminderDraft != null;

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

    if (_deviceId != null) {
      await connectEvents();
      await registerPushToken();
    }
    if (_isUserAuthenticated) {
      await Future.wait<void>(<Future<void>>[
        loadDevices(),
        loadSettings(),
        loadReminders(),
      ]);
    }
    if (_isOnline && outbox.isNotEmpty) await replayOutbox();
  }

  /// Refreshes the passive health signal. The app only observes: no state is
  /// published, no API mutation is made and the `/sync` cursor is untouched.
  /// A connectivity short-circuit never issues an HTTP request.
  Future<NovaHealthProbe> checkHealth() async {
    final online = await connectivity.isOnline();
    _isOnline = online;
    final probe = online
        ? await api.probeHealth()
        : const NovaHealthProbe(
          healthy: false,
          statusCode: null,
          attempts: 0,
        );
    final next = online && probe.healthy
        ? NovaHealthStatus.healthy
        : NovaHealthStatus.degraded;
    final changed = _healthStatus != next;
    _lastHealthProbe = probe;
    _healthStatus = next;
    if (changed) {
      final detail = !online
          ? 'sin conexión'
          : 'HTTP ${probe.statusCode ?? 'sin respuesta'}, '
              '${probe.attempts} intento(s)';
      _log(
        'HEALTH',
        'GET /health -> ${next.name}: $detail',
        <LogCategory>{
          LogCategory.health,
          if (next == NovaHealthStatus.degraded) LogCategory.error,
        },
      );
    }
    notifyListeners();
    return probe;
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
    _reminders.clear();
    _reminderVersions.clear();
    _seenReminderChangeIds.clear();
    _fireEvents.clear();
    _recentEvents.clear();
    _reminderNotice = null;
    _pendingReminderDraft = null;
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
    await registerPushToken();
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

  Future<void> loadReminders() async {
    if (!_isOnline || !_isUserAuthenticated) return;
    try {
      final reminders = await api.listReminders();
      for (final reminder in reminders) {
        _applyReminder(reminder, notify: false);
      }
      _log('REST', 'GET /reminders -> ${reminders.length} recordatorio(s)',
          <LogCategory>{LogCategory.reminders});
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.authentication) {
        handleUserSessionExpired();
      } else if (error.kind != NovaApiErrorKind.offline) {
        _log('REST', 'GET /reminders -> ${error.kind.name}',
            <LogCategory>{LogCategory.reminders, LogCategory.sync});
      }
    }
    notifyListeners();
  }

  /// Registers a token only when an injected native provider supplies one.
  /// Without a provider the fact is recorded for diagnostics and no endpoint
  /// is called (no Firebase dependency, no fabricated token).
  Future<void> registerPushToken() async {
    final token = await _pushTokenProvider.readToken();
    if (token == null || token.trim().isEmpty) {
      _pushTokenStatus = 'Sin proveedor nativo: registro no-op';
      _log('PUSH', _pushTokenStatus, <LogCategory>{LogCategory.sync});
      notifyListeners();
      return;
    }
    try {
      await api.registerPushToken(token);
      _pushTokenStatus = 'Token registrado (proveedor inyectado)';
    } on NovaApiException catch (error) {
      _pushTokenStatus = 'Registro fallido: ${error.kind.name}';
    }
    _log('PUSH', _pushTokenStatus, <LogCategory>{LogCategory.sync});
    notifyListeners();
  }

  /// Applies a server snapshot (or an optimistic local one) to the cache.
  /// Public so tests and the sync bridge can seed a known shared state.
  void applyReminder(NovaReminder reminder) => _applyReminder(reminder);

  NovaReminder? _reminderById(String id) {
    for (final reminder in _reminders) {
      if (reminder.id == id) return reminder;
    }
    return null;
  }

  void _applyReminder(
    NovaReminder reminder, {
    bool force = false,
    bool notify = true,
  }) {
    final known = _reminderVersions[reminder.id];
    if (!force && known != null && reminder.version < known) return;
    if (reminder.isDeleted) {
      _forgetReminder(reminder.id, version: reminder.version, notify: false);
      if (notify) notifyListeners();
      return;
    }
    final index = _reminders.indexWhere((item) => item.id == reminder.id);
    if (index == -1) {
      _reminders.add(reminder);
    } else {
      _reminders[index] = reminder;
    }
    _reminderVersions[reminder.id] =
        known != null && known > reminder.version ? known : reminder.version;
    if (notify) notifyListeners();
  }

  void _forgetReminder(
    String id, {
    int? version,
    bool notify = true,
  }) {
    _reminders.removeWhere((reminder) => reminder.id == id);
    if (version != null) {
      final known = _reminderVersions[id] ?? 0;
      if (version > known) _reminderVersions[id] = version;
    }
    if (notify) notifyListeners();
  }

  Future<String> createReminder({
    required String content,
    required DateTime dueAt,
    String? recurrence,
    String? seriesId,
    String? id,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.validation,
        'Escribe el contenido del recordatorio.',
        statusCode: 422,
      );
    }
    final draft = NovaReminderDraft(
      id: id ?? NovaReminder.newId(),
      content: trimmed,
      dueAt: dueAt,
      recurrence: recurrence,
      seriesId: seriesId,
      isUpdate: false,
    );
    await _sendCreate(draft);
    return draft.id!;
  }

  Future<void> _sendCreate(NovaReminderDraft draft) async {
    final optimistic = NovaReminder(
      id: draft.id!,
      content: draft.content,
      dueAt: draft.dueAt,
      version: 0,
      status: NovaReminderStatus.pending,
      origin: _reminderOrigin,
      recurrence: draft.recurrence,
      seriesId: draft.seriesId,
    );
    _applyReminder(optimistic, force: true, notify: false);
    final payload = draft.toPayload(_reminderOrigin);
    try {
      final saved = await api.createReminder(optimistic, origin: _reminderOrigin);
      _applyReminder(saved, force: true, notify: false);
      outbox.remove('createReminder-${draft.id}');
      _reminderNotice = null;
      _pendingReminderDraft = null;
      _log('REST', 'POST /reminders id=${draft.id} -> v${saved.version}',
          <LogCategory>{LogCategory.reminders, LogCategory.sync});
    } on NovaApiException catch (error) {
      await _handleReminderMutationError(
        error,
        draft,
        payload,
        NovaOutboxOperation.createReminder,
        optimistic,
      );
    }
    notifyListeners();
  }

  Future<void> updateReminder(
    NovaReminder reminder, {
    required String content,
    required DateTime dueAt,
    String? recurrence,
    String? seriesId,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      throw const NovaApiException(
        NovaApiErrorKind.validation,
        'Escribe el contenido del recordatorio.',
        statusCode: 422,
      );
    }
    final draft = NovaReminderDraft(
      id: reminder.id,
      content: trimmed,
      dueAt: dueAt,
      recurrence: recurrence,
      seriesId: seriesId,
      expectedVersion: reminder.version,
      isUpdate: true,
    );
    final optimistic = reminder.copyWith(
      content: draft.content,
      dueAt: draft.dueAt,
      recurrence: draft.recurrence,
      seriesId: draft.seriesId,
      clearSeriesId: draft.seriesId == null,
    );
    _applyReminder(optimistic, force: true, notify: false);
    final payload = draft.toPayload(_reminderOrigin)..['is_update'] = true;
    try {
      final saved = await api.updateReminder(
        reminder.id,
        content: draft.content,
        dueAt: draft.dueAt,
        recurrence: draft.recurrence,
        seriesId: draft.seriesId,
        expectedVersion: reminder.version,
      );
      _applyReminder(saved, force: true, notify: false);
      outbox.remove('updateReminder-${reminder.id}');
      _reminderNotice = null;
      _pendingReminderDraft = null;
      _log('REST', 'PATCH /reminders/${reminder.id} -> v${saved.version}',
          <LogCategory>{LogCategory.reminders, LogCategory.sync});
    } on NovaApiException catch (error) {
      await _handleReminderMutationError(
        error,
        draft,
        payload,
        NovaOutboxOperation.updateReminder,
        reminder,
      );
    }
    notifyListeners();
  }

  Future<void> deleteReminder(NovaReminder reminder) async {
    final draft = NovaReminderDraft(
      id: reminder.id,
      content: reminder.content,
      dueAt: reminder.dueAt,
      recurrence: reminder.recurrence,
      seriesId: reminder.seriesId,
      expectedVersion: reminder.version,
      isUpdate: true,
    );
    _forgetReminder(reminder.id, version: reminder.version, notify: false);
    final payload = draft.toPayload(_reminderOrigin)..['is_update'] = true;
    try {
      await api.deleteReminder(reminder.id);
      outbox.remove('deleteReminder-${reminder.id}');
      _reminderNotice = null;
      _pendingReminderDraft = null;
      _log('REST', 'DELETE /reminders/${reminder.id} (tombstone)',
          <LogCategory>{LogCategory.reminders, LogCategory.sync});
    } on NovaApiException catch (error) {
      await _handleReminderMutationError(
        error,
        draft,
        payload,
        NovaOutboxOperation.deleteReminder,
        reminder,
      );
    }
    notifyListeners();
  }

  Future<void> snoozeReminder(NovaReminder reminder, DateTime until) async {
    try {
      final saved = await api.snoozeReminder(
        reminder.id,
        snoozeUntil: until,
        expectedVersion: reminder.version,
      );
      _applyReminder(saved, force: true);
      _log('REST', 'POST /reminders/${reminder.id}/snooze -> v${saved.version}',
          <LogCategory>{LogCategory.reminders});
    } on NovaApiException catch (error) {
      _reminderNotice = error.message;
      _log('REST', 'snooze -> ${error.kind.name}',
          <LogCategory>{LogCategory.reminders});
      notifyListeners();
    }
  }

  Future<void> markReminderDone(NovaReminder reminder) async {
    try {
      final saved = await api.markReminderDone(reminder.id);
      if (saved != null) _applyReminder(saved, force: true);
      _log('REST', 'POST /reminders/${reminder.id}/done',
          <LogCategory>{LogCategory.reminders});
    } on NovaApiException catch (error) {
      _reminderNotice = error.message;
      _log('REST', 'done -> ${error.kind.name}',
          <LogCategory>{LogCategory.reminders});
      notifyListeners();
    }
  }

  Future<void> _handleReminderMutationError(
    NovaApiException error,
    NovaReminderDraft draft,
    Map<String, dynamic> payload,
    NovaOutboxOperation operation,
    NovaReminder previous,
  ) async {
    if (error.kind == NovaApiErrorKind.offline) {
      outbox.enqueueReminder(operation, payload);
      _reminderNotice =
          'Sin conexión: el cambio se aplicará al reconectar.';
    } else if (error.kind == NovaApiErrorKind.conflict) {
      await _recoverReminderConflict(draft);
    } else {
      _reminderNotice = error.message;
      _applyReminder(previous, force: true, notify: false);
    }
    _log('REST', '${operation.name} -> ${error.kind.name}',
        <LogCategory>{LogCategory.reminders, LogCategory.sync});
  }

  /// On 409 the accepted server version wins: reload it, surface a notice and
  /// keep the local edit only as an explicitly retriable draft. Never reapply
  /// automatically and never discard without telling the user.
  Future<NovaReminder?> _recoverReminderConflict(NovaReminderDraft draft) async {
    NovaReminder? server;
    final id = draft.id;
    if (id != null && id.isNotEmpty) {
      try {
        server = await api.getReminder(id);
        _applyReminder(server, force: true, notify: false);
      } on NovaApiException catch (error) {
        if (error.statusCode == 404) {
          _forgetReminder(id, notify: false);
        }
      }
    }
    _pendingReminderDraft = NovaReminderDraft(
      id: id,
      content: draft.content,
      dueAt: draft.dueAt,
      recurrence: draft.recurrence,
      seriesId: draft.seriesId,
      expectedVersion: server?.version ?? draft.expectedVersion,
      isUpdate: true,
    );
    _reminderNotice =
        'Conflicto 409: gana la versión del servidor'
        '${server == null ? '' : ' (v${server.version})'}. '
        'Revisa tus cambios y pulsa «Reintentar».';
    _log('SYNC', '409 en $id -> versión servidor '
        '${server?.version ?? 'no disponible'}',
        <LogCategory>{LogCategory.sync, LogCategory.reminders});
    return server;
  }

  /// User-triggered retry only. It always starts from the freshly loaded
  /// server version, so a rejected edit is never replayed behind the user.
  Future<void> retryReminderMutation() async {
    final draft = _pendingReminderDraft;
    if (draft == null || draft.id == null) return;
    _pendingReminderDraft = null;
    _reminderNotice = null;
    final current = _reminderById(draft.id!);
    if (current == null) {
      await _sendCreate(draft);
      return;
    }
    await updateReminder(
      current,
      content: draft.content,
      dueAt: draft.dueAt,
      recurrence: draft.recurrence,
      seriesId: draft.seriesId,
    );
  }

  void clearReminderNotice() {
    _reminderNotice = null;
    _pendingReminderDraft = null;
    notifyListeners();
  }

  void _log(
    String badge,
    String message,
    Set<LogCategory> categories,
  ) {
    final now = DateTime.now();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    _recentEvents.insert(
      0,
      LogEntry(time: time, badge: badge, message: message, categories: categories),
    );
    if (_recentEvents.length > maxVisibleEvents) {
      _recentEvents.removeRange(maxVisibleEvents, _recentEvents.length);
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
          final isReminder =
              entry.operation == NovaOutboxOperation.createReminder ||
              entry.operation == NovaOutboxOperation.updateReminder ||
              entry.operation == NovaOutboxOperation.deleteReminder;
          if (isReminder && error.kind == NovaApiErrorKind.conflict) {
            // The conflict was already explained and the edit is retriable;
            // dropping the stale queued entry avoids re-applying it forever.
            await _recoverReminderConflict(
              NovaReminderDraft.fromPayload(entry.payload),
            );
            outbox.remove(entry.id);
            notifyListeners();
          } else if (error.isPermanent) {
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
      case NovaOutboxOperation.createReminder:
        final draft = NovaReminderDraft.fromPayload(entry.payload);
        final reminder = NovaReminder(
          id: draft.id ?? NovaReminder.newId(),
          content: draft.content,
          dueAt: draft.dueAt,
          version: 0,
          status: NovaReminderStatus.pending,
          origin: novaReminderOrigin(entry.payload['origin']?.toString()),
          recurrence: draft.recurrence,
          seriesId: draft.seriesId,
        );
        final saved = await api.createReminder(reminder, origin: _reminderOrigin);
        _applyReminder(saved, force: true, notify: false);
        _log('OUTBOX', 'createReminder ${draft.id} -> v${saved.version}',
            <LogCategory>{LogCategory.sync, LogCategory.reminders});
      case NovaOutboxOperation.updateReminder:
        final draft = NovaReminderDraft.fromPayload(entry.payload);
        final id = draft.id ?? '';
        final saved = await api.updateReminder(
          id,
          content: draft.content,
          dueAt: draft.dueAt,
          recurrence: draft.recurrence,
          seriesId: draft.seriesId,
          expectedVersion: draft.expectedVersion ?? 1,
        );
        _applyReminder(saved, force: true, notify: false);
        _log('OUTBOX', 'updateReminder $id -> v${saved.version}',
            <LogCategory>{LogCategory.sync, LogCategory.reminders});
      case NovaOutboxOperation.deleteReminder:
        final id =
            NovaReminderDraft.fromPayload(entry.payload).id ?? '';
        await api.deleteReminder(id);
        _forgetReminder(id, notify: false);
        _log('OUTBOX', 'deleteReminder $id (tombstone)',
            <LogCategory>{LogCategory.sync, LogCategory.reminders});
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

  /// Applies `turn` and `reminder` changes from `/sync`. The cursor moves
  /// forward only after every change in the page has been applied; failures
  /// leave both the cursor and the already-applied state intact, so the next
  /// attempt dedupes by `aggregate_id`. Full pages are followed until the
  /// server stops advancing `next_cursor`.
  Future<void> syncChanges() async {
    if (_syncingChanges || !_isOnline) return;
    final access = await tokens.readUserAccess();
    if (access == null || access.isEmpty) return;
    _syncingChanges = true;
    var cursor = _syncCursor;
    try {
      while (true) {
        final page = await api.syncPage(cursor);
        final needsReminderRefresh = _applySyncChanges(page.changes);
        _log('SYNC', '/sync?since=$cursor -> '
            '${page.changes.length} cambio(s)', <LogCategory>{LogCategory.sync});
        // Backend change records carry only id/version/series_id, so the REST
        // snapshot must be re-read before this page is considered applied.
        // Doing it here (not at the end) also converges pages already applied
        // when a later page fails and the cursor stays put.
        if (needsReminderRefresh) await loadReminders();
        if (!_isNewerCursor(page.nextCursor, cursor)) break;
        cursor = page.nextCursor;
        _syncCursor = cursor;
        notifyListeners();
        // A short page means there is no next page to fetch. This also keeps
        // legacy payloads (whose next_cursor merely points at the last id)
        // from causing a redundant extra request.
        if (page.changes.length < syncPageSize) break;
      }
    } on NovaApiException catch (error) {
      if (error.kind == NovaApiErrorKind.authentication) {
        handleUserSessionExpired();
      }
      // Network/server failures keep the previous cursor for the next replay.
      _log('SYNC', '/sync -> ${error.kind.name}', <LogCategory>{LogCategory.sync});
    } on Object {
      // A malformed page must not consume the cursor.
      _log('SYNC', '/sync -> página inválida', <LogCategory>{LogCategory.sync});
    } finally {
      _syncingChanges = false;
    }
  }

  bool _isNewerCursor(String next, String current) {
    final candidate = int.tryParse(next);
    final previous = int.tryParse(current);
    if (candidate == null || previous == null) return next != current;
    return candidate > previous;
  }

  /// Returns whether a reminder change was newly accepted, so the caller can
  /// refresh the canonical REST snapshot before advancing the cursor.
  bool _applySyncChanges(List<Map<String, dynamic>> changes) {
    _applyTurnChanges(changes);
    return _applyReminderChanges(changes);
  }

  /// Backend reminder changes only carry the aggregate id, version and
  /// `series_id`; the full snapshot lives in the REST list. A snapshot embedded
  /// in a payload (used by older/mocked feeds) is applied directly. Either way
  /// the aggregate id + version is the dedupe key and deletes are tombstones.
  bool _applyReminderChanges(List<Map<String, dynamic>> changes) {
    var changed = false;
    for (final change in changes) {
      final eventType = (change['event_type'] ?? change['type'])?.toString();
      if (eventType != null &&
          !eventType.startsWith('reminder.') &&
          change['aggregate_type']?.toString() != 'reminder') {
        continue;
      }
      final id = (change['aggregate_id'] ??
              change['reminder_id'] ??
              change['payload']?['reminder_id'])
          ?.toString();
      if (id == null || id.isEmpty) continue;
      final changeKey = '${change['id'] ?? eventType}:$id';
      if (!_seenReminderChangeIds.add(changeKey)) continue;
      if (_seenReminderChangeIds.length > syncPageSize) {
        _seenReminderChangeIds.remove(_seenReminderChangeIds.first);
      }
      final rawVersion = (change['version'] ??
              change['payload']?['version'])
          ?.toString();
      final version = int.tryParse(rawVersion ?? '') ?? 0;
      final known = _reminderVersions[id] ?? 0;
      if (version < known) continue;
      _reminderVersions[id] = version;
      changed = true;
      final isDelete = eventType == 'reminder.deleted' ||
          change['deleted_at'] != null ||
          change['payload']?['deleted_at'] != null;
      if (isDelete) {
        _forgetReminder(id, version: version, notify: false);
        continue;
      }
      final payload = change['payload'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(change['payload'] as Map<String, dynamic>)
          : <String, dynamic>{};
      if (payload['content'] != null || payload['due_at'] != null) {
        _applyReminder(
          NovaReminder.fromJson(<String, dynamic>{
            ...payload,
            'id': id,
            'version': version,
          }),
          notify: false,
        );
      }
    }
    if (changed) notifyListeners();
    return changed;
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
        _log('WSS', 'settings.updated', <LogCategory>{LogCategory.webSocket});
        notifyListeners();
      case 'reminder.created':
      case 'reminder.updated':
      case 'reminder.deleted':
        _log('WSS', '$event.type '
            'reminder=${event.payload['reminder_id'] ?? event.payload['aggregate_id']}',
            <LogCategory>{LogCategory.webSocket, LogCategory.reminders});
        // The event carries no snapshot: refetch the shared feed right away.
        // A single in-flight guard in syncChanges keeps bursts cheap.
        unawaited(_refetchAfterReminderEvent());
      case 'reminder.fired':
        final fireId = event.payload['fire_id']?.toString();
        // Old events have no fire_id; keep notifying those as before.
        if (fireId != null && fireId.isNotEmpty) {
          if (_seenFireIds.contains(fireId)) return;
          _rememberFireId(fireId);
        }
        _lastReminderId = event.payload['reminder_id']?.toString();
        final rawDue = event.payload['due_at']?.toString();
        _fireEvents.insert(
          0,
          NovaFireEvent(
            fireId: fireId ??
                event.payload['event_id']?.toString() ??
                'legacy-$_lastReminderId-${DateTime.now().microsecondsSinceEpoch}',
            reminderId: _lastReminderId ?? '',
            dueAt: rawDue == null ? null : DateTime.tryParse(rawDue),
            receivedAt: DateTime.now(),
          ),
        );
        if (_fireEvents.length > maxVisibleEvents) {
          _fireEvents.removeRange(maxVisibleEvents, _fireEvents.length);
        }
        _log('WSS', 'reminder.fired '
            'reminder=$_lastReminderId fire=$fireId',
            <LogCategory>{LogCategory.webSocket, LogCategory.reminders});
        notifyListeners();
    }
  }

  /// WSS reminder events must refresh the local cache within seconds; doing
  /// both calls in parallel keeps that bound even on a slow /sync page.
  Future<void> _refetchAfterReminderEvent() async {
    await Future.wait<void>(<Future<void>>[syncChanges(), loadReminders()]);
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
    // Re-probe so a degraded banner can clear once the network is back.
    unawaited(checkHealth());
  }

  void _setPairingStatus(PairingStatus status, String? message) {
    _pairingStatus = status;
    _message = message;
    notifyListeners();
  }

  void _updateDevice(PairedDevice updated) {
    final wasError = _isErrorState(deviceById(updated.id)?.lastState);
    _devices = _devices
        .map(
          (PairedDevice device) => device.id == updated.id ? updated : device,
        )
        .toList();
    if (_isErrorState(updated.lastState) && !wasError) {
      // Only the already-known state and timestamp are recorded. No reason,
      // restart count or local inference is added to the log or the UI.
      final seen = updated.lastSeenAt?.toUtc().toIso8601String() ?? '—';
      _log(
        'ERROR',
        'device.state=ERROR última conexión=$seen',
        <LogCategory>{LogCategory.error},
      );
    }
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
