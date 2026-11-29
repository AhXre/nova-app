import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_button.dart';
import '../../../core/widgets/nova_card.dart';
import '../../../core/widgets/nova_face.dart';
import '../../../core/widgets/nova_state_tile.dart';
import '../../../data/models/nova_voice_state.dart';

class VoiceCard extends StatelessWidget {
  const VoiceCard({
    required this.deviceState,
    required this.previewState,
    required this.onPreviewChanged,
    required this.onOpenHistory,
    super.key,
  });

  /// Authoritative state mirrored from `device.state` / `PairedDevice.voiceState`.
  /// `null` means the backend has not reported a state yet; the card then shows
  /// a neutral face labelled as "sin datos" instead of pretending it is live.
  final NovaVoiceState? deviceState;

  /// Local-only selection for the seven-state demo gallery.
  final NovaVoiceState previewState;

  /// Changes only [previewState]. It never publishes `state.changed`, calls
  /// `PATCH /devices/me/state` or alters the live face.
  final ValueChanged<NovaVoiceState> onPreviewChanged;

  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final liveState = deviceState;

    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.lg),
      child: Column(
        children: <Widget>[
          Semantics(
            container: true,
            label: liveState == null
                ? 'Estado real del dispositivo desconocido'
                : 'Estado real del dispositivo: ${liveState.label}',
            child: Column(
              children: <Widget>[
                NovaFace(
                  key: const Key('voice-live-face'),
                  state: liveState ?? NovaVoiceState.espera,
                ),
                const SizedBox(height: NovaSpacing.xs),
                Text(
                  liveState == null
                      ? 'Estado real: sin datos del dispositivo'
                      : 'Estado real: ${liveState.label}',
                  style: NovaTypography.labelSmall.copyWith(
                    color: NovaColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: NovaSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 384),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: NovaSpacing.margin,
                vertical: NovaSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: NovaColors.mist,
                borderRadius: NovaShape.control,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.record_voice_over,
                        size: 16,
                        color: NovaColors.primary,
                      ),
                      const SizedBox(width: NovaSpacing.xs),
                      Text(
                        'Audio en directo',
                        style: NovaTypography.labelSmall.copyWith(
                          color: NovaColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: NovaSpacing.xs),
                  Text(
                    '«Oye Nova, recuérdame llamar al dentista mañana a las 5»',
                    style: NovaTypography.titleMedium.copyWith(
                      fontStyle: FontStyle.italic,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: NovaSpacing.sm),
                  NovaButton(
                    key: const Key('voice-history-button'),
                    label: 'Ver historial de conversación',
                    icon: Icons.chat_bubble_outline,
                    variant: NovaButtonVariant.subtle,
                    height: 40,
                    onPressed: onOpenHistory,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: NovaSpacing.lg),
          _StateMatrix(state: previewState, onPreviewChanged: onPreviewChanged),
          const SizedBox(height: NovaSpacing.md),
          _StateDetail(state: previewState),
        ],
      ),
    );
  }
}

class _StateMatrix extends StatelessWidget {
  const _StateMatrix({required this.state, required this.onPreviewChanged});

  final NovaVoiceState state;
  final ValueChanged<NovaVoiceState> onPreviewChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'GALERÍA DE ESTADOS',
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.muted,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: NovaColors.mist,
                borderRadius: NovaShape.pill,
              ),
              child: Text(
                '7 canónicos',
                style: NovaTypography.caption.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Vista previa — no cambia el estado del dispositivo',
          style: NovaTypography.caption.copyWith(color: NovaColors.primary),
        ),
        const SizedBox(height: 2),
        Text(
          'Toca una cara para verla en detalle',
          style: NovaTypography.caption.copyWith(color: NovaColors.muted),
        ),
        const SizedBox(height: NovaSpacing.sm),
        GridView.count(
          key: const Key('voice-preview-gallery'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisExtent: 80,
          crossAxisSpacing: NovaSpacing.xs,
          mainAxisSpacing: NovaSpacing.xs,
          children: <Widget>[
            for (final item in NovaVoiceState.values)
              NovaStateTile(
                key: Key('voice-preview-tile-${item.name}'),
                state: item,
                selected: item == state,
                onTap: () => onPreviewChanged(item),
              ),
            Container(
              decoration: BoxDecoration(
                color: NovaColors.mist,
                borderRadius: NovaShape.control,
              ),
              alignment: Alignment.center,
              child: Text(
                '7 / 7',
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StateDetail extends StatelessWidget {
  const _StateDetail({required this.state});

  final NovaVoiceState state;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('voice-preview-detail'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NovaColors.mist,
        borderRadius: NovaShape.control,
        border: Border.all(color: NovaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: state.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: NovaSpacing.xs),
              Text(
                'Vista previa',
                style: NovaTypography.caption.copyWith(color: NovaColors.muted),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: NovaColors.surface,
                  borderRadius: NovaShape.pill,
                ),
                child: Text(
                  state.hex,
                  style: NovaTypography.mono.copyWith(fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.xs),
          Row(
            children: <Widget>[
              Text(state.label, style: NovaTypography.headlineMedium),
              const SizedBox(width: NovaSpacing.xs),
              Flexible(
                child: Text(
                  '• latencia ${state.latency}',
                  style: NovaTypography.caption.copyWith(color: NovaColors.muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(state.summary, style: NovaTypography.bodyMedium),
        ],
      ),
    );
  }
}
