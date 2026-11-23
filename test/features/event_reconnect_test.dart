import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_connectivity.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/outbox/nova_outbox.dart';
import 'package:nova_app/data/repository/nova_repository.dart';

import 'test_helpers.dart';

class FakeWebSocketConnection implements NovaWebSocketConnection {
  FakeWebSocketConnection(this.protocols);

  final List<String> protocols;
  final StreamController<dynamic> _controller = StreamController<dynamic>();
  int? _closeCode;

  @override
  Stream<dynamic> get stream => _controller.stream;

  @override
  int? get closeCode => _closeCode;

  @override
  Future<void> close([int? code, String? reason]) async {
    _closeCode = code;
    if (!_controller.isClosed) await _controller.close();
  }

  void closeFromServer({int? code}) {
    _closeCode = code;
    if (!_controller.isClosed) _controller.close();
  }
}

Future<void> _waitUntil(bool Function() predicate) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Condition not met before timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  test('Caída del socket: reconecta renovando el token antes de conectar', () async {
    final connections = <FakeWebSocketConnection>[];
    var refreshCalls = 0;

    final client = NovaEventClient(
      url: 'ws://nova.test/ws/v1/events',
      channelFactory: (Uri url, List<String> protocols) {
        final connection = FakeWebSocketConnection(List<String>.of(protocols));
        connections.add(connection);
        return connection;
      },
      deviceTokenProvider: () async {
        refreshCalls++;
        return refreshCalls == 1 ? 'token-1' : 'token-2';
      },
      initialBackoff: const Duration(milliseconds: 1),
      maxBackoff: const Duration(milliseconds: 4),
    );
    addTearDown(client.dispose);

    await client.connect();
    expect(connections, hasLength(1));
    expect(connections.single.protocols, <String>['bearer', 'token-1']);

    connections.single.closeFromServer();
    await _waitUntil(() => connections.length >= 2);

    expect(refreshCalls, 2);
    expect(connections.last.protocols, <String>['bearer', 'token-2']);
    expect(client.isConnected, isTrue);
  });

  test('Cierre 4401: renueva y reconecta sin exigir un QR nuevo', () async {
    final connections = <FakeWebSocketConnection>[];
    var refreshCalls = 0;
    var revocations = 0;

    final client = NovaEventClient(
      url: 'ws://nova.test/ws/v1/events',
      channelFactory: (Uri url, List<String> protocols) {
        final connection = FakeWebSocketConnection(List<String>.of(protocols));
        connections.add(connection);
        return connection;
      },
      deviceTokenProvider: () async {
        refreshCalls++;
        return refreshCalls == 1 ? 'token-1' : 'token-2';
      },
      onUnauthorized: () => revocations++,
      initialBackoff: const Duration(milliseconds: 1),
      maxBackoff: const Duration(milliseconds: 4),
    );
    addTearDown(client.dispose);

    await client.connect();
    connections.single.closeFromServer(code: 4401);
    await _waitUntil(() => connections.length >= 2);

    expect(refreshCalls, 2);
    expect(connections.last.protocols.last, 'token-2');
    expect(revocations, 0);
  });

  test('Refresh 401 pairing required lleva la app a estado de QR', () async {
    final tokens = InMemoryTokenStore();
    await tokens.saveDeviceTokens(access: 'expired-device', deviceId: 'dev-1');
    final connections = <FakeWebSocketConnection>[];

    final api = NovaApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/auth/device/refresh')) {
          return jsonResponse(<String, dynamic>{'detail': 'pairing required'}, 401);
        }
        return jsonResponse(<String, dynamic>{});
      }),
      baseUrl: testBaseUrl,
      tokenStore: tokens,
    );

    late final NovaRepository repository;
    final events = NovaEventClient(
      url: 'ws://nova.test/ws/v1/events',
      channelFactory: (Uri url, List<String> protocols) {
        final connection = FakeWebSocketConnection(List<String>.of(protocols));
        connections.add(connection);
        return connection;
      },
      deviceTokenProvider: () => repository.refreshDeviceTokenForEvents(),
      onUnauthorized: () => repository.handleDeviceRevoked(),
      initialBackoff: const Duration(milliseconds: 1),
      maxBackoff: const Duration(milliseconds: 4),
    );
    repository = NovaRepository(
      api: api,
      events: events,
      connectivity: FakeConnectivity(),
      tokens: tokens,
      outbox: NovaOutbox(storage: InMemoryOutboxStorage()),
    );
    addTearDown(repository.dispose);

    await repository.connectEvents();
    await _waitUntil(
      () => repository.pairingStatus == PairingStatus.pairingRequired,
    );

    expect(connections, isEmpty);
    expect(await tokens.readDeviceAccess(), isNull);
    expect(await tokens.readDeviceId(), isNull);
  });
}
