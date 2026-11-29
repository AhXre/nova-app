import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';

import 'test_helpers.dart';

/// A client whose response body never emits a byte. `http` is still waiting for
/// the body when the probe timeout fires, without leaving a pending Timer.
class _HangingClient extends http.BaseClient {
  int attempts = 0;
  final List<StreamController<List<int>>> _bodies =
      <StreamController<List<int>>>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    attempts++;
    final body = StreamController<List<int>>();
    _bodies.add(body);
    return http.StreamedResponse(
      body.stream,
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }

  void closeBodies() {
    for (final body in _bodies) {
      body.close();
    }
  }
}

NovaApiClient _client(
  MockClient httpClient, {
  Duration timeout = const Duration(milliseconds: 10),
}) =>
    NovaApiClient(
      httpClient: httpClient,
      baseUrl: testBaseUrl,
      tokenStore: InMemoryTokenStore(),
      healthTimeout: timeout,
    );

void main() {
  test('la sonda usa el endpoint existente /health sin bearer ni cuerpo', () async {
    final requests = <http.Request>[];
    final api = _client(MockClient((http.Request request) async {
      requests.add(request);
      return jsonResponse(<String, dynamic>{'status': 'ok'});
    }));

    final probe = await api.probeHealth();

    expect(novaHealthProbeTimeout, const Duration(seconds: 3));
    expect(api.healthTimeout, const Duration(milliseconds: 10));
    expect(probe.healthy, isTrue);
    expect(probe.statusCode, 200);
    expect(probe.attempts, 1);
    expect(requests, hasLength(1));
    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/v1/health');
    expect(requests.single.headers['Authorization'], isNull);
    expect(requests.single.body, isEmpty);
  });

  test('un timeout agota exactamente dos intentos y devuelve degradado', () async {
    final hanging = _HangingClient();
    addTearDown(hanging.closeBodies);
    final api = NovaApiClient(
      httpClient: hanging,
      baseUrl: testBaseUrl,
      tokenStore: InMemoryTokenStore(),
      healthTimeout: const Duration(milliseconds: 10),
    );

    final probe = await api.probeHealth();

    expect(hanging.attempts, 2);
    expect(probe.attempts, 2);
    expect(probe.healthy, isFalse);
    expect(probe.statusCode, isNull);
  });

  test('un 503 se reintenta una sola vez y una sonda posterior recupera', () async {
    var requestCount = 0;
    final api = _client(MockClient((http.Request request) async {
      requestCount++;
      expect(request.url.path, '/api/v1/health');
      return jsonResponse(<String, dynamic>{'status': 'ok'},
          requestCount <= 2 ? 503 : 200);
    }));

    final first = await api.probeHealth();
    final second = await api.probeHealth();

    expect(requestCount, 3, reason: 'fallo + reintento, luego un solo acierto');
    expect(first.healthy, isFalse);
    expect(first.statusCode, 503);
    expect(first.attempts, 2);
    expect(second.healthy, isTrue);
    expect(second.statusCode, 200);
    expect(second.attempts, 1);
  });

  test('una excepción de transporte también se reintenta una sola vez', () async {
    var attempts = 0;
    final api = _client(MockClient((http.Request request) async {
      attempts++;
      throw http.ClientException('offline');
    }));

    final probe = await api.probeHealth();

    expect(attempts, 2);
    expect(probe.healthy, isFalse);
    expect(probe.attempts, 2);
  });
}
