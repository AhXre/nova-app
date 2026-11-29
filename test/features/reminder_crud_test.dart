import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/models/reminder.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/network/nova_push_token_provider.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/outbox/nova_outbox.dart';
import 'package:nova_app/data/repository/nova_repository.dart';

import 'test_helpers.dart';

const String _reminderId = '11111111-1111-4111-8111-111111111111';

Map<String, dynamic> _serverReminder({
  String id = _reminderId,
  int version = 1,
  String status = 'pending',
}) {
  return <String, dynamic>{
    'id': id,
    'content': 'Tomar medicamento',
    'due_at': DateTime.utc(2026, 11, 30, 9).toIso8601String(),
    'recurrence': null,
    'series_id': null,
    'status': status,
    'origin': 'mobile',
    'version': version,
    'created_at': DateTime.utc(2026, 11, 29, 9).toIso8601String(),
    'updated_at': DateTime.utc(2026, 11, 29, 9).toIso8601String(),
  };
}

NovaReminder get _localReminder => NovaReminder(
      id: _reminderId,
      content: 'Tomar medicamento',
      dueAt: DateTime.utc(2026, 11, 30, 9),
      version: 1,
      status: NovaReminderStatus.pending,
      origin: NovaReminderOrigin.mobile,
    );

void main() {
  test('CRUD real usa POST/PATCH/DELETE con id, origen y expected_version', () async {
    final requests = <http.Request>[];
    final tokens = InMemoryTokenStore();
    await tokens.saveUserTokens(access: 'user-token', refresh: 'user-refresh');
    await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
    final api = NovaApiClient(
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        if (request.method == 'GET') return jsonResponse(_serverReminder());
        if (request.method == 'DELETE') {
          return http.Response('', 204);
        }
        return jsonResponse(_serverReminder(version: 2), 201);
      }),
      baseUrl: testBaseUrl,
      tokenStore: tokens,
    );

    await api.createReminder(_localReminder, origin: NovaReminderOrigin.mobile);
    await api.updateReminder(
      _reminderId,
      content: 'Tomar medicamento',
      dueAt: DateTime.utc(2026, 11, 30, 9),
      expectedVersion: 1,
    );
    await api.deleteReminder(_reminderId);
    await api.snoozeReminder(
      _reminderId,
      snoozeUntil: DateTime.utc(2026, 11, 30, 10),
      expectedVersion: 2,
    );
    await api.markReminderDone(_reminderId);
    await api.registerPushToken('device-push-token');

    final create = requests.firstWhere(
      (http.Request request) =>
          request.method == 'POST' && request.url.path.endsWith('/reminders'),
    );
    final createBody = jsonDecode(create.body) as Map<String, dynamic>;
    expect(createBody['id'], _reminderId);
    expect(createBody['origin'], 'mobile');
    expect(create.headers['Authorization'], 'Bearer user-token');

    final patch = requests.firstWhere(
      (http.Request request) => request.method == 'PATCH',
    );
    expect(jsonDecode(patch.body)['expected_version'], 1);

    final snooze = requests.firstWhere(
      (http.Request request) => request.url.path.endsWith('/snooze'),
    );
    expect(jsonDecode(snooze.body)['snooze_until'], isNotNull);
    expect(
      requests
          .where((request) => request.url.path.endsWith('/done'))
          .map((request) => request.method),
      <String>['POST'],
    );

    final push = requests.firstWhere(
      (http.Request request) => request.url.path.endsWith('/push-token'),
    );
    expect(push.headers['Authorization'], 'Bearer device-token');
    expect(jsonDecode(push.body)['token'], 'device-push-token');
  });

  test('sin proveedor nativo no se registra token y queda en diagnóstico', () async {
    final requests = <http.Request>[];
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        requests.add(request);
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    await repository.registerPushToken();
    expect(repository.pushTokenStatus, contains('no-op'));
    expect(
      requests.where((request) => request.url.path.endsWith('/push-token')),
      isEmpty,
    );
  });

  test('un proveedor inyectado sí registra el token por REST', () async {
    final requests = <http.Request>[];
    final tokens = InMemoryTokenStore();
    await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        requests.add(request);
        return jsonResponse(<dynamic>[]);
      }),
      tokens: tokens,
    );
    addTearDown(repository.dispose);
    // The port is injectable through the constructor; buildRepository keeps
    // the default no-op, so drive the alternative through NovaRepository.
    final withProvider = NovaRepository(
      api: repository.api,
      events: repository.events,
      connectivity: repository.connectivity,
      tokens: tokens,
      outbox: NovaOutbox(storage: InMemoryOutboxStorage()),
      pushTokenProvider: _FakePushTokenProvider('native-token'),
    );
    addTearDown(withProvider.dispose);

    await withProvider.registerPushToken();
    expect(withProvider.pushTokenStatus, contains('registrado'));
    expect(
      requests.where((request) => request.url.path.endsWith('/push-token')),
      hasLength(1),
    );
  });

  test('offline encola create/update/delete con id estable y deduplica replay', () async {
    final requests = <http.Request>[];
    final connectivity = FakeConnectivity(online: false);
    final outbox = NovaOutbox(storage: InMemoryOutboxStorage());
    var isOnline = false;
    final client = MockClient((http.Request request) async {
      requests.add(request);
      if (!isOnline) throw http.ClientException('offline');
      if (request.method == 'POST') return jsonResponse(_serverReminder(), 201);
      if (request.method == 'PATCH') return jsonResponse(_serverReminder(version: 4));
      return jsonResponse(<dynamic>[]);
    });
    final repository = await buildRepository(
      client: client,
      connectivity: connectivity,
      outbox: outbox,
    );
    addTearDown(repository.dispose);

    await repository.createReminder(
      content: 'Tarea sin conexión',
      dueAt: DateTime.utc(2026, 11, 30, 9),
      id: _reminderId,
    );
    expect(outbox.count, 1);
    expect(outbox.entries.first.id, 'createReminder-$_reminderId');
    expect(outbox.entries.first.payload['id'], _reminderId);
    expect(outbox.entries.first.payload['origin'], 'mobile');

    outbox.enqueueReminder(
      NovaOutboxOperation.createReminder,
      outbox.entries.first.payload,
    );
    expect(outbox.count, 1, reason: 'el client id es la clave de idempotencia');

    outbox.enqueueReminder(
      NovaOutboxOperation.updateReminder,
      <String, dynamic>{
        'id': _reminderId,
        'content': 'Cambio sin conexión',
        'due_at': DateTime.utc(2026, 11, 30, 9).toIso8601String(),
        'expected_version': 3,
      },
    );
    final payload = outbox.entries
        .firstWhere((entry) => entry.operation == NovaOutboxOperation.updateReminder)
        .payload;
    expect(payload['expected_version'], 3);
    expect(outbox.hasReminderMutation(_reminderId), isTrue);

    isOnline = true;
    connectivity.setOnline(true);
    await repository.replayOutbox();
    await pumpEventQueue(times: 6); // el listener de conectividad también reintenta
    await repository.replayOutbox(); // idempotente: no duplica la petición
    expect(
      requests
          .where(
            (request) =>
                request.method == 'POST' &&
                request.url.path.endsWith('/reminders'),
          )
          .length,
      2, // intento offline + un único replay por client id
    );
    expect(outbox.isEmpty, isTrue);
  });
}

class _FakePushTokenProvider implements NovaPushTokenProvider {
  const _FakePushTokenProvider(this.token);

  final String token;

  @override
  Future<String?> readToken() async => token;
}
