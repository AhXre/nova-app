import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';

enum NovaVoiceState {
  espera(
    label: 'Espera',
    hex: '#8A93B8',
    color: NovaColors.stateIdle,
    eyeWidth: 6,
    eyeHeight: 10,
    mouthWidth: 14,
    mouthHeight: 4,
    latency: '< 120ms',
    summary: 'Modo reposo: Nova permanece atenta sin captar audio.',
  ),
  escucha(
    label: 'Escucha',
    hex: '#3B82F6',
    color: NovaColors.stateListening,
    eyeWidth: 6,
    eyeHeight: 18,
    mouthWidth: 10,
    mouthHeight: 4,
    latency: '< 40ms',
    summary: 'Modo activo: Escucha con WSS bidireccional y detección de voz.',
  ),
  procesamiento(
    label: 'Procesamiento',
    hex: '#8B5CF6',
    color: NovaColors.stateProcessing,
    eyeWidth: 8,
    eyeHeight: 8,
    mouthWidth: 8,
    mouthHeight: 8,
    latency: '< 250ms',
    summary: 'Interpretando la intención y resolviendo la respuesta local.',
  ),
  ejecucion(
    label: 'Ejecución',
    hex: '#4F46E5',
    color: NovaColors.stateExecuting,
    eyeWidth: 10,
    eyeHeight: 6,
    mouthWidth: 18,
    mouthHeight: 4,
    latency: '< 500ms',
    summary: 'Ejecutando la acción solicitada en el dispositivo conectado.',
  ),
  respuesta(
    label: 'Respuesta',
    hex: '#22A7D8',
    color: NovaColors.stateResponding,
    eyeWidth: 8,
    eyeHeight: 12,
    mouthWidth: 16,
    mouthHeight: 8,
    latency: '< 80ms',
    summary: 'Respondiendo por voz con tono claro y pausado.',
  ),
  notificacion(
    label: 'Notificación',
    hex: '#F2994A',
    color: NovaColors.stateNotification,
    eyeWidth: 12,
    eyeHeight: 4,
    mouthWidth: 20,
    mouthHeight: 6,
    latency: 'inmediato',
    summary: 'Aviso contextual: hay un evento que requiere tu atención.',
  ),
  error(
    label: 'Error',
    hex: '#EF5B7A',
    color: NovaColors.stateError,
    eyeWidth: 4,
    eyeHeight: 4,
    mouthWidth: 14,
    mouthHeight: 3,
    latency: 'reintento',
    summary: 'No se pudo completar la operación; Nova intentará reconectar.',
  );

  const NovaVoiceState({
    required this.label,
    required this.hex,
    required this.color,
    required this.eyeWidth,
    required this.eyeHeight,
    required this.mouthWidth,
    required this.mouthHeight,
    required this.latency,
    required this.summary,
  });

  final String label;
  final String hex;
  final Color color;
  final double eyeWidth;
  final double eyeHeight;
  final double mouthWidth;
  final double mouthHeight;
  final String latency;
  final String summary;
}
