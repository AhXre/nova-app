import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/models/reminder.dart';

import 'test_helpers.dart';

Map<String, dynamic> _serverReminder({
  required String content,
  required int version,
}) {
  return <String, dynamic>{
    'id': 'rem-1',
    'content': content,
    'due_at': DateTime.utc(2026, 11, 30, 9).toIso8601String(),
    'status': 'pending',
    'origin': 'mobile',
    'version': version,
  };
}

void main() {
  test('409 recarga la versión del servidor, avisa y solo reintenta si el usuario confirma',
      () async {
    final patchVersions = <dynamic>[];
    var patches = 0;
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.method == 'PATCH') {
          patches++;
          patchVersions.add(jsonDecode(request.body)['expected_version']);
          if (patches == 1) {
            return jsonResponse(<String, dynamic>{
              'detail': 'version conflict',
            }, 409);
          }
          return jsonResponse(_serverReminder(content: 'Edición local', version: 3));
        }
        if (request.method == 'GET' && request.url.path.endsWith('/reminders/rem-1')) {
          return jsonResponse(_serverReminder(content: 'Versión del servidor', version: 2));
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    final local = NovaReminder(
      id: 'rem-1',
      content: 'Edición local',
      dueAt: DateTime.utc(2026, 11, 30, 9),
      version: 1,
      status: NovaReminderStatus.pending,
      origin: NovaReminderOrigin.mobile,
    );

    await repository.updateReminder(
      local,
      content: 'Edición local',
      dueAt: DateTime.utc(2026, 11, 30, 9),
    );

    expect(repository.reminderNotice, contains('Conflicto 409'));
    expect(repository.reminderNotice, contains('v2'));
    expect(repository.hasPendingReminderRetry, isTrue);
    expect(repository.reminders.single.content, 'Versión del servidor');
    expect(repository.reminders.single.version, 2);
    expect(patches, 1, reason: 'no se re aplica el borrador automáticamente');

    await repository.retryReminderMutation();
    expect(patchVersions, <dynamic>[1, 2]);
    expect(patches, 2);
    expect(repository.hasPendingReminderRetry, isFalse);
    expect(repository.reminderNotice, isNull);
    expect(repository.reminders.single.content, 'Edición local');
  });

  test('409 al crear recarga la versión aceptada y permite reintentar', () async {
    var posts = 0;
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.method == 'POST' && request.url.path.endsWith('/reminders')) {
          posts++;
          if (posts == 1) {
            return jsonResponse(<String, dynamic>{'detail': 'duplicado'}, 409);
          }
          return jsonResponse(_serverReminder(content: 'Nueva tarea', version: 1), 201);
        }
        if (request.method == 'GET') {
          return http.Response('', 404);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    await repository.createReminder(
      content: 'Nueva tarea',
      dueAt: DateTime.utc(2026, 11, 30, 9),
      id: 'rem-1',
    );
    expect(posts, 1);
    expect(repository.reminderNotice, contains('Conflicto 409'));
    expect(repository.hasPendingReminderRetry, isTrue);
    expect(repository.reminders, isEmpty);

    await repository.retryReminderMutation();
    expect(posts, 2);
    expect(repository.reminderNotice, isNull);
    expect(repository.reminders.single.content, 'Nueva tarea');
  });
}
