import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/config/nova_api_config.dart';
import 'package:nova_app/data/export/local_export.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/diagnostics/diagnostics_page.dart';

import 'test_helpers.dart';

class _RecordingExporter implements NovaLocalFileExporter {
  final Map<String, String> writes = <String, String>{};

  @override
  Future<String> writeText(String fileName, String content) async {
    writes[fileName] = content;
    return '/tmp/nova-tests/$fileName';
  }
}

void main() {
  testWidgets('diagnóstico muestra datos reales y exporta un informe válido', (
    WidgetTester tester,
  ) async {
    final tokens = InMemoryTokenStore();
    await tokens.saveUserTokens(access: 'user-token', refresh: 'user-refresh');
    await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/devices')) {
          return jsonResponse(<dynamic>[
            <String, dynamic>{
              'id': 'dev-1',
              'name': 'Nova Sala',
              'app_version': '1.4.2',
              'last_state': 'ESCUCHA',
              'last_seen_at': DateTime.utc(2026, 11, 29, 12).toIso8601String(),
            },
          ]);
        }
        if (request.url.path.endsWith('/sync')) {
          return jsonResponse(<String, dynamic>{
            'changes': <dynamic>[],
            'next_cursor': 7,
          });
        }
        return jsonResponse(<dynamic>[]);
      }),
      tokens: tokens,
    );
    addTearDown(repository.dispose);
    await repository.restore();
    await repository.syncChanges();
    repository.handleRemoteEvent(
      NovaEvent('reminder.fired', <String, dynamic>{
        'reminder_id': 'rem-1',
        'fire_id': 'fire-9',
      }),
    );

    final exporter = _RecordingExporter();
    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: DiagnosticsPage(exporter: exporter),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nova Sala'), findsOneWidget);
    expect(find.textContaining('ESCUCHA'), findsWidgets);
    expect(find.text('Cursor sync: #7'), findsOneWidget);
    expect(find.textContaining('Sin proveedor nativo'), findsWidgets);
    expect(find.textContaining('/sync?since=0'), findsOneWidget);
    expect(find.text('Vista previa — no cambia el estado del dispositivo'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(const Key('diagnostics-download-report')),
    );

    final raw = exporter.writes['nova-diagnostico.json'];
    expect(raw, isNotNull);
    final report = jsonDecode(raw!) as Map<String, dynamic>;
    expect(report['app_version'], NovaAppInfo.appVersion);
    expect(report['device_id'], 'dev-1');
    expect(report['app_state'], 'ESCUCHA');
    expect(report['last_seen_at'], isNotNull);
    expect(report['sync_cursor'], '7');
    expect(report['push_token_status'], contains('Sin proveedor nativo'));
    expect(report['recent_events'], isNotEmpty);
  });
}
