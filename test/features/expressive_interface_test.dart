import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nova_app/core/widgets/nova_face.dart';
import 'package:nova_app/data/models/nova_voice_state.dart';
import 'package:nova_app/data/models/paired_device.dart';
import 'package:nova_app/data/network/nova_event_client.dart';
import 'package:nova_app/data/network/nova_token_store.dart';
import 'package:nova_app/data/repository/nova_repository.dart';
import 'package:nova_app/data/repository/nova_repository_scope.dart';
import 'package:nova_app/features/diagnostics/diagnostics_page.dart';
import 'package:nova_app/features/home/home_page.dart';
import 'package:nova_app/features/home/widgets/voice_card.dart';

import 'test_helpers.dart';

const String _previewLabel = 'Vista previa — no cambia el estado del dispositivo';

class _RecordingEvents extends NovaEventClient {
  _RecordingEvents()
    : super(url: 'ws://nova.test/ws/v1/events', allowConnection: false);

  final List<NovaEvent> emitted = <NovaEvent>[];

  @override
  void emit(NovaEvent event) {
    emitted.add(event);
    super.emit(event);
  }
}

Future<NovaTokenStore> _pairedTokens() async {
  final tokens = InMemoryTokenStore();
  await tokens.saveDeviceTokens(access: 'device-token', deviceId: 'dev-1');
  return tokens;
}

