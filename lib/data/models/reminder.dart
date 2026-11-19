import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';

enum ReminderStatus { pending, queued }

class Reminder {
  const Reminder({
    required this.title,
    required this.when,
    required this.status,
    required this.source,
    required this.sourceIcon,
    required this.version,
    required this.fireId,
  });

  final String title;
  final String when;
  final ReminderStatus status;
  final String source;
  final IconData sourceIcon;
  final String version;
  final String fireId;

  String get statusLabel =>
      status == ReminderStatus.pending ? 'Pendiente' : 'En cola';

  Color get statusColor =>
      status == ReminderStatus.pending
          ? NovaColors.primary
          : NovaColors.secondary;
}
