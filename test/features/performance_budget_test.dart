import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/app.dart';
import 'package:nova_app/core/layout/nova_bottom_nav.dart';
import 'package:nova_app/core/layout/nova_nav_rail.dart';
import 'package:nova_app/core/widgets/nova_key_value_row.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/settings/settings_page.dart';

import 'test_helpers.dart';

const String _measurementStatus =
    'Las mediciones por etapa se registran localmente en el dispositivo; '
    'esta app no recibe ni exporta medidas';

const List<(String, String)> _budgetRows = <(String, String)>[
  ('Fin de voz (VAD)', '300 ms'),
  ('STT streaming', '700 ms'),
  ('NLU + validación', '900 ms'),
  ('Habilidad', '200 ms'),
  ('TTS primera frase', '500 ms'),
  ('Suma de etapas', '2600 ms'),
  ('Meta en línea', '< 3000 ms'),
];

MockClient _client() => MockClient((request) async {
  if (request.method == 'GET' && request.url.path.endsWith('/settings')) {
    return jsonResponse(<String, dynamic>{
      'assistant_name': 'Nova',
      'voice': 'es-ES-piper',
      'timezone': 'America/Mexico_City',
      'origin': 'device',
      'version': 1,
    });
  }
  return jsonResponse(<dynamic>[]);
});

Future<NovaRepository> _repository() async {
  final repository = await buildRepository(client: _client());
  addTearDown(repository.dispose);
  return repository;
}

Future<void> _pumpSettings(
  WidgetTester tester,
  NovaRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: const Scaffold(
          body: SingleChildScrollView(child: SettingsPage()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Rendimiento es una sección anidada de Ajustes, no de Inicio ni Diagnóstico',
    (WidgetTester tester) async {
      final repository = await _repository();
      await tester.pumpWidget(NovaApp(repository: repository));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('settings-performance-section')),
        findsNothing,
      );
      expect(find.text('Rendimiento'), findsNothing);

      await tapVisible(tester, find.text('Ajustes'));
      final section = find.byKey(const Key('settings-performance-section'));
      expect(section, findsOneWidget);
      expect(
        find.ancestor(of: section, matching: find.byType(SettingsPage)),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('settings-performance-card')),
        findsOneWidget,
      );

      await tapVisible(
        tester,
        find.byKey(const Key('settings-diagnostics-entry')),
      );
      expect(find.byType(SettingsPage), findsNothing);
      expect(
        find.byKey(const Key('settings-performance-section')),
        findsNothing,
      );
      expect(find.text('Rendimiento'), findsNothing);
    },
  );

  testWidgets(
    'la tabla de Ajustes muestra el presupuesto exacto y el estado de medición',
    (WidgetTester tester) async {
      final repository = await _repository();
      await _pumpSettings(tester, repository);

      final card = find.byKey(const Key('settings-performance-card'));
      expect(card, findsOneWidget);
      for (final (label, value) in _budgetRows) {
        expect(
          find.descendant(of: card, matching: find.text(label)),
          findsOneWidget,
          reason: 'falta la etapa $label',
        );
        expect(
          find.descendant(of: card, matching: find.text(value)),
          findsOneWidget,
          reason: 'falta el presupuesto $value',
        );
      }

      final rows = tester.widgetList<NovaKeyValueRow>(
        find.descendant(of: card, matching: find.byType(NovaKeyValueRow)),
      );
      expect(
        rows.map((row) => (row.label, row.value)).toList(),
        _budgetRows,
        reason: 'la tabla debe contener solo el presupuesto aprobado',
      );

      expect(
        find.descendant(of: card, matching: find.text(_measurementStatus)),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('settings-performance-status')))
            .data,
        _measurementStatus,
      );
    },
  );

  testWidgets(
    'la sección no muestra medidas inventadas ni cifras fuera del presupuesto',
    (WidgetTester tester) async {
      final repository = await _repository();
      await _pumpSettings(tester, repository);

      final card = find.byKey(const Key('settings-performance-card'));
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: card, matching: find.byType(Text)),
          )
          .map((text) => text.data ?? '')
          .toList();
      final allowedValues = <String>{
        for (final (_, value) in _budgetRows) value,
      };
      final numericTexts = texts
          .where((text) => RegExp(r'\d').hasMatch(text))
          .toList();

      expect(
        numericTexts.toSet(),
        allowedValues,
        reason: 'solo deben aparecer los valores del presupuesto',
      );
      expect(numericTexts, everyElement(isIn(allowedValues)));
      for (final claim in <String>[
        'medido',
        'medición actual',
        'latencia real',
        'tiempo real',
        'resultado',
      ]) {
        expect(
          texts.any((text) => text.toLowerCase().contains(claim)),
          isFalse,
          reason: 'no se deben inventar medidas ($claim)',
        );
      }
    },
  );

  testWidgets('Rendimiento no es destino adaptativo en móvil ni escritorio', (
    WidgetTester tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    final repository = await _repository();
    await tester.pumpWidget(NovaApp(repository: repository));
    await tester.pumpAndSettle();

    final bottomNav = find.byType(NovaBottomNav);
    expect(bottomNav, findsOneWidget);
    final mobileLabels = tester
        .widget<NovaBottomNav>(bottomNav)
        .destinations
        .map((destination) => destination.label)
        .toList();
    expect(mobileLabels, <String>[
      'Inicio',
      'Recordatorios',
      'Dispositivos',
      'Ajustes',
    ]);
    expect(
      mobileLabels.any((label) => label.toLowerCase().contains('rendimiento')),
      isFalse,
    );

    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpAndSettle();
    final rail = find.byType(NovaNavRail);
    expect(rail, findsOneWidget);
    expect(
      tester
          .widget<NovaNavRail>(rail)
          .destinations
          .map((destination) => destination.label)
          .toList(),
      mobileLabels,
    );
    expect(
      find.descendant(of: rail, matching: find.text('Rendimiento')),
      findsNothing,
    );

    await tapVisible(tester, find.text('Ajustes'));
    expect(
      find.byKey(const Key('settings-performance-section')),
      findsOneWidget,
    );
  });
}
