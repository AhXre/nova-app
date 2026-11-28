import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_card.dart';
import '../../../core/widgets/nova_icon_button.dart';
import '../../../core/widgets/nova_status_pill.dart';
import '../../../data/models/reminder.dart';

class ReminderCard extends StatelessWidget {
  const ReminderCard({
    required this.reminder,
    required this.completed,
    required this.onToggle,
    this.onTap,
    super.key,
  });

  final Reminder reminder;
  final bool completed;
  final VoidCallback onToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              NovaIconButton(
                icon:
                    completed ? Icons.check_box : Icons.check_box_outline_blank,
                label: completed
                    ? 'Marcar recordatorio como pendiente'
                    : 'Completar recordatorio',
                onPressed: onToggle,
                color: NovaColors.primary,
                size: 22,
              ),
              const SizedBox(width: NovaSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      reminder.title,
                      style: NovaTypography.titleMedium.copyWith(
                        decoration: completed ? TextDecoration.lineThrough : null,
                        color: completed ? NovaColors.muted : NovaColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.schedule,
                          size: 14,
                          color: NovaColors.muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          reminder.when,
                          style: NovaTypography.caption.copyWith(
                            color: NovaColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: NovaSpacing.xs),
                    NovaStatusPill(
                      label: reminder.statusLabel,
                      color: reminder.statusColor,
                    ),
                  ],
                ),
              ),
              NovaIconButton(
                icon: Icons.more_vert,
                label: 'Más opciones',
                onPressed: () {},
                color: NovaColors.muted,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: NovaColors.mist,
              borderRadius: NovaShape.checkbox,
            ),
            child: Row(
              children: <Widget>[
                Icon(reminder.sourceIcon, size: 14, color: NovaColors.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    reminder.source,
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: NovaSpacing.xs),
                Text(
                  reminder.version,
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  reminder.fireId,
                  style: NovaTypography.mono.copyWith(fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: 'Editar ${reminder.title}',
      child: InkWell(
        onTap: onTap,
        borderRadius: NovaShape.medium,
        child: card,
      ),
    );
  }
}
