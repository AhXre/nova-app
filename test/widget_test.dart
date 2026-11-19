import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:nova_app/app.dart';

void main() {
  testWidgets('renders the shell and switches tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const NovaApp());
    await tester.pumpAndSettle();

    expect(find.text('Vincular dispositivo'), findsNothing);
    expect(find.text('Diagnóstico y Sincronización'), findsNothing);

    await tester.tap(find.text('Vincular'));
    await tester.pumpAndSettle();
    expect(find.text('Vincular dispositivo'), findsOneWidget);

    await tester.tap(find.text('Diagnóstico'));
    await tester.pumpAndSettle();
    expect(find.text('Diagnóstico y Sincronización'), findsOneWidget);
    expect(find.text('Vincular dispositivo'), findsNothing);
  });

  testWidgets('renders mobile bottom navigation at 390dp', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const NovaApp());
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Diagnóstico'), findsOneWidget);

    await tester.tap(find.text('Diagnóstico'));
    await tester.pumpAndSettle();
    expect(find.text('Registro de Eventos en Vivo'), findsOneWidget);
  });
}
