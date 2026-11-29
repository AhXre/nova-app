import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/models/reminder.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/editor/editor_page.dart';
import 'package:nova_app/features/reminders/reminders_page.dart';

import 'test_helpers.dart';

Future<void> _pumpReminders(
  WidgetTester tester,
  NovaRepositoryHolder holder,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: holder.repository,
        child: Scaffold(
          body: SingleChildScrollView(
            child: RemindersPage(onEditReminder: (reminder) {
              holder.opened = reminder;
            }),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class NovaRepositoryHolder {
  NovaRepositoryHolder(this.repository);
  final NovaRepository repository;
  Reminder? opened;
}

void main() {
  testWidgets('filters the shared list and opens the tapped reminder in the editor', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);
    await seedDemoReminders(repository);
    final holder = NovaRepositoryHolder(repository);

    await _pumpReminders(tester, holder);

    expect(find.text('Todos (3)'), findsOneWidget);
    expect(find.text('Hoy (1)'), findsOneWidget);
    expect(find.text('Pendientes (2)'), findsOneWidget);
    expect(find.text('Llamar al dentista'), findsOneWidget);
    expect(find.text('Revisar backup de SQLite'), findsOneWidget);
    expect(find.text('Comprar sensores DHT22'), findsOneWidget);

    await tapVisible(tester, find.text('Hoy (1)'));
    expect(find.text('Revisar backup de SQLite'), findsOneWidget);
    expect(find.text('Llamar al dentista'), findsNothing);
    expect(find.text('Comprar sensores DHT22'), findsNothing);

    await tapVisible(
      tester,
      find.byKey(const Key('reminder-card-Revisar backup de SQLite')),
    );
    expect(holder.opened?.title, 'Revisar backup de SQLite');
    expect(holder.opened?.when, 'Hoy, 19:30');

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: EditorPage(reminder: holder.opened),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar recordatorio'), findsOneWidget);
    expect(find.text('Revisar backup de SQLite'), findsOneWidget);
    expect(find.text('Hoy'), findsWidgets);
    expect(find.text('19:30'), findsOneWidget);
  });

  testWidgets('Nuevo recordatorio opens the editor in creation mode', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);
    await seedDemoReminders(repository);
    final holder = NovaRepositoryHolder(repository);

    await _pumpReminders(tester, holder);
    await tapVisible(tester, find.text('Nuevo recordatorio'));

    expect(holder.opened, isNull);
  });
}
