import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/export/local_export.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/home/widgets/conversation_history_sheet.dart';

import 'test_helpers.dart';

class _RecordingExporter implements NovaLocalFileExporter {
  final Map<String, String> writes = <String, String>{};

  @override
  Future<String> writeText(String fileName, String content) async {
    writes[fileName] = content;
    return '/tmp/nova-tests/$fileName';
  }
}

Map<String, dynamic> _turn(String id, String user, String answer) {
  return <String, dynamic>{
    'id': 1,
    'aggregate_type': 'turn',
    'aggregate_id': id,
    'payload': <String, dynamic>{
      'id': id,
      'user_text': user,
      'intent': 'time_date',
      'response_text': answer,
      'created_at': DateTime.utc(2026, 11, 29, 10, 15).toIso8601String(),
    },
  };
}

Future<void> _pumpSheet(
  WidgetTester tester,
  NovaRepository repository,
  NovaLocalFileExporter exporter,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: Scaffold(
          body: ConversationHistorySheet(exporter: exporter),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la búsqueda filtra por pregunta/respuesta y exporta solo synced turns', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/sync')) {
          return jsonResponse(<String, dynamic>{
            'changes': <dynamic>[
              _turn('turn-1', '¿Qué hora es?', 'Son las diez.'),
              _turn('turn-2', '¿Y mañana?', 'Mañana a las siete.'),
            ],
            'next_cursor': 9,
          });
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);
    await repository.syncChanges();

    final exporter = _RecordingExporter();
    await _pumpSheet(tester, repository, exporter);

    await tapVisible(tester, find.byKey(const Key('history-export-csv')));
    final all = exporter.writes['nova_historial.csv']!;
    final rows = all.trim().split('\n');
    expect(rows.first, 'created_at,user_text,intent,response_text');
    expect(rows, hasLength(3));

    await enterVisibleText(
      tester,
      find.byKey(const Key('history-search')),
      'mañana',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('conversation-turn-turn-1')), findsNothing);
    expect(find.byKey(const Key('conversation-turn-turn-2')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('history-export-csv')));
    final filtered = exporter.writes['nova_historial.csv']!;
    expect(filtered.trim().split('\n'), hasLength(2));
    expect(filtered, contains('¿Y mañana?'));
    expect(filtered, isNot(contains('¿Qué hora es?')));
  });

  testWidgets('historial vacío no crea ningún fichero', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);
    final exporter = _RecordingExporter();
    await _pumpSheet(tester, repository, exporter);

    expect(find.byKey(const Key('conversation-history-empty')), findsOneWidget);
    final button = tester.widget<IconButton>(
      find.byKey(const Key('history-export-csv')),
    );
    expect(button.onPressed, isNull);
    expect(exporter.writes, isEmpty);
  });

  testWidgets('CSV exporta como máximo 200 interacciones', (
    WidgetTester tester,
  ) async {
    final changes = <Map<String, dynamic>>[
      for (var index = 0; index < 205; index++)
        _turn(
          'turn-${index.toString().padLeft(3, '0')}',
          'Pregunta $index',
          'Respuesta $index',
        ),
    ];
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/sync')) {
          return jsonResponse(<String, dynamic>{
            'changes': changes,
            'next_cursor': 300,
          });
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);
    await repository.syncChanges();
    expect(repository.turns, hasLength(200));

    final exporter = _RecordingExporter();
    await _pumpSheet(tester, repository, exporter);
    await tapVisible(tester, find.byKey(const Key('history-export-csv')));

    expect(exporter.writes['nova_historial.csv']!.trim().split('\n'), hasLength(201));
  });
}
