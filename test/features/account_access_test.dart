import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/outbox/nova_outbox.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/account/account_sheet.dart';
import 'package:nova_app/features/pairing/pairing_page.dart';

import 'test_helpers.dart';

Future<void> _pumpAccountSheet(
  WidgetTester tester,
  NovaRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: Builder(
          builder: (BuildContext context) => Scaffold(
            body: TextButton(
              key: const Key('open-account'),
              onPressed: () => showAccountSheet(context),
              child: const Text('Abrir cuenta'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const Key('open-account')));
  expect(find.byKey(const Key('account-sheet')), findsOneWidget);
}

Future<void> _pumpPairing(
  WidgetTester tester,
  NovaRepository repository,
) async {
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
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

class FakeEventConnection implements NovaWebSocketConnection {
  FakeEventConnection() : _controller = StreamController<dynamic>.broadcast();

  final StreamController<dynamic> _controller;

  @override
  Stream<dynamic> get stream => _controller.stream;

  @override
  int? get closeCode => null;

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    if (!_controller.isClosed) await _controller.close();
  }
}

void main() {
  testWidgets('registro crea la cuenta e inicia sesión automáticamente', (
    WidgetTester tester,
  ) async {
    final calls = <Map<String, String>>[];
    final client = MockClient((request) async {
      calls.add(<String, String>{
        'path': request.url.path,
        'method': request.method,
        'body': request.body,
      });
      if (request.url.path.endsWith('/auth/register')) {
        return jsonResponse(<String, dynamic>{'user_id': 'user-1'}, 201);
      }
      if (request.url.path.endsWith('/auth/login')) {
        return jsonResponse(<String, dynamic>{
          'access_token': 'user-token',
          'refresh_token': 'user-refresh',
          'token_type': 'bearer',
          'expires_in': 900,
        });
      }
      return jsonResponse(<dynamic>[]);
    });
    final repository = await buildRepository(client: client, signIn: false);
    addTearDown(repository.dispose);

    await _pumpAccountSheet(tester, repository);
    await _tap(tester, find.byKey(const Key('account-mode-toggle')));
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-email-field')),
      '  owner@example.com  ',
    );
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-password-field')),
      'password123',
    );
    await _tap(tester, find.byKey(const Key('account-submit-button')));

    expect(
      calls
          .map((call) => call['path']!)
          .where((path) => path.contains('/auth/'))
          .toList(),
      <String>['/api/v1/auth/register', '/api/v1/auth/login'],
    );
    expect(calls.first['method'], 'POST');
    expect(calls.first['body'], contains('"email":"owner@example.com"'));
    expect(repository.isUserAuthenticated, isTrue);
    expect(await repository.tokens.readUserAccess(), 'user-token');
    expect(find.byKey(const Key('account-sheet')), findsNothing);
  });

  testWidgets('registro con correo duplicado muestra 409 y no abre sesión', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/register')) {
          return jsonResponse(<String, dynamic>{
            'detail': 'email already registered',
          }, 409);
        }
        return jsonResponse(<dynamic>[]);
      }),
      signIn: false,
    );
    addTearDown(repository.dispose);

    await _pumpAccountSheet(tester, repository);
    await _tap(tester, find.byKey(const Key('account-mode-toggle')));
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-email-field')),
      'owner@example.com',
    );
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-password-field')),
      'password123',
    );
    await _tap(tester, find.byKey(const Key('account-submit-button')));

    expect(find.textContaining('Ya existe una cuenta'), findsOneWidget);
    expect(repository.pairingStatus, PairingStatus.error);
    expect(repository.isUserAuthenticated, isFalse);
    expect(await repository.tokens.readUserAccess(), isNull);
    expect(find.byKey(const Key('account-sheet')), findsOneWidget);
  });

  testWidgets('credenciales inválidas muestran 401 de cuenta', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          return jsonResponse(<String, dynamic>{
            'detail': 'invalid credentials',
          }, 401);
        }
        return jsonResponse(<dynamic>[]);
      }),
      signIn: false,
    );
    addTearDown(repository.dispose);

    await _pumpAccountSheet(tester, repository);
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-email-field')),
      'owner@example.com',
    );
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-password-field')),
      'wrong-password',
    );
    await _tap(tester, find.byKey(const Key('account-submit-button')));

    expect(
      find.textContaining('Correo o contraseña incorrectos'),
      findsOneWidget,
    );
    expect(repository.isUserAuthenticated, isFalse);
    expect(await repository.tokens.readUserAccess(), isNull);
  });

  testWidgets(
    'cerrar sesión revoca el refresh local y conserva el dispositivo',
    (WidgetTester tester) async {
      String? logoutBody;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/logout')) {
          logoutBody = request.body;
          return http.Response('', 204);
        }
        return jsonResponse(<dynamic>[]);
      });
      final repository = await buildRepository(
        client: client,
        tokens: InMemoryTokenStore(),
        signIn: false,
      );
      await repository.tokens.saveUserTokens(
        access: 'user-token',
        refresh: 'user-refresh',
      );
      await repository.tokens.saveDeviceTokens(
        access: 'device-token',
        deviceId: 'dev-1',
      );
      await repository.restore();
      addTearDown(repository.dispose);

      await _pumpAccountSheet(tester, repository);
      expect(find.byKey(const Key('account-signout-button')), findsOneWidget);

      await _tap(tester, find.byKey(const Key('account-signout-button')));

      expect(logoutBody, contains('"refresh_token":"user-refresh"'));
      expect(await repository.tokens.readUserAccess(), isNull);
      expect(await repository.tokens.readUserRefresh(), isNull);
      expect(await repository.tokens.readDeviceAccess(), 'device-token');
      expect(repository.isUserAuthenticated, isFalse);
      expect(repository.isDevicePaired, isTrue);
      expect(find.byKey(const Key('account-email-field')), findsOneWidget);
    },
  );

  test('un refresh rechazado fuerza el cierre de sesión', () async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/devices')) {
        return jsonResponse(<String, dynamic>{'detail': 'token expired'}, 401);
      }
      if (request.url.path.endsWith('/auth/refresh')) {
        return jsonResponse(<String, dynamic>{
          'detail': 'invalid or expired refresh token',
        }, 401);
      }
      return jsonResponse(<dynamic>[]);
    });
    final repository = await buildRepository(
      client: client,
      tokens: InMemoryTokenStore(),
      signIn: false,
    );
    await repository.tokens.saveUserTokens(
      access: 'expired-access',
      refresh: 'expired-refresh',
    );
    // Matches NovaRepository.createDefault(): the client notifies the
    // repository when a refresh fails.
    repository.api.onUserSessionExpired = repository.handleUserSessionExpired;
    addTearDown(repository.dispose);

    await repository.restore();

    expect(repository.isUserAuthenticated, isFalse);
    expect(await repository.tokens.readUserAccess(), isNull);
    expect(await repository.tokens.readUserRefresh(), isNull);
  });

  test('una sesión restaurada renueva el access token caducado', () async {
    var deviceCalls = 0;
    var refreshCalls = 0;
    final deviceAuthorization = <String?>[];
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        refreshCalls++;
        return jsonResponse(<String, dynamic>{
          'access_token': 'new-access',
          'refresh_token': 'new-refresh',
          'token_type': 'bearer',
          'expires_in': 900,
        });
      }
      if (request.url.path.endsWith('/devices')) {
        deviceCalls++;
        deviceAuthorization.add(request.headers['Authorization']);
        if (deviceCalls == 1) {
          return jsonResponse(<String, dynamic>{
            'detail': 'token expired',
          }, 401);
        }
      }
      return jsonResponse(<dynamic>[]);
    });
    final repository = await buildRepository(
      client: client,
      tokens: InMemoryTokenStore(),
      signIn: false,
    );
    await repository.tokens.saveUserTokens(
      access: 'expired-access',
      refresh: 'user-refresh',
    );
    addTearDown(repository.dispose);

    await repository.restore();

    expect(refreshCalls, 1);
    expect(deviceAuthorization, contains('Bearer new-access'));
    expect(await repository.tokens.readUserAccess(), 'new-access');
    expect(await repository.tokens.readUserRefresh(), 'new-refresh');
    expect(repository.isUserAuthenticated, isTrue);
  });

  testWidgets('registro con datos inválidos muestra el error 422 del backend', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/register')) {
          return jsonResponse(<String, dynamic>{
            'detail': 'invalid registration',
          }, 422);
        }
        return jsonResponse(<dynamic>[]);
      }),
      signIn: false,
    );
    addTearDown(repository.dispose);

    await _pumpAccountSheet(tester, repository);
    await _tap(tester, find.byKey(const Key('account-mode-toggle')));
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-email-field')),
      'owner@example.com',
    );
    await enterVisibleText(
      tester,
      find.byKey(const Key('account-password-field')),
      'password123',
    );
    await _tap(tester, find.byKey(const Key('account-submit-button')));

    expect(
      find.textContaining('Revisa el correo y usa una contraseña'),
      findsOneWidget,
    );
    expect(repository.isUserAuthenticated, isFalse);
  });

  testWidgets(
    'la validación local evita llamar al backend con contraseña corta',
    (WidgetTester tester) async {
      var registerCalls = 0;
      final repository = await buildRepository(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/auth/register')) {
            registerCalls++;
            return jsonResponse(<String, dynamic>{'user_id': 'user-1'}, 201);
          }
          return jsonResponse(<dynamic>[]);
        }),
        signIn: false,
      );
      addTearDown(repository.dispose);

      await _pumpAccountSheet(tester, repository);
      await _tap(tester, find.byKey(const Key('account-mode-toggle')));
      await enterVisibleText(
        tester,
        find.byKey(const Key('account-email-field')),
        'owner@example.com',
      );
      await enterVisibleText(
        tester,
        find.byKey(const Key('account-password-field')),
        'short',
      );
      await _tap(tester, find.byKey(const Key('account-submit-button')));

      expect(
        find.textContaining('La contraseña debe tener al menos 8 caracteres'),
        findsOneWidget,
      );
      expect(registerCalls, 0);
    },
  );

  testWidgets('un segundo 401 al emparejar cierra la sesión', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        return jsonResponse(<String, dynamic>{
          'access_token': 'new-access',
          'refresh_token': 'new-refresh',
          'token_type': 'bearer',
          'expires_in': 900,
        });
      }
      if (request.url.path.endsWith('/auth/pair')) {
        if (request.headers['Authorization'] == 'Bearer user-token') {
          return jsonResponse(<String, dynamic>{
            'detail': 'token expired',
          }, 401);
        }
        return jsonResponse(<String, dynamic>{
          'detail': 'session revoked',
        }, 401);
      }
      return jsonResponse(<dynamic>[]);
    });
    final repository = await buildRepository(client: client);
    repository.api.onUserSessionExpired = repository.handleUserSessionExpired;
    addTearDown(repository.dispose);

    await _pumpPairing(tester, repository);
    await _tap(tester, find.text('Introducir código manual'));
    await enterVisibleText(
      tester,
      find.byKey(const Key('pairing-code-field')),
      'ABC123',
    );
    await _tap(tester, find.byKey(const Key('pairing-confirm-button')));

    expect(repository.isUserAuthenticated, isFalse);
    expect(repository.pairingStatus, PairingStatus.error);
    expect(await repository.tokens.readUserAccess(), isNull);
  });

  test('un 429 mantiene la mutación en la bandeja para reintentarla', () async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.method == 'PUT' && request.url.path.endsWith('/settings')) {
          return jsonResponse(<String, dynamic>{
            'detail': 'too many requests',
          }, 429);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    addTearDown(repository.dispose);
    final entry = repository.outbox.enqueue(
      NovaOutboxOperation.saveSettings,
      <String, dynamic>{'assistant_name': 'Nova'},
      id: 'settings',
    );

    await repository.replayOutbox();

    expect(repository.outbox.entries, hasLength(1));
    expect(
      repository.outbox.firstWhere(NovaOutboxOperation.saveSettings)?.attempts,
      entry.attempts + 1,
    );
  });

  testWidgets('un refresh rechazado al emparejar conserva el error de sesión', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return jsonResponse(<String, dynamic>{
            'detail': 'invalid or expired refresh token',
          }, 401);
        }
        if (request.url.path.endsWith('/auth/pair')) {
          return jsonResponse(<String, dynamic>{
            'detail': 'token expired',
          }, 401);
        }
        return jsonResponse(<dynamic>[]);
      }),
    );
    repository.api.onUserSessionExpired = repository.handleUserSessionExpired;
    addTearDown(repository.dispose);

    await _pumpPairing(tester, repository);
    await _tap(tester, find.text('Introducir código manual'));
    await enterVisibleText(
      tester,
      find.byKey(const Key('pairing-code-field')),
      'ABC123',
    );
    await _tap(tester, find.byKey(const Key('pairing-confirm-button')));

    expect(repository.isUserAuthenticated, isFalse);
    expect(repository.pairingStatus, PairingStatus.error);
    expect(repository.pairingMessage, contains('Tu sesión expiró'));
    expect(await repository.tokens.readUserAccess(), isNull);
  });

  test('iniciar sesión reconecta WSS con el dispositivo preservado', () async {
    var connections = 0;
    final events = NovaEventClient(
      url: 'ws://nova.test/ws/v1/events',
      channelFactory: (_, _) {
        connections++;
        return FakeEventConnection();
      },
      deviceTokenProvider: () async => 'device-token',
    );
    final tokens = InMemoryTokenStore();
    await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          return jsonResponse(<String, dynamic>{
            'access_token': 'user-token',
            'refresh_token': 'user-refresh',
            'token_type': 'bearer',
            'expires_in': 900,
          });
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
      tokens: tokens,
      events: events,
      signIn: false,
    );
    addTearDown(repository.dispose);

    await repository.restore();
    expect(connections, 1);

    await repository.signOut();
    expect(events.isConnected, isFalse);

    await repository.signIn('owner@example.com', 'password123');
    expect(connections, 2);
    expect(events.isConnected, isTrue);
  });
}
