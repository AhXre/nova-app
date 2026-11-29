import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_shape.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_icon_button.dart';
import '../../../data/models/reminder.dart';
import '../../../data/repository/nova_repository_scope.dart';
import '../../reminders/widgets/reminders_list.dart';

class RemindersSheet extends StatelessWidget {
  const RemindersSheet({this.onOpenEditor, super.key});

  /// Opens the editor sub-page after closing the sheet.
  final ValueChanged<Reminder?>? onOpenEditor;

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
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
                        '${repository.reminders.length} activos',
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
              Expanded(
                child: RemindersList(
                  onEditReminder: onOpenEditor == null
                      ? null
                      : (reminder) {
                          Navigator.of(context).pop();
                          onOpenEditor!(reminder);
                        },
                  onCreateReminder: onOpenEditor == null
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          onOpenEditor!(null);
                        },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
