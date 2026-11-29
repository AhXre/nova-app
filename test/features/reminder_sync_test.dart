import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/models/reminder.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/repository/nova_repository.dart';

import 'test_helpers.dart';

Map<String, dynamic> _reminderChange({
  required int changeId,
  required String id,
  required int version,
  String eventType = 'reminder.updated',
  String? content,
}) {
  return <String, dynamic>{
    'id': changeId,
    'event_type': eventType,
    'aggregate_type': 'reminder',
    'aggregate_id': id,
    'version': version,
    'payload': <String, dynamic>{
      'reminder_id': id,
      'version': version,
      'content': ?content,
      'due_at': ?(content == null
          ? null
          : DateTime.utc(2026, 11, 30, 9).toIso8601String()),
    },
  };
}

http.Response _page(List<Map<String, dynamic>> changes, int nextCursor) =>
    jsonResponse(<String, dynamic>{
      'changes': changes,
      'next_cursor': nextCursor,
    });

/// Shape emitted by backend `GetChanges`: no content/due_at/status snapshot.
Map<String, dynamic> _sparseReminderChange({
  required int changeId,
  required String id,
  required int version,
  String eventType = 'reminder.updated',
  String? seriesId,
}) {
  return <String, dynamic>{
    'id': changeId,
    'event_type': eventType,
    'aggregate_type': 'reminder',
    'aggregate_id': id,
    'version': version,
    'series_id': seriesId,
    'payload': <String, dynamic>{
      'reminder_id': id,
      'version': version,
      'series_id': seriesId,
    },
  };
}

Map<String, dynamic> _serverReminderJson({
  required String id,
  required String content,
  required int version,
  required String status,
  String? seriesId,
}) {
  return <String, dynamic>{
    'id': id,
    'content': content,
    'due_at': DateTime.utc(2026, 11, 30, 9).toIso8601String(),
    'status': status,
    'origin': 'mobile',
    'version': version,
    'series_id': seriesId,
    'created_at': DateTime.utc(2026, 11, 29, 9).toIso8601String(),
    'updated_at': DateTime.utc(2026, 11, 29, 10).toIso8601String(),
  };
}