MockClient _devicesClient({
  required String state,
  void Function(String body)? onStateCall,
}) {
  return MockClient((request) async {
    if (request.url.path.endsWith('/devices')) {
      return jsonResponse(<dynamic>[
        <String, dynamic>{
          'id': 'dev-1',
          'name': 'Nova Sala',
          'last_state': state,
          'last_seen_at': DateTime.now().toIso8601String(),
        },
      ]);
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
    // Any state mutation must be absent while exploring the demo gallery.
    if (request.method == 'PATCH' ||
        request.url.path.contains('/devices/me/state')) {
      onStateCall?.call(request.body);
    }
    return jsonResponse(<dynamic>[]);
  });
}

Future<NovaRepository> _pairedRepository({
  required MockClient client,
  NovaEventClient? events,
}) async {
  final repository = await buildRepository(
    client: client,
    tokens: await _pairedTokens(),
    events: events,
  );
  addTearDown(repository.dispose);
  await repository.restore();
  return repository;
}

/// Pumps a frame plus the face transition window without waiting for a
/// potentially repeating animation to settle.
Future<void> _pumpFace(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpHome(WidgetTester tester, NovaRepository repository) async {
  await tester.pumpWidget(
    MaterialApp(
      home: NovaRepositoryScope(
        repository: repository,
        child: Scaffold(
          body: SingleChildScrollView(
            child: HomePage(
              onOpenPairing: () {},
              onOpenDiagnostics: () {},
              onOpenEditor: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
  await _pumpFace(tester);
}

void main() {
  testWidgets('la cara grande sigue solo a device.state del repositorio', (
    WidgetTester tester,
  ) async {
    final repository = await _pairedRepository(
      client: _devicesClient(state: 'ESPERA'),
    );
    await _pumpHome(tester, repository);

    final liveFace = find.byKey(const Key('voice-live-face'));
    expect(liveFace, findsOneWidget);
    expect(tester.widget<NovaFace>(liveFace).state, NovaVoiceState.espera);
    expect(find.text('Estado real: Espera'), findsOneWidget);

    // Real WSS payload: DeviceStateChanged carries `state`, not `new_state`.
    repository.events.emit(
      NovaEvent('device.state', <String, dynamic>{
        'device_id': 'dev-1',
        'user_id': 'user-1',
        'state': 'ERROR',
      }),
    );
    await _pumpFace(tester);

    expect(tester.widget<NovaFace>(liveFace).state, NovaVoiceState.error);
    expect(find.text('Estado real: Error'), findsOneWidget);
    expect(repository.deviceById('dev-1')?.lastState, 'ERROR');
  });

  testWidgets('tocar la galería no publica estado ni cambia la cara real', (
    WidgetTester tester,
  ) async {
    final stateCalls = <String>[];
    final events = _RecordingEvents();
    final repository = await _pairedRepository(
      client: _devicesClient(state: 'ESPERA', onStateCall: stateCalls.add),
      events: events,
    );
    await _pumpHome(tester, repository);

    final liveFace = find.byKey(const Key('voice-live-face'));
    expect(tester.widget<NovaFace>(liveFace).state, NovaVoiceState.espera);

    final tile = find.byKey(const Key('voice-preview-tile-notificacion'));
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await _pumpFace(tester);

    expect(tester.widget<NovaFace>(liveFace).state, NovaVoiceState.espera);
    expect(find.text('Estado real: Espera'), findsOneWidget);
    final detail = find.byKey(const Key('voice-preview-detail'));
    expect(
      find.descendant(of: detail, matching: find.text('Notificación')),
      findsOneWidget,
    );
    expect(find.text('Estado actual'), findsNothing);

    expect(stateCalls, isEmpty, reason: 'la galería no debe hacer PATCH de estado');
    expect(
      events.emitted.where(
        (event) =>
            event.type == 'state.changed' || event.type == 'device.state',
      ),
      isEmpty,
      reason: 'la app es suscriptora pasiva, no publica cambios de estado',
    );
    expect(repository.deviceById('dev-1')?.lastState, 'ESPERA');
  });

  testWidgets('Inicio y Diagnóstico rotulan la matriz como vista previa', (
    WidgetTester tester,
  ) async {
    final repository = await _pairedRepository(
      client: _devicesClient(state: 'ESPERA'),
    );
    await _pumpHome(tester, repository);
    expect(find.text(_previewLabel), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: NovaRepositoryScope(
          repository: repository,
          child: Scaffold(
            body: SingleChildScrollView(child: DiagnosticsPage(onBack: () {})),
          ),
        ),
      ),
    );
    await _pumpFace(tester);
    expect(find.text(_previewLabel), findsOneWidget);
    expect(find.text('Matriz visual activa'), findsNothing);
  });

  test('los siete estados tienen colores, formas y nombres distintos', () {
    final states = NovaVoiceState.values;
    expect(states, hasLength(7));
    expect(states.map((state) => state.label).toSet(), hasLength(7));
    expect(states.map((state) => state.hex.toUpperCase()).toSet(), hasLength(7));
    expect(states.map((state) => state.color.toARGB32()).toSet(), hasLength(7));
    expect(
      states
          .map(
            (state) =>
                '${state.eyeWidth}x${state.eyeHeight}/'
                '${state.mouthWidth}x${state.mouthHeight}',
          )
          .toSet(),
      hasLength(7),
      reason: 'la distinción no debe depender solo del color',
    );
    expect(
      states.map((state) => NovaVoiceStateX.fromBackend(state.name.toUpperCase())),
      equals(states),
      reason: 'los valores canónicos del backend mapean a su token',
    );
  });

  testWidgets('la misma galería de siete estados se renderiza en móvil y escritorio', (
    WidgetTester tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    for (final size in <Size>[
      const Size(390, 844),
      const Size(1200, 800),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: VoiceCard(
                deviceState: NovaVoiceState.error,
                previewState: NovaVoiceState.escucha,
                onPreviewChanged: (_) {},
                onOpenHistory: () {},
              ),
            ),
          ),
        ),
      );
      await _pumpFace(tester);

      expect(
        tester.widget<NovaFace>(find.byKey(const Key('voice-live-face'))).state,
        NovaVoiceState.error,
      );
      expect(find.byType(NovaFace), findsNWidgets(8));
      expect(find.text(_previewLabel), findsOneWidget);

      for (final state in NovaVoiceState.values) {
        final tile = find.byKey(Key('voice-preview-tile-${state.name}'));
        expect(tile, findsOneWidget, reason: 'falta ${state.label} a $size');
        expect(
          find.descendant(
            of: tile,
            matching: find.bySemanticsLabel('Estado ${state.label}'),
          ),
          findsAtLeastNWidgets(1),
          reason: 'semántica ausente para ${state.label} a $size',
        );
        expect(
          tester.widget<NovaFace>(
            find.descendant(of: tile, matching: find.byType(NovaFace)),
          ).state,
          state,
        );
      }
      expect(tester.takeException(), isNull, reason: 'desbordamiento a $size');
    }
  });
}
