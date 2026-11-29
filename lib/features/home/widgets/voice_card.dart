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
    required this.state,
    required this.onStateChanged,
    required this.onOpenHistory,
    super.key,
  });

  final NovaVoiceState state;
  final ValueChanged<NovaVoiceState> onStateChanged;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.lg),
      child: Column(
        children: <Widget>[
          NovaFace(state: state),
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
          _StateMatrix(state: state, onStateChanged: onStateChanged),
          const SizedBox(height: NovaSpacing.md),
          _StateDetail(state: state),
        ],
      ),
    );
  }
}

class _StateMatrix extends StatelessWidget {
  const _StateMatrix({required this.state, required this.onStateChanged});

  final NovaVoiceState state;
  final ValueChanged<NovaVoiceState> onStateChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'ESTADOS DEL SISTEMA',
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
                style: NovaTypography.caption.copyWith(color: NovaColors.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Toca una cara para cambiar', style: NovaTypography.caption),
        const SizedBox(height: NovaSpacing.sm),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 4,
          mainAxisExtent: 80,
          crossAxisSpacing: NovaSpacing.xs,
          mainAxisSpacing: NovaSpacing.xs,
          children: <Widget>[
            for (final item in NovaVoiceState.values)
              NovaStateTile(
                state: item,
                selected: item == state,
                onTap: () => onStateChanged(item),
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
                'Estado actual',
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
