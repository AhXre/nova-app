import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_button.dart';
import '../../../data/mock/mock_data.dart';
import '../../../data/models/reminder.dart';
import '../../home/widgets/reminder_card.dart';

/// Shared filters + list used by the Reminders destination and the Home sheet.
class RemindersList extends StatefulWidget {
  const RemindersList({
    super.key,
    this.onEditReminder,
    this.onCreateReminder,
    this.createLabel = 'Crear recordatorio',
    this.showCreateButton = true,
  });

  final ValueChanged<Reminder>? onEditReminder;
  final VoidCallback? onCreateReminder;
  final String createLabel;
  final bool showCreateButton;

  @override
  State<RemindersList> createState() => _RemindersListState();
}

class _RemindersListState extends State<RemindersList> {
  int _filter = 0;
  final Set<String> _completed = <String>{};

  static const List<String> _filterLabels = <String>['Todos', 'Hoy', 'Pendientes'];

  List<Reminder> _remindersFor(int filter) {
    return NovaMockData.reminders.where((Reminder reminder) {
      switch (filter) {
        case 1:
          return reminder.when.contains('Hoy');
        case 2:
          return reminder.status == ReminderStatus.pending;
        default:
          return true;
      }
    }).toList();
  }

  List<Reminder> get _visibleReminders => _remindersFor(_filter);

  String _labelFor(int filter) =>
      '${_filterLabels[filter]} (${_remindersFor(filter).length})';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: NovaSpacing.margin,
            ),
            itemCount: _filterLabels.length,
            separatorBuilder: (_, _) => const SizedBox(width: NovaSpacing.xs),
            itemBuilder: (BuildContext context, int index) {
              final selected = index == _filter;
              return InkWell(
                onTap: () => setState(() => _filter = index),
                borderRadius: NovaShape.pill,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: selected ? NovaColors.primary : NovaColors.mist,
                    borderRadius: NovaShape.pill,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _labelFor(index),
                    style: NovaTypography.labelSmall.copyWith(
                      color: selected ? Colors.white : NovaColors.primary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: NovaSpacing.sm),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: NovaSpacing.margin,
              vertical: NovaSpacing.xs,
            ),
            itemCount: _visibleReminders.length,
            separatorBuilder: (_, _) => const SizedBox(height: NovaSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final reminder = _visibleReminders[index];
              return ReminderCard(
                key: Key('reminder-card-${reminder.title}'),
                reminder: reminder,
                completed: _completed.contains(reminder.title),
                onToggle: () => setState(() {
                  if (_completed.contains(reminder.title)) {
                    _completed.remove(reminder.title);
                  } else {
                    _completed.add(reminder.title);
                  }
                }),
                onTap: widget.onEditReminder == null
                    ? null
                    : () => widget.onEditReminder!(reminder),
              );
            },
          ),
        ),
        if (widget.showCreateButton) ...<Widget>[
          const SizedBox(height: NovaSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NovaSpacing.margin),
            child: NovaButton(
              label: widget.createLabel,
              icon: Icons.add_circle,
              onPressed: widget.onCreateReminder,
            ),
          ),
        ],
      ],
    );
  }
}
