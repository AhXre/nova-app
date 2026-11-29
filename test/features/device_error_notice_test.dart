import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/core/widgets/nova_offline_banner.dart';
import 'package:nova_app/data/models/log_entry.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/home/widgets/device_status_card.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('device.state=ERROR muestra un aviso persistente sin inventar reinicios', (
    WidgetTester tester,
  ) async {
    var state = 'ESPERA';
    final seenAt = DateTime.utc(2026, 11, 29, 12, 30).toIso8601String();
    final mutations = <http.Request>[];
    final tokens = InMemoryTokenStore();
    await tokens.saveUserTokens(access: 'user-token', refresh: 'user-refresh');
    await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
    final repository = await buildRepository(
      client: MockClient((http.Request request) async {
        if (request.method == 'PATCH' || request.method == 'POST') {
          mutations.add(request);
        }
        if (request.url.path.endsWith('/devices')) {
          return jsonResponse(<dynamic>[
            <String, dynamic>{
              'id': 'dev-1',
              'name': 'Nova Sala',
              'last_state': state,
              'last_seen_at': seenAt,
            },
          ]);
        }
        return jsonResponse(<dynamic>[]);
      }),
      tokens: tokens,
    );
    addTearDown(repository.dispose);
    await repository.loadDevices();

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: const Scaffold(
            body: Column(
              children: <Widget>[
                NovaOfflineBanner(),
                DeviceStatusCard(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-error-notice')), findsNothing);
    expect(find.byKey(const Key('device-error-inline')), findsNothing);

    // Real WSS payload: DeviceStateChanged carries `state`, never `new_state`.
    repository.handleRemoteEvent(
      NovaEvent('device.state', <String, dynamic>{
        'device_id': 'dev-1',
        'user_id': 'user-1',
        'state': 'ERROR',
      }),
    );
    await tester.pump();

    expect(repository.lastState, 'ERROR');
    expect(find.byKey(const Key('device-error-notice')), findsOneWidget);
    expect(find.byKey(const Key('device-error-inline')), findsOneWidget);
    final banner = find.byKey(const Key('device-error-notice'));
    final noticeText = tester
        .widgetList<Text>(find.descendant(of: banner, matching: find.byType(Text)))
        .map((Text text) => text.data ?? '')
        .join(' ');
    expect(noticeText, contains('ERROR'));
    expect(noticeText, contains('2026-11-29'));
    expect(noticeText, isNot(matches(RegExp(r'restart|reinicio', caseSensitive: false))));
    expect(
      repository.recentEvents.where(
        (LogEntry entry) => entry.categories.contains(LogCategory.error),
      ),
      isNotEmpty,
      reason: 'la transición a ERROR se registra como error local',
    );
    expect(mutations, isEmpty, reason: 'la app solo muestra el estado, no lo publica');

    repository.handleRemoteEvent(
      NovaEvent('device.state', <String, dynamic>{
        'device_id': 'dev-1',
        'user_id': 'user-1',
        'state': 'ESPERA',
      }),
    );
    await tester.pump();
    expect(find.byKey(const Key('device-error-notice')), findsNothing);
    expect(find.byKey(const Key('device-error-inline')), findsNothing);
  });
}
