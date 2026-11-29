import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/reminders/reminders_page.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('el calendario vive dentro de Recordatorios y filtra por día', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);
    await seedDemoReminders(repository);
    final now = DateTime.now();

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: RemindersPage(onEditReminder: (_) {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Calendario'), findsOneWidget);
    expect(
      find.byKey(Key('calendar-day-${now.year}-${now.month}-${now.day}')),
      findsOneWidget,
    );
    expect(find.text('Revisar backup de SQLite'), findsOneWidget);
    expect(find.text('Llamar al dentista'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(Key('calendar-day-${now.year}-${now.month}-${now.day}')),
    );
    expect(find.text('Revisar backup de SQLite'), findsOneWidget);
    expect(find.text('Llamar al dentista'), findsNothing);
    expect(find.textContaining('Día seleccionado'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('calendar-clear')));
    expect(find.text('Llamar al dentista'), findsOneWidget);
  });
}
