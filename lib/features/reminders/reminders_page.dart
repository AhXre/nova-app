import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/reminder.dart';
import 'widgets/reminders_list.dart';

/// Fourth shell destination: browse reminders and open the editor sub-page.
class RemindersPage extends StatelessWidget {
  const RemindersPage({required this.onEditReminder, super.key});

  final ValueChanged<Reminder?> onEditReminder;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Recordatorios', style: NovaTypography.headlineLarge),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          'Consulta, filtra y edita los recordatorios compartidos entre el '
          'dispositivo, el móvil y el escritorio.',
          style: NovaTypography.bodyMedium.copyWith(color: NovaColors.muted),
        ),
        const SizedBox(height: NovaSpacing.md),
        SizedBox(
          height: 520,
          child: RemindersList(
            key: const Key('reminders-list'),
            onEditReminder: onEditReminder,
            onCreateReminder: () => onEditReminder(null),
            createLabel: 'Nuevo recordatorio',
          ),
        ),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          '${NovaMockData.reminders.length} recordatorio(s) de ejemplo • '
          'la persistencia real pertenece a otro epic.',
          style: NovaTypography.caption.copyWith(color: NovaColors.muted),
        ),
      ],
    );
  }
}
