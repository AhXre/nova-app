import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/app.dart';
import 'package:nova_app/core/widgets/nova_button.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/devices/devices_page.dart';
import 'package:nova_app/features/settings/settings_page.dart';

import 'test_helpers.dart';

bool _buttonEnabled(WidgetTester tester, String label) {
  final finder = find.byWidgetPredicate(
    (Widget widget) => widget is NovaButton && widget.label == label,
  );
  expect(finder, findsOneWidget, reason: 'no button labelled $label');
  return tester.widget<NovaButton>(finder).onPressed != null;
}

Future<NovaRepository> _offlineRepository(
  MockClient client, {
  bool signIn = true,
}) async {
  final repository = await buildRepository(
    client: client,
    connectivity: FakeConnectivity(online: false),
    signIn: signIn,
  );
  await repository.restore();
  expect(repository.isOnline, isFalse);
  return repository;
}

void main() {
  testWidgets('offline banner is global and network actions are blocked', (
    WidgetTester tester,
  ) async {
    final repository = await _offlineRepository(
      MockClient((_) async => jsonResponse(<dynamic>[])),
      signIn: false,
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.text('Sin conexión'), findsWidgets);

    await tapVisible(tester, find.text('Dispositivos'));
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const Key('devices-pair-button')).first,
    );

    // QR capture and manual entry remain local; sending and login need network.
    expect(_buttonEnabled(tester, 'Escanear QR'), isTrue);
    expect(_buttonEnabled(tester, 'Introducir código manual'), isTrue);
    expect(_buttonEnabled(tester, 'Iniciar sesión'), isFalse);
    expect(_buttonEnabled(tester, 'Emparejar y autorizar'), isFalse);
    expect(find.textContaining('Requiere conexión'), findsWidgets);
  });

  testWidgets('diagnostics sync and report actions are blocked offline', (
    WidgetTester tester,
  ) async {
    final repository = await _offlineRepository(
      MockClient((_) async => jsonResponse(<dynamic>[])),
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Ajustes'));
    await tapVisible(
      tester,
      find.byKey(const Key('settings-diagnostics-entry')),
    );

    expect(_buttonEnabled(tester, 'Forzar sincronización inmediata'), isFalse);
    expect(_buttonEnabled(tester, 'Descargar informe (.json)'), isFalse);
    expect(find.text('Requiere conexión'), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
  });

  testWidgets('settings save and device mutations stay enabled offline', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/devices')) {
        return jsonResponse(<dynamic>[
          <String, dynamic>{
            'id': 'dev-1',
            'name': 'Nova Sala',
            'app_version': '1.0.0',
            'last_state': 'ESPERA',
            'last_seen_at': DateTime.now().toIso8601String(),
          },
        ]);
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
    });
    final repository = await _offlineRepository(client);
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
    expect(_buttonEnabled(tester, 'Guardar ajustes'), isTrue);

    await repository.loadDevices();
    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: DevicesPage(onOpenPairing: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_buttonEnabled(tester, 'Renombrar'), isTrue);
    expect(_buttonEnabled(tester, 'Desvincular'), isTrue);
  });
}
