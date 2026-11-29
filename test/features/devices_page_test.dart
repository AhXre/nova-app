import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/devices/devices_page.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('device.updated y device.state refrescan la lista en vivo', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/devices')) {
          return jsonResponse(<dynamic>[
            <String, dynamic>{
              'id': 'dev-1',
              'name': 'Nova Sala',
              'app_version': '1.0.0',
              'last_state': 'ESPERA',
              'last_seen_at': DateTime.now().toIso8601String(),
              'paired_at': DateTime.now().toIso8601String(),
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
      }),
    );
    addTearDown(repository.dispose);
    await repository.restore();

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: DevicesPage(onOpenAccount: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nova Sala'), findsOneWidget);
    expect(find.text('Espera'), findsOneWidget);
    expect(find.text('Vincular dispositivo'), findsNothing);

    // Actual WS payload: DeviceUpdated = {device_id, user_id, name}.
    repository.events.emit(
      NovaEvent('device.updated', <String, dynamic>{
        'device_id': 'dev-1',
        'user_id': 'user-1',
        'name': 'Nova Cocina',
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nova Sala'), findsNothing);
    expect(find.text('Nova Cocina'), findsOneWidget);

    // Actual WS payload: DeviceStateChanged = {device_id, user_id, state}.
    repository.events.emit(
      NovaEvent('device.state', <String, dynamic>{
        'device_id': 'dev-1',
        'user_id': 'user-1',
        'state': 'RESPUESTA',
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Respuesta'), findsOneWidget);
    expect(repository.deviceById('dev-1')?.name, 'Nova Cocina');
    expect(repository.deviceById('dev-1')?.lastState, 'RESPUESTA');
    expect(
      repository.deviceById('dev-1')?.lastSeenAt,
      isNotNull,
      reason:
          'last_seen_at must remain the server value, not a local timestamp',
    );
  });

  testWidgets('sin sesión Devices solo redirige al modal de cuenta', (
    WidgetTester tester,
  ) async {
    var accountOpened = 0;
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<dynamic>[])),
      signIn: false,
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(
              child: DevicesPage(onOpenAccount: () => accountOpened++),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Inicia sesión para ver tus dispositivos'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('devices-login-button')), findsOneWidget);
    expect(find.text('Vincular dispositivo'), findsNothing);
    expect(find.text('VINCULADOS A MI CUENTA'), findsNothing);

    await tapVisible(tester, find.byKey(const Key('devices-login-button')));
    expect(accountOpened, 1);
  });
}
