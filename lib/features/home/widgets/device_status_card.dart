import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_card.dart';
import '../../../core/widgets/nova_status_pill.dart';

class DeviceStatusCard extends StatelessWidget {
  const DeviceStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: NovaColors.mist,
              borderRadius: NovaShape.control,
            ),
            child: const Icon(
              Icons.developer_board,
              size: 22,
              color: NovaColors.primary,
            ),
          ),
          const SizedBox(width: NovaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('Nova Sala', style: NovaTypography.titleMedium),
                    const SizedBox(width: 6),
                    const _Dot(color: NovaColors.primary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Raspberry Pi 5',
                        style: NovaTypography.caption,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'WSS seguro • wss://nova-local.lan:8443',
                  style: NovaTypography.caption.copyWith(color: NovaColors.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: NovaSpacing.xs),
                const NovaStatusPill(
                  label: 'Procesamiento',
                  color: NovaColors.stateProcessing,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
