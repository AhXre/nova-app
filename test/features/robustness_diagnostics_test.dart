import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/export/local_export.dart';
import 'package:nova_app/data/models/log_entry.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/diagnostics/diagnostics_page.dart';

import 'test_helpers.dart';

class _RecordingExporter implements NovaLocalFileExporter {
  String? content;

  @override
  Future<String> writeText(String fileName, String content) async {
    this.content = content;
    return '/tmp/nova-tests/$fileName';
  }
}

void main() {
  testWidgets('diagnóstico muestra health, last_state y last_seen_at sin reinicios', (
    WidgetTester tester,
  ) async {
    final tokens = InMemoryTokenStore();
    await tokens.saveUserTokens(access: 'user-token', refresh: 'user-refresh');
    await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
    final seenAt = DateTime.utc(2026, 11, 29, 12).toIso8601String();
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/health') {
          return jsonResponse(<String, dynamic>{'status': 'ok'});
        }
        if (request.url.path.endsWith('/devices')) {
          return jsonResponse(<dynamic>[
            <String, dynamic>{
              'id': 'dev-1',
              'name': 'Nova Sala',
              'last_state': 'ERROR',
              'last_seen_at': seenAt,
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

    await repository.checkHealth();
    await repository.loadDevices();
    await repository.syncChanges();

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

    expect(find.text('Salud'), findsWidgets);
    expect(find.text('Saludable'), findsOneWidget);
    expect(find.text('Último estado'), findsOneWidget);
    expect(find.text('ERROR'), findsOneWidget);
    expect(find.text('Última conexión'), findsOneWidget);
    expect(find.text('Errores'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(const Key('diagnostics-download-report')),
    );

    final raw = exporter.content;
    expect(raw, isNotNull);
    final report = jsonDecode(raw!) as Map<String, dynamic>;
    expect(report['health'], 'healthy');
    expect(report['health_probe'], isA<Map<String, dynamic>>());
    expect(report['health_probe']['attempts'], 1);
    expect(report['last_state'], 'ERROR');
    expect(report['last_seen_at'], isNotNull);
    expect(
      report.keys.where(
        (String key) =>
            RegExp(r'restart|reinicio', caseSensitive: false).hasMatch(key),
      ),
      isEmpty,
      reason: 'no existe un canal de reinicios en WSS/REST',
    );
    expect(
      RegExp(r'restart|reinicio', caseSensitive: false).hasMatch(raw),
      isFalse,
    );
  });

  test('las categorías error y health tienen filtro propio', () {
    final health = LogEntry(
      time: '12:00:00',
      badge: 'HEALTH',
      message: 'GET /health',
      categories: const <LogCategory>{LogCategory.health},
    );
    final error = LogEntry(
      time: '12:00:01',
      badge: 'ERROR',
      message: 'device.state=ERROR',
      categories: const <LogCategory>{LogCategory.error},
    );

    expect(health.matches(0), isTrue);
    expect(health.matches(5), isTrue);
    expect(health.matches(4), isFalse);
    expect(error.matches(4), isTrue);
    expect(error.matches(5), isFalse);
    expect(error.matches(3), isFalse);
  });

  test('el registro en memoria conserva el tope de 60 entradas con salud y error', () async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/health') {
          return jsonResponse(<String, dynamic>{'status': 'down'}, 503);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    await repository.checkHealth();
    for (var index = 0; index < 59; index++) {
      repository.handleRemoteEvent(
        NovaEvent('settings.updated', <String, dynamic>{
          'assistant_name': 'Nova',
          'version': index + 1,
        }),
      );
    }

    expect(repository.recentEvents, hasLength(60));
    expect(
      repository.recentEvents.any(
        (LogEntry entry) => entry.categories.contains(LogCategory.health),
      ),
      isTrue,
    );
    expect(
      repository.recentEvents.any(
        (LogEntry entry) => entry.categories.contains(LogCategory.error),
      ),
      isTrue,
      reason: 'la transición degradada también se registra como error',
    );

    repository.handleRemoteEvent(
      NovaEvent('settings.updated', <String, dynamic>{
        'assistant_name': 'Nova',
        'version': 100,
      }),
    );
    expect(repository.recentEvents, hasLength(60));
    expect(repository.recentEvents.first.message, 'settings.updated');
    expect(repository.healthStatus, NovaHealthStatus.degraded);
  });
}
