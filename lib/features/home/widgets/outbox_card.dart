import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_card.dart';
import '../../../data/repository/nova_repository_scope.dart';

class OutboxCard extends StatelessWidget {
  const OutboxCard({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.maybeOf(context);
    final pending = repository?.pendingCount ?? 0;
    final online = repository?.isOnline ?? true;
    final title = !online
        ? 'Sin conexión • ${pending > 0 ? 'Cambios pendientes' : 'outbox local'}'
        : (pending > 0
            ? 'Cambios pendientes ($pending)'
            : 'Sincronizado • SQLite al día');
    final subtitle = pending > 0
        ? '$pending operación(es) en la bandeja de salida'
        : 'Buffer vacío (0 pendientes)';
    final color = pending > 0 || !online ? NovaColors.secondary : NovaColors.primary;

    return NovaCard(
      key: const Key('outbox-card'),
      padding: const EdgeInsets.symmetric(
        horizontal: NovaSpacing.margin,
        vertical: NovaSpacing.sm,
      ),
      color: NovaColors.mist,
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: NovaColors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              online ? Icons.cloud_done : Icons.cloud_off,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: NovaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: NovaTypography.labelSmall),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: NovaTypography.caption.copyWith(color: NovaColors.muted),
                ),
              ],
            ),
          ),
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ],
      ),
    );
  }
}
