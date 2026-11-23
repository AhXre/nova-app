import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';

import 'test_helpers.dart';

void main() {
  test('device refresh envía el JWT expirado como bearer y sin body', () async {
    final tokens = InMemoryTokenStore();
    await tokens.saveDeviceTokens(access: 'expired-device-token', deviceId: 'dev-1');
    final stateCalls = <http.Request>[];
    http.Request? refreshRequest;

    final client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/auth/device/refresh')) {
        refreshRequest = request;
        return jsonResponse(<String, dynamic>{
          'access_token': 'fresh-device-token',
          'device_id': 'dev-1',
        });
      }
      if (request.url.path.endsWith('/devices/me/state')) {
        stateCalls.add(request);
        if (stateCalls.length == 1) {
          return jsonResponse(<String, dynamic>{'detail': 'invalid token'}, 401);
        }
        return http.Response('', 204);
      }
      return http.Response('', 404);
    });

    final api = NovaApiClient(
      httpClient: client,
      baseUrl: testBaseUrl,
      tokenStore: tokens,
    );
    await api.patchDeviceState('ESPERA', appVersion: '1.0.0');

    expect(refreshRequest, isNotNull);
    final refresh = refreshRequest!;
    expect(refresh.method, 'POST');
    expect(refresh.body, isEmpty);
    expect(refresh.headers['Authorization'], 'Bearer expired-device-token');
    expect(stateCalls, hasLength(2));
    expect(stateCalls.first.headers['Authorization'], 'Bearer expired-device-token');
    expect(stateCalls.last.headers['Authorization'], 'Bearer fresh-device-token');
    expect(await tokens.readDeviceAccess(), 'fresh-device-token');
  });

  test('refresh rechazado limpia credenciales y avisa de revocación', () async {
    final tokens = InMemoryTokenStore();
    await tokens.saveDeviceTokens(access: 'revoked-device-token', deviceId: 'dev-1');
    var revocations = 0;

    final client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/auth/device/refresh')) {
        return jsonResponse(<String, dynamic>{'detail': 'pairing required'}, 401);
      }
      if (request.url.path.endsWith('/devices/me/state')) {
        return jsonResponse(<String, dynamic>{'detail': 'invalid token'}, 401);
      }
      return http.Response('', 404);
    });

    final api = NovaApiClient(
      httpClient: client,
      baseUrl: testBaseUrl,
      tokenStore: tokens,
      onDeviceRevoked: () => revocations++,
    );
    await expectLater(api.patchDeviceState('ESPERA'), throwsA(isA<Exception>()));

    expect(revocations, 1);
    expect(await tokens.readDeviceAccess(), isNull);
    expect(await tokens.readDeviceId(), isNull);
  });
}
