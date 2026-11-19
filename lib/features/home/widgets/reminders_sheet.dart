import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_button.dart';
import '../../../core/widgets/nova_icon_button.dart';
import '../../../data/mock/mock_data.dart';
import '../../../data/models/reminder.dart';
import 'reminder_card.dart';

class RemindersSheet extends StatefulWidget {
  const RemindersSheet({super.key});

  @override
  State<RemindersSheet> createState() => _RemindersSheetState();
}

class _RemindersSheetState extends State<RemindersSheet> {
  int _filter = 0;
  final Set<int> _completed = <int>{};

  static const List<String> _filters = <String>[
    'Todos (3)',
    'Hoy (2)',
    'Pendientes (1)',
  ];

  List<Reminder> get _visibleReminders {
    return NovaMockData.reminders.where((Reminder reminder) {
      switch (_filter) {
        case 1:
          return reminder.when.contains('Hoy');
        case 2:
          return reminder.status == ReminderStatus.pending;
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Container(
        decoration: BoxDecoration(
          color: NovaColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: const Border(
            top: BorderSide(color: NovaColors.border, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: NovaColors.border,
                  borderRadius: NovaShape.pill,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  NovaSpacing.margin,
                  NovaSpacing.md,
                  NovaSpacing.md,
                  NovaSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    Text('Recordatorios', style: NovaTypography.headlineMedium),
                    const SizedBox(width: NovaSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: NovaColors.mist,
                        borderRadius: NovaShape.pill,
                      ),
                      child: Text(
                        '3 activos',
                        style: NovaTypography.caption.copyWith(
                          color: NovaColors.primary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    NovaIconButton(
                      icon: Icons.close,
                      label: 'Cerrar recordatorios',
                      onPressed: () => Navigator.of(context).pop(),
                      size: 20,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: NovaSpacing.margin,
                  ),
                  itemCount: _filters.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: NovaSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final selected = index == _filter;
                    return InkWell(
                      onTap: () => setState(() => _filter = index),
                      borderRadius: NovaShape.pill,
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: selected
                              ? NovaColors.primary
                              : NovaColors.mist,
                          borderRadius: NovaShape.pill,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _filters[index],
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
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: NovaSpacing.sm),
                  itemBuilder: (BuildContext context, int index) {
                    final reminder = _visibleReminders[index];
                    final originalIndex = NovaMockData.reminders.indexOf(reminder);
                    return ReminderCard(
                      reminder: reminder,
                      completed: _completed.contains(originalIndex),
                      onToggle: () => setState(() {
                        if (_completed.contains(originalIndex)) {
                          _completed.remove(originalIndex);
                        } else {
                          _completed.add(originalIndex);
                        }
                      }),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(NovaSpacing.margin),
                child: NovaButton(
                  label: 'Crear recordatorio',
                  icon: Icons.add_circle,
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
