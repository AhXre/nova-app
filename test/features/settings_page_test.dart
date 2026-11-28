import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/settings/settings_page.dart';

import 'test_helpers.dart';

Map<String, dynamic> _settingsJson() => <String, dynamic>{
      'assistant_name': 'Nova',
      'voice': 'es-ES-piper',
      'timezone': 'America/Mexico_City',
      'origin': 'device',
      'version': 3,
    };

void main() {
  testWidgets('zona horaria IANA inválida no llega al PUT', (
    WidgetTester tester,
  ) async {
    var putCalls = 0;
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.method == 'PUT' && request.url.path.endsWith('/settings')) {
          putCalls++;
        }
        if (request.method == 'GET' && request.url.path.endsWith('/settings')) {
          return jsonResponse(_settingsJson());
        }
        return jsonResponse(<String, dynamic>{});
      }),
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: const Scaffold(
            body: SingleChildScrollView(child: SettingsPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings-name-field')), findsNothing);

    await enterVisibleText(
      tester,
      find.byKey(const Key('settings-timezone-field')),
      'Mars/Olympus',
    );
    await tapVisible(tester, find.byKey(const Key('settings-save')));

    expect(putCalls, 0);
    expect(find.byKey(const Key('settings-message')), findsOneWidget);
    expect(
      find.textContaining('La zona horaria no es válida'),
      findsOneWidget,
    );
    expect(repository.settingsMessage, contains('zona horaria no es válida'));
  });

  testWidgets('guarda ajustes con origin móvil, If-Match y horario nocturno', (
    WidgetTester tester,
  ) async {
    String? capturedIfMatch;
    Map<String, dynamic>? capturedBody;
    var diagnosticsOpened = 0;
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.method == 'GET' && request.url.path.endsWith('/settings')) {
          return jsonResponse(_settingsJson());
        }
        if (request.method == 'PUT' && request.url.path.endsWith('/settings')) {
          capturedIfMatch = request.headers['If-Match'];
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(<String, dynamic>{
            ..._settingsJson(),
            'version': 4,
            'origin': 'mobile',
          });
        }
        return jsonResponse(<String, dynamic>{});
      }),
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: SettingsPage(
                onOpenDiagnostics: () => diagnosticsOpened++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings-name-field')), findsNothing);

    await tapVisible(tester, find.byKey(const Key('settings-quiet-switch')));
    await enterVisibleText(
      tester,
      find.byKey(const Key('settings-quiet-start')),
      '22:30',
    );
    await enterVisibleText(
      tester,
      find.byKey(const Key('settings-quiet-end')),
      '06:45',
    );
    await tapVisible(tester, find.byKey(const Key('settings-save')));

    expect(capturedIfMatch, '3');
    expect(capturedBody, isNotNull);
    final body = capturedBody!;
    expect(body['assistant_name'], 'Nova');
    expect(body['origin'], 'mobile');
    expect(body['timezone'], 'America/Mexico_City');
    expect(body['quiet_hours'], <String, dynamic>{
      'start': '22:30',
      'end': '06:45',
    });
    expect(repository.settingsMessage, isNull);
    expect(repository.settings?.version, 4);

    await tapVisible(
      tester,
      find.byKey(const Key('settings-diagnostics-entry')),
    );
    expect(diagnosticsOpened, 1);
  });
}
