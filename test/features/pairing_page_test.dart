import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/pairing/pairing_page.dart';

import 'test_helpers.dart';

class FakeScanner implements PairingScanner {
  const FakeScanner(this.result);

  final String? result;

  @override
  Future<String?> scan(BuildContext context) async => result;
}

Future<void> _pumpPairing(
  WidgetTester tester,
  NovaRepository repository, {
  PairingScanner scanner = const FakeScanner(null),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: Scaffold(
          body: SingleChildScrollView(child: PairingPage(scanner: scanner)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('QR con código alfanumérico rellena el código detectado', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    await _pumpPairing(
      tester,
      repository,
      scanner: const FakeScanner('nova://pair?code=A7B2C9D1'),
    );

    await tapVisible(tester, find.text('Escanear QR'));

    expect(find.text('Código A7B2C9D1'), findsOneWidget);
  });

  testWidgets('código inválido muestra estado 401 y no encola', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/pair')) {
          return jsonResponse(<String, dynamic>{'detail': 'invalid'}, 401);
        }
        return jsonResponse(<String, dynamic>{});
      }),
    );
    addTearDown(repository.dispose);
    await _pumpPairing(tester, repository);

    await tapVisible(tester, find.text('Introducir código manual'));
    await enterVisibleText(
      tester,
      find.byKey(const Key('pairing-code-field')),
      '123456',
    );
    await tapVisible(tester, find.text('Emparejar y autorizar'));

    expect(find.textContaining('Error 401'), findsOneWidget);
    expect(find.textContaining('código no es válido'), findsOneWidget);
    expect(repository.pairingStatus, PairingStatus.invalidCode);
    expect(repository.outbox.isEmpty, isTrue);
  });

  testWidgets('QR ajeno o ya vinculado muestra estado 409', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/pair')) {
          return jsonResponse(<String, dynamic>{'detail': 'conflict'}, 409);
        }
        return jsonResponse(<String, dynamic>{});
      }),
    );
    addTearDown(repository.dispose);
    await _pumpPairing(tester, repository);

    await tapVisible(tester, find.text('Introducir código manual'));
    await enterVisibleText(
      tester,
      find.byKey(const Key('pairing-code-field')),
      '123456',
    );
    await tapVisible(tester, find.text('Emparejar y autorizar'));

    expect(find.textContaining('Error 409'), findsOneWidget);
    expect(find.textContaining('pertenece a otra cuenta'), findsOneWidget);
    expect(repository.pairingStatus, PairingStatus.conflict);
  });
}
