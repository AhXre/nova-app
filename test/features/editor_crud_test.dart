import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/models/reminder.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/editor/editor_page.dart';

import 'test_helpers.dart';

Future<void> _pumpEditor(
  WidgetTester tester,
  NovaRepository repository,
  Reminder? reminder,
  void Function()? onBack,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: Scaffold(
          body: SingleChildScrollView(
            child: EditorPage(reminder: reminder, onBack: onBack),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('guardar crea un recordatorio real y vuelve a la lista', (
    WidgetTester tester,
  ) async {
    final requests = <http.Request>[];
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        requests.add(request);
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(<String, dynamic>{
            ...body,
            'due_at': DateTime.utc(2026, 11, 30, 9).toIso8601String(),
            'status': 'pending',
            'origin': 'mobile',
            'version': 1,
          }, 201);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);
    var backs = 0;

    await _pumpEditor(tester, repository, null, () => backs++);
    await enterVisibleText(
      tester,
      find.byKey(const Key('reminder-content-field')),
      'Llamar al taller',
    );
    await tapVisible(tester, find.byKey(const Key('reminder-save')));

    final create = requests.singleWhere(
      (http.Request request) =>
          request.method == 'POST' && request.url.path.endsWith('/reminders'),
    );
    final body = jsonDecode(create.body) as Map<String, dynamic>;
    expect(body['content'], 'Llamar al taller');
    expect(body['id'], isNotEmpty);
    expect(body['origin'], 'mobile');
    expect(repository.reminders.single.content, 'Llamar al taller');
    expect(backs, 1);
  });

  testWidgets('guardar sin conexión encola la mutación en el outbox', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => throw http.ClientException('offline')),
      connectivity: FakeConnectivity(online: false),
    );
    addTearDown(repository.dispose);

    await _pumpEditor(tester, repository, null, null);
    await enterVisibleText(
      tester,
      find.byKey(const Key('reminder-content-field')),
      'Comprar leche',
    );
    await tapVisible(tester, find.byKey(const Key('reminder-save')));
    await tester.pumpAndSettle();

    expect(repository.outbox.count, 1);
    expect(repository.outbox.entries.first.operation.name, 'createReminder');
    expect(repository.outbox.entries.first.payload['content'], 'Comprar leche');
    expect(find.textContaining('Sin conexión'), findsWidgets);
  });

  testWidgets('eliminar un recordatorio existente envía DELETE y tombstone', (
    WidgetTester tester,
  ) async {
    final deletes = <http.Request>[];
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.method == 'DELETE') {
          deletes.add(request);
          return http.Response('', 204);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);
    final synced = NovaReminder(
      id: 'rem-1',
      content: 'Borrar esta tarea',
      dueAt: DateTime.utc(2026, 11, 30, 9),
      version: 1,
      status: NovaReminderStatus.pending,
      origin: NovaReminderOrigin.mobile,
    );
    repository.applyReminder(synced);

    await _pumpEditor(tester, repository, synced.toPresentation(), null);
    await tapVisible(tester, find.byKey(const Key('reminder-delete')));

    expect(deletes, hasLength(1));
    expect(deletes.single.url.path, '/api/v1/reminders/rem-1');
    expect(repository.hasReminder('rem-1'), isFalse);
  });
}
