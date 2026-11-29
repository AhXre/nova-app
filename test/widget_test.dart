import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nova_app/app.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/outbox/nova_outbox.dart';

import 'features/test_helpers.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  final repository = await buildRepository(
    client: MockClient((_) async => jsonResponse(<dynamic>[])),
    signIn: false,
  );
  addTearDown(repository.dispose);
  await seedDemoReminders(repository);
  await tester.pumpWidget(NovaApp(repository: repository));
  await tester.pumpAndSettle();
}

Future<NovaTokenStore> _pairedTokens() async {
  final tokens = InMemoryTokenStore();
  await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
  return tokens;
}

void main() {
  testWidgets('four destinations and sub-pages return to their origin', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);

    for (final label in <String>[
      'Inicio',
      'Recordatorios',
      'Dispositivos',
      'Ajustes',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'missing tab $label');
    }
    expect(find.text('Vincular'), findsNothing);
    expect(find.text('Editor'), findsNothing);
    expect(find.text('Diagnóstico'), findsNothing);
    expect(find.text('Vincular dispositivo'), findsOneWidget);

    // Profile avatar opens the shared account modal.
    await tapVisible(tester, find.byKey(const Key('profile-button')));
    expect(find.byKey(const Key('account-sheet')), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Cerrar cuenta'));
    expect(find.byKey(const Key('account-sheet')), findsNothing);

    // Unauthenticated Home pairing redirects to the shared account modal.
    await tapVisible(tester, find.byKey(const Key('sync-prompt-pair')));
    expect(find.byKey(const Key('account-sheet')), findsOneWidget);
    expect(find.bySemanticsLabel('Volver a inicio'), findsNothing);
    await tapVisible(tester, find.bySemanticsLabel('Cerrar cuenta'));
    expect(find.byKey(const Key('sync-prompt-card')), findsOneWidget);

    // Devices -> account modal -> Devices (no pairing there).
    await tapVisible(tester, find.text('Dispositivos'));
    expect(find.byKey(const Key('devices-login-card')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('devices-login-button')));
    expect(find.byKey(const Key('account-sheet')), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Cerrar cuenta'));
    expect(find.byKey(const Key('devices-login-card')), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsNothing);

    // Settings -> account modal -> Settings.
    await tapVisible(tester, find.text('Ajustes'));
    await tapVisible(tester, find.byKey(const Key('settings-account-entry')));
    expect(find.byKey(const Key('account-sheet')), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Cerrar cuenta'));
    expect(find.text('Ajustes de Nova'), findsOneWidget);

    // Settings -> diagnostics -> Settings.
    await tapVisible(
      tester,
      find.byKey(const Key('settings-diagnostics-entry')),
    );
    expect(find.text('Diagnóstico y Sincronización'), findsOneWidget);
    expect(find.bySemanticsLabel('Volver a ajustes'), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Volver a ajustes'));
    expect(find.text('Ajustes de Nova'), findsOneWidget);

    // Reminder list -> editor -> list.
    await tapVisible(tester, find.text('Recordatorios'));
    await tapVisible(
      tester,
      find.byKey(const Key('reminder-card-Llamar al dentista')),
    );
    expect(find.text('Editar recordatorio'), findsOneWidget);
    expect(find.text('Llamar al dentista'), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Volver a lista'));
    expect(find.byKey(const Key('reminders-list')), findsOneWidget);
  });

  testWidgets('authenticated Home opens pairing from the single prompt', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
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
    addTearDown(repository.dispose);
    await repository.restore();

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Vincular dispositivo'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('sync-prompt-pair')));
    expect(find.bySemanticsLabel('Volver a inicio'), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Volver a inicio'));
    expect(find.byKey(const Key('sync-prompt-card')), findsOneWidget);
  });

  testWidgets('pending changes on Home open Diagnostics', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/devices')) {
          return jsonResponse(<dynamic>[
            <String, dynamic>{
              'id': 'dev-1',
              'name': 'Nova Sala',
              'last_state': 'ESPERA',
            },
          ]);
        }
        return jsonResponse(<dynamic>[]);
      }),
      connectivity: FakeConnectivity(online: false),
      tokens: await _pairedTokens(),
    );
    addTearDown(repository.dispose);
    repository.outbox.enqueue(
      NovaOutboxOperation.saveSettings,
      <String, dynamic>{'assistant_name': 'Nova'},
    );

    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Cambios pendientes de sincronizar'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('sync-prompt-diagnostics')));
    expect(find.text('Diagnóstico y Sincronización'), findsOneWidget);
    expect(find.bySemanticsLabel('Volver a inicio'), findsOneWidget);
  });

  testWidgets('renders mobile bottom navigation at 390dp', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await _pumpApp(tester);

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Recordatorios'), findsOneWidget);
    expect(find.text('Dispositivos'), findsOneWidget);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Diagnóstico'), findsNothing);

    await tapVisible(tester, find.text('Dispositivos'));
    await tapVisible(tester, find.byKey(const Key('devices-login-button')));
    expect(find.byKey(const Key('account-sheet')), findsOneWidget);
    await tapVisible(tester, find.bySemanticsLabel('Cerrar cuenta'));
    expect(find.byKey(const Key('devices-login-card')), findsOneWidget);
  });
}
