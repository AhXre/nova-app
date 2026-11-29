import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:nova_app/data/network/nova_api_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';

import 'test_helpers.dart';

void main() {
  test('la capa HTTP acepta 200 y 201 en el endpoint de registro', () async {
    for (final status in <int>[200, 201]) {
      final calls = <String>[];
      final api = NovaApiClient(
        httpClient: MockClient((request) async {
          calls.add('${request.method} ${request.url.path}');
          return jsonResponse(<String, dynamic>{
            'user_id': 'user-$status',
          }, status);
        }),
        baseUrl: testBaseUrl,
        tokenStore: InMemoryTokenStore(),
      );

      final userId = await api.register('owner@example.com', 'password123');

      expect(userId, 'user-$status');
      expect(calls, <String>['POST /api/v1/auth/register']);
    }
  });
}
