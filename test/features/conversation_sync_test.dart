import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';

import 'test_helpers.dart';

Map<String, dynamic> _turnChange({
  required int changeId,
  required String turnId,
  required DateTime createdAt,
  String userText = '¿Qué hora es?',
  String responseText = 'Son las diez.',
}) {
  return <String, dynamic>{
    'id': changeId,
    'aggregate_type': 'turn',
    'aggregate_id': turnId,
    'version': 1,
    'occurred_at': createdAt.toUtc().toIso8601String(),
    'payload': <String, dynamic>{
      'id': turnId,
      'user_id': 'user-1',
      'device_id': 'dev-1',
      'user_text': userText,
      'intent': 'time_date',
      'response_text': responseText,
      'created_at': createdAt.toIso8601String(),
    },
  };
}

http.Response _syncResponse(List<Map<String, dynamic>> changes, int cursor) =>
    jsonResponse(<String, dynamic>{
      'changes': changes,
      'next_cursor': cursor,
    });

void main() {
  test('/sync expone next_cursor y conserva sync(String)', () async {
    final requests = <http.Request>[];
    final tokens = InMemoryTokenStore();
    await tokens.saveUserTokens(access: 'user-token', refresh: 'user-refresh');
    final api = NovaApiClient(
      httpClient: MockClient((http.Request request) async {
        requests.add(request);
        return jsonResponse(<String, dynamic>{
          'changes': <dynamic>[
            _turnChange(
              changeId: 4,
              turnId: 'turn-1',
              createdAt: DateTime.utc(2026, 11, 29, 10, 15),
            ),
          ],
          'next_cursor': 9,
        });
      }),
      baseUrl: testBaseUrl,
      tokenStore: tokens,
    );

    final page = await api.syncPage('7');
    final legacy = await api.sync('7');

    expect(page.nextCursor, '9');
    expect(page.changes, hasLength(1));
    expect(legacy, hasLength(1));
    expect(requests, hasLength(2));
    for (final request in requests) {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/sync');
      expect(request.url.queryParameters['since'], '7');
      expect(request.headers['Authorization'], 'Bearer user-token');
    }
  });

  test('turns se deduplican por aggregate_id, se ordenan y avanzan el cursor',
      () async {
    final cursors = <String?>[];
    final first = DateTime.utc(2026, 11, 29, 10, 15);
    final middle = first.add(const Duration(minutes: 1));
    final last = first.add(const Duration(minutes: 2));
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        final since = request.url.queryParameters['since'];
        cursors.add(since);
        if (since == '0') {
          return _syncResponse(<Map<String, dynamic>>[
            _turnChange(
              changeId: 3,
              turnId: 'turn-3',
              createdAt: last,
              userText: 'Pregunta 3',
              responseText: 'Respuesta 3',
            ),
            _turnChange(
              changeId: 1,
              turnId: 'turn-1',
              createdAt: first,
              userText: 'Pregunta 1',
              responseText: 'Respuesta 1',
            ),
            _turnChange(
              changeId: 2,
              turnId: 'turn-1',
              createdAt: first,
              userText: 'Pregunta 1 repetida',
              responseText: 'No debe aparecer',
            ),
            <String, dynamic>{
              'id': 4,
              'aggregate_type': 'reminder',
              'aggregate_id': 'rem-1',
              'payload': <String, dynamic>{'content': 'No soy un turno'},
            },
          ], 7);
        }
        return _syncResponse(<Map<String, dynamic>>[
          _turnChange(
            changeId: 5,
            turnId: 'turn-2',
            createdAt: middle,
            userText: 'Pregunta 2',
            responseText: 'Respuesta 2',
          ),
          _turnChange(
            changeId: 6,
            turnId: 'turn-1',
            createdAt: first,
            userText: 'Pregunta 1 repetida',
            responseText: 'No debe aparecer',
          ),
        ], 9);
      }),
    );
    addTearDown(repository.dispose);

    await repository.syncChanges();
    expect(repository.syncCursor, '7');
    expect(
      repository.turns.map((turn) => turn.id).toList(),
      <String>['turn-1', 'turn-3'],
    );
    expect(repository.turns.first.responseText, 'Respuesta 1');

    await repository.syncChanges();
    expect(cursors, <String?>['0', '7']);
    expect(
      repository.turns.map((turn) => turn.id).toList(),
      <String>['turn-1', 'turn-2', 'turn-3'],
    );
    expect(
      repository.turns.map((turn) => turn.userText).toList(),
      <String>['Pregunta 1', 'Pregunta 2', 'Pregunta 3'],
    );
  });

  test('el cursor no avanza si /sync falla y se reintenta desde el mismo punto',
      () async {
    var calls = 0;
    final created = DateTime.utc(2026, 11, 29, 12);
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        calls++;
        if (calls == 1) {
          return jsonResponse(<String, dynamic>{'detail': 'server error'}, 500);
        }
        expect(request.url.queryParameters['since'], '0');
        return _syncResponse(<Map<String, dynamic>>[
          _turnChange(changeId: 1, turnId: 'turn-1', createdAt: created),
        ], 4);
      }),
    );
    addTearDown(repository.dispose);

    await repository.syncChanges();
    expect(repository.syncCursor, '0');
    expect(repository.turns, isEmpty);

    await repository.syncChanges();
    expect(calls, 2);
    expect(repository.syncCursor, '4');
    expect(repository.turns, hasLength(1));
  });

  test('la vista conserva solo las 200 interacciones más recientes', () async {
    final base = DateTime.utc(2026, 11, 29);
    final changes = <Map<String, dynamic>>[
      for (var index = 0; index < 205; index++)
        _turnChange(
          changeId: index + 1,
          turnId: 'turn-${index.toString().padLeft(3, '0')}',
          createdAt: base.add(Duration(minutes: index)),
          userText: 'Pregunta $index',
          responseText: 'Respuesta $index',
        ),
    ].reversed.toList();
    final repository = await buildRepository(
      client: MockClient((_) async => _syncResponse(changes, 300)),
    );
    addTearDown(repository.dispose);

    await repository.syncChanges();

    expect(repository.turns, hasLength(200));
    expect(repository.turns.first.id, 'turn-005');
    expect(repository.turns.last.id, 'turn-204');
    final dates = repository.turns.map((turn) => turn.createdAt).toList();
    final sortedDates = List<DateTime>.from(dates)..sort();
    expect(dates, orderedEquals(sortedDates));
  });
}
