import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/config/nova_api_config.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/pairing/pairing_page.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('vinculación sin conexión se encola y se reintenta al reconectar', (
    WidgetTester tester,
  ) async {
    var online = false;
    var pairCalls = 0;
    final connectivity = FakeConnectivity(online: online);
    final client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/auth/pair')) {
        pairCalls++;
        if (!online) throw http.ClientException('offline');
        return jsonResponse(<String, dynamic>{
          'access_token': 'device-token',
          'refresh_token': 'device-refresh',
          'device_id': 'dev-1',
        });
      }
      if (request.url.path.endsWith('/devices')) {
        return jsonResponse(<dynamic>[]);
      }
      return jsonResponse(<String, dynamic>{});
    });
    final repository = await buildRepository(
      client: client,
      connectivity: connectivity,
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: const Scaffold(
            body: SingleChildScrollView(child: PairingPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapVisible(tester, find.text('Introducir código manual'));
    await enterVisibleText(
      tester,
      find.byKey(const Key('pairing-code-field')),
      '123456',
    );
    // Offline confirmation is blocked in the UI; the repository still owns
    // the outbox replay contract, so drive that contract directly here.
    await repository.pair(
      code: '123456',
      name: 'Nova Sala',
      appVersion: NovaAppInfo.appVersion,
    );
    await tester.pumpAndSettle();

    expect(repository.pairingStatus, PairingStatus.offlinePending);
    expect(repository.outbox.count, 1);
    expect(repository.outbox.entries.first.payload['code'], '123456');
    expect(find.textContaining('Sin conexión'), findsWidgets);
    expect(find.text('Reintentar ahora'), findsOneWidget);

    online = true;
    connectivity.setOnline(true);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(pairCalls, 2);
    expect(repository.outbox.isEmpty, isTrue);
    expect(repository.pairingStatus, PairingStatus.success);
    expect(repository.isDevicePaired, isTrue);
    expect(repository.deviceId, 'dev-1');
  });
}