void main() {
  test('WSS reminder.* provoca refetch de /sync en menos de 5 s', () async {
    final syncRequests = <DateTime>[];
    final started = DateTime.now();
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.url.path.endsWith('/sync')) {
          syncRequests.add(DateTime.now());
          return _page(<Map<String, dynamic>>[], 1);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    for (final type in <String>[
      'reminder.created',
      'reminder.updated',
      'reminder.deleted',
    ]) {
      repository.handleRemoteEvent(
        NovaEvent(type, <String, dynamic>{
          'reminder_id': 'rem-1',
          'user_id': 'user-1',
          'series_id': null,
        }),
      );
    }
    await pumpEventQueue(times: 8);

    expect(syncRequests, isNotEmpty);
    for (final received in syncRequests) {
      expect(received.difference(started), lessThan(const Duration(seconds: 5)));
    }
    expect(repository.syncCursor, '1');
  });

  test('paginación aplica todas las páginas y deduplica por aggregate_id/version',
      () async {
    final cursors = <String?>[];
    final firstPage = <Map<String, dynamic>>[
      for (var index = 1; index <= 100; index++)
        _reminderChange(
          changeId: index,
          id: 'rem-1',
          version: index,
          content: 'Versión $index',
        ),
    ];
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.url.path.endsWith('/sync')) {
          cursors.add(request.url.queryParameters['since']);
          if (cursors.length == 1) return _page(firstPage, 100);
          return _page(<Map<String, dynamic>>[
            _reminderChange(
              changeId: 101,
              id: 'rem-1',
              version: 101,
              content: 'Versión final',
            ),
            _reminderChange(
              changeId: 102,
              id: 'rem-2',
              version: 2,
              eventType: 'reminder.deleted',
            ),
          ], 102);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    await repository.syncChanges();

    expect(cursors, <String?>['0', '100']);
    expect(repository.syncCursor, '102');
    expect(repository.reminders, hasLength(1));
    expect(repository.reminders.single.id, 'rem-1');
    expect(repository.reminders.single.version, 101);
    expect(repository.reminders.single.content, 'Versión final');
    expect(repository.hasReminder('rem-2'), isFalse, reason: 'tombstone');
  });

  test('si la segunda página falla el cursor se queda en la primera aplicada',
      () async {
    var calls = 0;
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        calls++;
        if (calls == 1) {
          return _page(<Map<String, dynamic>>[
            _reminderChange(
              changeId: 1,
              id: 'rem-1',
              version: 1,
              content: 'Primera página',
            ),
            for (var index = 2; index <= 100; index++)
              _reminderChange(
                changeId: index,
                id: 'rem-x-$index',
                version: 1,
                content: 'Relleno',
              ),
          ], 100);
        }
        if (calls == 2 || calls == 3) {
          return jsonResponse(<String, dynamic>{'detail': '500'}, 500);
        }
        return _page(<Map<String, dynamic>>[
          _reminderChange(
            changeId: 101,
            id: 'rem-2',
            version: 1,
            content: 'Segunda página',
          ),
        ], 101);
      }),
    );
    addTearDown(repository.dispose);

    await repository.syncChanges();
    expect(repository.syncCursor, '100');
    expect(repository.hasReminder('rem-1'), isTrue);

    await repository.syncChanges();
    expect(repository.syncCursor, '100', reason: 'la página fallida no avanza');

    await repository.syncChanges();
    expect(repository.syncCursor, '101');
    expect(repository.hasReminder('rem-2'), isTrue);
  });

  test('series_id sobrevive al cambio de /sync', () async {
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.url.path.endsWith('/sync')) {
          return _page(<Map<String, dynamic>>[
            <String, dynamic>{
              ..._reminderChange(
                changeId: 1,
                id: 'rem-1',
                version: 1,
                content: 'Serie',
              ),
              'series_id': 'series-1',
              'payload': <String, dynamic>{
                'reminder_id': 'rem-1',
                'version': 1,
                'content': 'Serie',
                'series_id': 'series-1',
                'due_at': DateTime.utc(2026, 11, 30, 9).toIso8601String(),
              },
            },
          ], 2);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    await repository.syncChanges();
    expect(repository.reminders.single.seriesId, 'series-1');
  });

  test('cambios /sync sin snapshot refrescan REST y el cursor avanza después',
      () async {
    late final NovaRepository repository;
    final paths = <String>[];
    String? cursorAtRefetch;
    var serveFresh = false;

    final staleUpdated = _serverReminderJson(
      id: 'rem-1',
      content: 'Versión antigua',
      version: 1,
      status: 'pending',
    );
    final staleDeleted = _serverReminderJson(
      id: 'rem-2',
      content: 'Borrar esta tarea',
      version: 1,
      status: 'pending',
    );
    final freshUpdated = _serverReminderJson(
      id: 'rem-1',
      content: 'Versión del servidor',
      version: 2,
      status: 'done',
      seriesId: 'series-2',
    );

    final client = MockClient((http.Request request) async {
      final path = request.url.path;
      paths.add(path);
      if (path.endsWith('/sync')) {
        return _page(<Map<String, dynamic>>[
          _sparseReminderChange(
            changeId: 1,
            id: 'rem-1',
            version: 2,
            seriesId: 'series-2',
          ),
          _sparseReminderChange(
            changeId: 2,
            id: 'rem-2',
            version: 2,
            eventType: 'reminder.deleted',
            seriesId: 'series-2',
          ),
        ], 2);
      }
      if (path.endsWith('/reminders')) {
        cursorAtRefetch = repository.syncCursor;
        return jsonResponse(
          serveFresh
              ? <dynamic>[freshUpdated]
              : <dynamic>[staleUpdated, staleDeleted],
        );
      }
      return jsonResponse(<dynamic>[]);
    });

    repository = await buildRepository(client: client);
    addTearDown(repository.dispose);
    // Restore authenticates loadReminders(); until serveFresh it still serves
    // the stale snapshots, so the convergence must come from syncChanges().
    await repository.restore();
    paths.clear();
    cursorAtRefetch = null;
    serveFresh = true;

    await repository.syncChanges();

    expect(paths.where((path) => path.endsWith('/sync')), hasLength(1));
    expect(paths.where((path) => path.endsWith('/reminders')), hasLength(1));
    expect(paths.first.endsWith('/sync'), isTrue);
    expect(paths[1].endsWith('/reminders'), isTrue);
    expect(cursorAtRefetch, '0', reason: 'el refetch ocurre antes de avanzar');
    expect(repository.syncCursor, '2');

    final refreshed = repository.reminders.single;
    expect(refreshed.id, 'rem-1');
    expect(refreshed.content, 'Versión del servidor');
    expect(refreshed.status, NovaReminderStatus.done);
    expect(refreshed.version, 2);
    expect(refreshed.seriesId, 'series-2');
    expect(repository.hasReminder('rem-2'), isFalse, reason: 'tombstone');

    await repository.syncChanges();
    expect(
      paths.where((path) => path.endsWith('/reminders')),
      hasLength(1),
      reason: 'el dedupe evita refetch repetido',
    );
    expect(repository.syncCursor, '2');
  });
}
