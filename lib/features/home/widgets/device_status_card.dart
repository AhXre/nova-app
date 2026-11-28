import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_button.dart';
import '../../../core/widgets/nova_card.dart';
import '../../../core/widgets/nova_status_pill.dart';
import '../../../data/models/paired_device.dart';
import '../../../data/repository/nova_repository_scope.dart';

class DeviceStatusCard extends StatelessWidget {
  const DeviceStatusCard({this.device, this.onOpenPairing, super.key});

  /// Optional override for previews/tests; normally read from the repository.
  final PairedDevice? device;
  final VoidCallback? onOpenPairing;

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.maybeOf(context);
    final current = device ?? repository?.devices.firstOrNull;
    final state = current?.voiceState;
    final online = current?.isOnline() ?? false;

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
                    Flexible(
                      child: Text(
                        current?.name ?? 'Sin dispositivo vinculado',
                        style: NovaTypography.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _Dot(
                      color: current == null
                          ? NovaColors.muted
                          : (online ? NovaColors.primary : NovaColors.muted),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        current?.appVersion ?? 'Aún sin emparejar',
                        style: NovaTypography.caption,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  current == null
                      ? 'El estado en vivo aparecerá aquí tras el emparejamiento.'
                      : 'Última conexión: ${current.seenLabel}'
                          '${repository != null && !repository.isOnline ? ' • sin conexión local' : ''}',
                  style: NovaTypography.caption.copyWith(color: NovaColors.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: NovaSpacing.xs),
                NovaStatusPill(
                  label: state?.label ?? current?.lastState ?? 'Sin estado',
                  color: state?.color ?? NovaColors.muted,
                ),
                if (current == null && onOpenPairing != null) ...<Widget>[
                  const SizedBox(height: NovaSpacing.sm),
                  NovaButton(
                    key: const Key('device-status-pair'),
                    label: 'Vincular dispositivo',
                    icon: Icons.qr_code_scanner,
                    height: 40,
                    onPressed: onOpenPairing,
                  ),
                ],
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
