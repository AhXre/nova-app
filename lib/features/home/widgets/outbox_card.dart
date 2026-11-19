import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_card.dart';

class OutboxCard extends StatelessWidget {
  const OutboxCard({super.key});

  @override
  Widget build(BuildContext context) {
    return NovaCard(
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
            child: const Icon(
              Icons.cloud_done,
              size: 18,
              color: NovaColors.primary,
            ),
          ),
          const SizedBox(width: NovaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Sincronizado • SQLite al día',
                  style: NovaTypography.labelSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Cursor #428 • Buffer vacío (0 pendientes)',
                  style: NovaTypography.caption.copyWith(color: NovaColors.muted),
                ),
              ],
            ),
          ),
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: NovaColors.primary,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
