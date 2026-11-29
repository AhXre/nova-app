import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/core/widgets/nova_offline_banner.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';

import 'test_helpers.dart';

Widget _banner(NovaRepository repository) => MaterialApp(
  home: NovaRepositoryScope(
    repository: repository,
    child: const Scaffold(body: NovaOfflineBanner()),
  ),
);

void main() {
  testWidgets('la sonda degradada muestra el banner y se retira al recuperarse', (
    WidgetTester tester,
  ) async {
    var healthy = false;
    var healthCalls = 0;
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/health') {
          healthCalls++;
          return jsonResponse(<String, dynamic>{
            'status': healthy ? 'ok' : 'degraded',
          }, healthy ? 200 : 503);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);

    final failed = await repository.checkHealth();
    expect(failed.healthy, isFalse);
    expect(failed.attempts, 2);
    expect(repository.healthStatus, NovaHealthStatus.degraded);
    expect(repository.isDegraded, isTrue);

    await tester.pumpWidget(_banner(repository));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('degraded-banner')), findsOneWidget);
    expect(find.text(NovaOfflineBanner.degradedMessage), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsNothing);
    expect(find.byKey(const Key('device-error-notice')), findsNothing);

    healthy = true;
    final recovered = await repository.checkHealth();
    expect(recovered.healthy, isTrue);
    expect(healthCalls, 3, reason: 'dos intentos fallidos y un acierto');
    await tester.pump();
    expect(repository.healthStatus, NovaHealthStatus.healthy);
    expect(find.byKey(const Key('degraded-banner')), findsNothing);
    expect(find.text(NovaOfflineBanner.degradedMessage), findsNothing);
  });

  testWidgets('sin conectividad no se consulta /health y manda el banner offline', (
    WidgetTester tester,
  ) async {
    var healthCalls = 0;
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/health') healthCalls++;
        return jsonResponse(<dynamic>[]);
      }),
      connectivity: FakeConnectivity(online: false),
    );
    addTearDown(repository.dispose);

    final probe = await repository.checkHealth();
    expect(probe.attempts, 0);
    expect(healthCalls, 0);
    expect(repository.healthStatus, NovaHealthStatus.degraded);

    await tester.pumpWidget(_banner(repository));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.byKey(const Key('degraded-banner')), findsNothing);
    expect(find.text(NovaOfflineBanner.degradedMessage), findsOneWidget);
  });

  testWidgets('al volver la red se vuelve a sondear y el aviso desaparece', (
    WidgetTester tester,
  ) async {
    final connectivity = FakeConnectivity(online: false);
    var healthy = false;
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/health') {
          return jsonResponse(<String, dynamic>{
            'status': healthy ? 'ok' : 'down',
          }, healthy ? 200 : 503);
        }
        return jsonResponse(<dynamic>[]);
      }),
      connectivity: connectivity,
    );
    addTearDown(repository.dispose);
    await repository.checkHealth();

    await tester.pumpWidget(_banner(repository));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);

    healthy = true;
    connectivity.setOnline(true);
    await tester.pumpAndSettle();

    expect(repository.isOnline, isTrue);
    expect(repository.healthStatus, NovaHealthStatus.healthy);
    expect(find.byKey(const Key('offline-banner')), findsNothing);
    expect(find.byKey(const Key('degraded-banner')), findsNothing);
  });
}
