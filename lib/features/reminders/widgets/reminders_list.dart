import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_button.dart';
import '../../../data/models/reminder.dart';
import '../../../data/repository/nova_repository.dart';
import '../../../data/repository/nova_repository_scope.dart';
import '../../home/widgets/reminder_card.dart';

/// Shared filters + list used by the Reminders destination and the Home sheet.
/// The source of truth is the repository cache, filled from REST/`/sync`.
class RemindersList extends StatefulWidget {
  const RemindersList({
    super.key,
    this.onEditReminder,
    this.onCreateReminder,
    this.createLabel = 'Crear recordatorio',
    this.showCreateButton = true,
    this.selectedDay,
  });

  final ValueChanged<Reminder>? onEditReminder;
  final VoidCallback? onCreateReminder;
  final String createLabel;
  final bool showCreateButton;

  /// When set by the calendar on the Reminders destination, only occurrences
  /// of that local day are listed. The Home sheet never passes a day.
  final DateTime? selectedDay;

  @override
  State<RemindersList> createState() => _RemindersListState();
}

class _RemindersListState extends State<RemindersList> {
  int _filter = 0;

  static const List<String> _filterLabels = <String>['Todos', 'Hoy', 'Pendientes'];

  List<Reminder> _remindersFor(NovaRepository repository, int filter) {
    return repository.reminders.map((item) => item.toPresentation()).where((
      Reminder reminder,
    ) {
      final day = widget.selectedDay;
      if (day != null && !_sameDay(reminder, day)) return false;
      switch (filter) {
        case 1:
          return _isToday(reminder);
        case 2:
          return reminder.status == ReminderStatus.pending;
        default:
          return true;
      }
    }).toList();
  }

  bool _isToday(Reminder reminder) {
    final due = reminder.synced?.dueAt.toLocal();
    if (due == null) return reminder.when.contains('Hoy');
    final now = DateTime.now();
    return due.year == now.year && due.month == now.month && due.day == now.day;
  }

  bool _sameDay(Reminder reminder, DateTime day) {
    final due = reminder.synced?.dueAt.toLocal();
    if (due == null) return false;
    return due.year == day.year && due.month == day.month && due.day == day.day;
  }

  String _labelFor(NovaRepository repository, int filter) =>
      '${_filterLabels[filter]} (${_remindersFor(repository, filter).length})';

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final visible = _remindersFor(repository, _filter);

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
                    _labelFor(repository, index),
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
          child: visible.isEmpty
              ? Center(
                  key: const Key('reminders-empty'),
                  child: Padding(
                    padding: const EdgeInsets.all(NovaSpacing.md),
                    child: Text(
                      'No hay recordatorios en esta vista. Sincroniza o crea uno nuevo.',
                      textAlign: TextAlign.center,
                      style: NovaTypography.bodyMedium.copyWith(
                        color: NovaColors.muted,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NovaSpacing.margin,
                    vertical: NovaSpacing.xs,
                  ),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: NovaSpacing.sm),
                  itemBuilder: (BuildContext context, int index) {
                    final reminder = visible[index];
                    final synced = reminder.synced;
                    return ReminderCard(
                      key: Key('reminder-card-${reminder.title}'),
                      reminder: reminder,
                      completed: reminder.status == ReminderStatus.done,
                      onToggle: synced == null ||
                              reminder.status == ReminderStatus.done
                          ? () {}
                          : () => unawaited(repository.markReminderDone(synced)),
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
