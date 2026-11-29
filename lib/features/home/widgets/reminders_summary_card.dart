import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_card.dart';
import '../../../data/repository/nova_repository_scope.dart';

class RemindersSummaryCard extends StatelessWidget {
  const RemindersSummaryCard({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final reminders = repository.reminders;
    final pending = repository.pendingReminderCount;
    final today = DateTime.now();
    final todayCount = repository.remindersOn(today).length;

    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: NovaShape.card,
          child: Row(
            children: <Widget>[
              Stack(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: NovaColors.mist,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_active,
                      size: 20,
                      color: NovaColors.primary,
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: NovaColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        '3',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: NovaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Recordatorios pendientes',
                      style: NovaTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$pending pendientes • $todayCount para hoy '
                      '($reminders.length en total)',
                      style: NovaTypography.caption.copyWith(
                        color: NovaColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NovaSpacing.xs),
              Text(
                'Ver todos',
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.primary,
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: NovaColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
