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
  VoidCallback? onBack,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: Scaffold(
          body: SingleChildScrollView(
            child: PairingPage(scanner: scanner, onBack: onBack),
          ),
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
    await tester.tap(find.byKey(const Key('pairing-confirm-button')));
    await tester.pumpAndSettle();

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
    await tester.tap(find.byKey(const Key('pairing-confirm-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Error 409'), findsOneWidget);
    expect(find.textContaining('pertenece a otra cuenta'), findsOneWidget);
    expect(repository.pairingStatus, PairingStatus.conflict);
  });

  testWidgets('modo manual oculta el lector QR y al volver a QR reaparece', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    await _pumpPairing(tester, repository);

    expect(find.byKey(const Key('pairing-qr-card')), findsOneWidget);
    expect(find.text('Escanear QR'), findsOneWidget);
    expect(find.byKey(const Key('pairing-code-field')), findsNothing);

    await tapVisible(tester, find.text('Introducir código manual'));

    expect(find.byKey(const Key('pairing-qr-card')), findsNothing);
    expect(find.text('Escanear QR'), findsNothing);
    expect(find.text('Esperando código QR'), findsNothing);
    expect(find.byKey(const Key('pairing-code-field')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('pairing-code-field'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('pairing-actions'))).dy),
    );

    await tapVisible(tester, find.text('Usar escáner QR'));

    expect(find.byKey(const Key('pairing-qr-card')), findsOneWidget);
    expect(find.text('Escanear QR'), findsOneWidget);
    expect(find.byKey(const Key('pairing-code-field')), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const Key('pairing-qr-card'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('pairing-actions'))).dy),
    );
  });

  testWidgets('las instrucciones quedan al final, tras las acciones', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    await _pumpPairing(tester, repository);

    final qrTop = tester
        .getTopLeft(find.byKey(const Key('pairing-qr-card')))
        .dy;
    final actionsTop = tester
        .getTopLeft(find.byKey(const Key('pairing-actions')))
        .dy;
    final deviceTop = tester
        .getTopLeft(find.byKey(const Key('pairing-device-card')))
        .dy;
    final stepsTop = tester
        .getTopLeft(find.byKey(const Key('pairing-steps')))
        .dy;

    expect(qrTop, lessThan(actionsTop));
    expect(actionsTop, lessThan(deviceTop));
    expect(deviceTop, lessThan(stepsTop));
    expect(
      find.descendant(
        of: find.byKey(const Key('pairing-steps')),
        matching: find.text('Paso 1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('el botón de atrás queda a la izquierda del título', (
    WidgetTester tester,
  ) async {
    final repository = await buildRepository(
      client: MockClient((_) async => jsonResponse(<String, dynamic>{})),
    );
    addTearDown(repository.dispose);
    await _pumpPairing(tester, repository, onBack: () {});

    final header = find.byKey(const Key('pairing-header'));
    final back = find.descendant(
      of: header,
      matching: find.bySemanticsLabel('Volver a dispositivos'),
    );
    final title = find.descendant(
      of: header,
      matching: find.text('Vincular dispositivo'),
    );

    expect(header, findsOneWidget);
    expect(back, findsOneWidget);
    expect(title, findsOneWidget);
    expect(tester.getTopLeft(back).dx, lessThan(tester.getTopLeft(title).dx));
    expect(
      tester.getTopLeft(back).dy,
      lessThanOrEqualTo(tester.getTopLeft(title).dy),
    );

    await _pumpPairing(tester, repository);
    expect(find.byKey(const Key('pairing-header')), findsNothing);
    expect(find.bySemanticsLabel('Volver a dispositivos'), findsNothing);
  });
}
