import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../data/models/reminder.dart';
import '../../data/repository/nova_repository_scope.dart';
import 'widgets/reminders_list.dart';

/// Fourth shell destination: browse a local calendar, filter reminders and
/// open the editor sub-page. The shared list never becomes a fifth destination.
class RemindersPage extends StatefulWidget {
  const RemindersPage({required this.onEditReminder, super.key});

  final ValueChanged<Reminder?> onEditReminder;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  DateTime? _selectedDay;

  static const List<String> _weekdayLetters = <String>[
    'L', 'M', 'X', 'J', 'V', 'S', 'D',
  ];

  List<DateTime> _weekAround(DateTime anchor) {
    final today = DateTime(anchor.year, anchor.month, anchor.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return <DateTime>[
      for (var offset = 0; offset < 7; offset++)
        monday.add(Duration(days: offset)),
    ];
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final today = DateTime.now();
    final days = _weekAround(_selectedDay ?? today);
    final count = _selectedDay == null
        ? repository.reminders.length
        : repository.remindersOn(_selectedDay!).length;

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
        Text('Calendario', style: NovaTypography.titleMedium),
        const SizedBox(height: NovaSpacing.xs),
        SizedBox(
          height: 64,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: NovaSpacing.margin),
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: NovaSpacing.xs),
            itemBuilder: (BuildContext context, int index) {
              final day = days[index];
              final selected = _selectedDay != null && _sameDay(day, _selectedDay!);
              final isToday = _sameDay(day, today);
              return InkWell(
                key: Key('calendar-day-${day.year}-${day.month}-${day.day}'),
                onTap: () => setState(() {
                  _selectedDay = selected ? null : day;
                }),
                borderRadius: NovaShape.control,
                child: Container(
                  width: 52,
                  decoration: BoxDecoration(
                    color: selected ? NovaColors.primary : NovaColors.mist,
                    borderRadius: NovaShape.control,
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        _weekdayLetters[day.weekday - 1],
                        style: NovaTypography.caption.copyWith(
                          color: selected ? Colors.white : NovaColors.muted,
                        ),
                      ),
                      Text(
                        '${day.day}',
                        style: NovaTypography.titleMedium.copyWith(
                          color: selected ? Colors.white : NovaColors.ink,
                          decoration: isToday && !selected
                              ? TextDecoration.underline
                              : TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_selectedDay != null) ...<Widget>[
          const SizedBox(height: NovaSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NovaSpacing.margin),
            child: Row(
              children: <Widget>[
                Text(
                  'Día seleccionado: ${_selectedDay!.day}/${_selectedDay!.month} '
                  '($count)',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.primary,
                  ),
                ),
                const Spacer(),
                InkWell(
                  key: const Key('calendar-clear'),
                  onTap: () => setState(() => _selectedDay = null),
                  child: Text(
                    'Ver todos',
                    style: NovaTypography.labelSmall.copyWith(
                      color: NovaColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: NovaSpacing.sm),
        SizedBox(
          height: 520,
          child: RemindersList(
            key: const Key('reminders-list'),
            onEditReminder: widget.onEditReminder,
            onCreateReminder: () => widget.onEditReminder(null),
            createLabel: 'Nuevo recordatorio',
            selectedDay: _selectedDay,
          ),
        ),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          '$count recordatorio(s) sincronizados • móvil, escritorio y dispositivo',
          style: NovaTypography.caption.copyWith(color: NovaColors.muted),
        ),
      ],
    );
  }
}
