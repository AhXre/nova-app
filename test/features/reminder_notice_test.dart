import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/app.dart';
import 'package:nova_app/data/network/nova_event_client.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('reminder.fired muestra aviso local y la campana abre recordatorios', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);
    await seedDemoReminders(repository);

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder-fired-notice')), findsNothing);

    repository.handleRemoteEvent(
      NovaEvent('reminder.fired', <String, dynamic>{
        'reminder_id': 'rem-backup',
        'fire_id': 'fire-1',
        'due_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('reminder-fired-notice')), findsOneWidget);
    expect(find.textContaining('Recordatorio disparado'), findsOneWidget);
    expect(repository.fireEvents.single.fireId, 'fire-1');

    final bell = find.bySemanticsLabel(RegExp(r'Abrir recordatorios.*'));
    expect(bell, findsOneWidget);
    await tapVisible(tester, bell);

    expect(find.text('Calendario'), findsOneWidget);
    expect(find.byKey(const Key('reminders-list')), findsOneWidget);
    expect(bell, findsNothing);
  });

  testWidgets('la campana muestra el número real de recordatorios pendientes', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp(r'^Abrir recordatorios \(0 pendientes\)')),
      findsOneWidget,
    );

    await seedDemoReminders(repository);
    expect(repository.pendingReminderCount, 2);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp(r'^Abrir recordatorios \(2 pendientes\)')),
      findsOneWidget,
    );
  });

  testWidgets('un mismo fire_id solo muestra un aviso local', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);
    await seedDemoReminders(repository);

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    for (var index = 0; index < 2; index++) {
      repository.handleRemoteEvent(
        NovaEvent('reminder.fired', <String, dynamic>{
          'reminder_id': 'rem-backup',
          'fire_id': 'fire-1',
        }),
      );
      await tester.pump();
      await tester.pumpAndSettle();
    }

    expect(repository.fireEvents, hasLength(1));
    expect(find.byKey(const Key('reminder-fired-notice')), findsOneWidget);
  });
}
