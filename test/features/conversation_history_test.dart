import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/app.dart';
import 'package:nova_app/data/repository/nova_repository.dart';

import 'test_helpers.dart';

Map<String, dynamic> _turn({
  required String id,
  required DateTime createdAt,
  required String userText,
  required String responseText,
}) {
  return <String, dynamic>{
    'id': 1,
    'aggregate_type': 'turn',
    'aggregate_id': id,
    'payload': <String, dynamic>{
      'id': id,
      'user_text': userText,
      'intent': 'time_date',
      'response_text': responseText,
      'created_at': createdAt.toIso8601String(),
    },
  };
}

Future<NovaRepository> _repositoryWithTurns(
  List<Map<String, dynamic>> turns,
) async {
  final repository = await buildRepository(
    client: MockClient((request) async {
      if (request.url.path.endsWith('/sync')) {
        return jsonResponse(<String, dynamic>{
          'changes': turns,
          'next_cursor': 10,
        });
      }
      if (request.url.path.endsWith('/settings')) {
        return jsonResponse(<String, dynamic>{
          'assistant_name': 'Nova',
          'voice': 'es-ES-piper',
          'timezone': 'America/Mexico_City',
          'origin': 'mobile',
          'version': 1,
        });
      }
      return jsonResponse(<dynamic>[]);
    }),
  );
  await repository.syncChanges();
  return repository;
}

Future<void> _pumpHome(WidgetTester tester, NovaRepository repository) async {
  await tester.pumpWidget(NovaApp(repository: repository));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('el botón de Audio en directo abre el historial como chat', (
    WidgetTester tester,
  ) async {
    final repository = await _repositoryWithTurns(<Map<String, dynamic>>[
      _turn(
        id: 'turn-2',
        createdAt: DateTime.utc(2026, 11, 29, 10, 17),
        userText: '¿Y mañana?',
        responseText: 'Mañana a las siete.',
      ),
      _turn(
        id: 'turn-1',
        createdAt: DateTime.utc(2026, 11, 29, 10, 15),
        userText: '¿Qué hora es?',
        responseText: 'Son las diez.',
      ),
    ]);
    addTearDown(repository.dispose);

    await _pumpHome(tester, repository);
    expect(find.byKey(const Key('voice-history-button')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('voice-history-button')));

    expect(find.byKey(const Key('conversation-history-sheet')), findsOneWidget);
    expect(find.text('Historial de conversación'), findsOneWidget);
    expect(find.text('¿Qué hora es?'), findsOneWidget);
    expect(find.text('Son las diez.'), findsOneWidget);
    expect(find.text('¿Y mañana?'), findsOneWidget);
    expect(find.text('Mañana a las siete.'), findsOneWidget);

    final firstUser = tester
        .getTopLeft(find.byKey(const Key('conversation-user-turn-1')))
        .dy;
    final firstAnswer = tester
        .getTopLeft(find.byKey(const Key('conversation-assistant-turn-1')))
        .dy;
    final secondUser = tester
        .getTopLeft(find.byKey(const Key('conversation-user-turn-2')))
        .dy;
    final secondAnswer = tester
        .getTopLeft(find.byKey(const Key('conversation-assistant-turn-2')))
        .dy;
    expect(firstUser, lessThan(firstAnswer));
    expect(firstAnswer, lessThan(secondUser));
    expect(secondUser, lessThan(secondAnswer));
  });

  testWidgets('historial vacío muestra un estado claro', (
    WidgetTester tester,
  ) async {
    final repository = await _repositoryWithTurns(<Map<String, dynamic>>[]);
    addTearDown(repository.dispose);

    await _pumpHome(tester, repository);
    await tapVisible(tester, find.byKey(const Key('voice-history-button')));

    expect(find.byKey(const Key('conversation-history-empty')), findsOneWidget);
    expect(find.text('Aún no hay conversaciones'), findsOneWidget);
    expect(find.byKey(const Key('conversation-history-list')), findsNothing);
    expect(find.text('0 interacciones'), findsOneWidget);
  });

  testWidgets('la misma tarjeta abre el chat en escritorio', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repository = await _repositoryWithTurns(<Map<String, dynamic>>[
      _turn(
        id: 'turn-desktop',
        createdAt: DateTime.utc(2026, 11, 29, 11),
        userText: 'Pregunta de escritorio',
        responseText: 'Respuesta de escritorio',
      ),
    ]);
    addTearDown(repository.dispose);

    await _pumpHome(tester, repository);
    await tapVisible(tester, find.byKey(const Key('voice-history-button')));

    expect(find.byKey(const Key('conversation-history-sheet')), findsOneWidget);
    expect(find.text('Pregunta de escritorio'), findsOneWidget);
    expect(find.text('Respuesta de escritorio'), findsOneWidget);
  });
}
