import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_icon_button.dart';
import '../../data/models/reminder.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';

/// Real reminder editor. Every save/delete goes through the repository (REST
/// when online, outbox when offline); the 409 flow is always user-driven.
class EditorPage extends StatefulWidget {
  const EditorPage({this.reminder, this.onBack, super.key});

  /// Null means a new reminder; otherwise its content/date/time are prefilled.
  final Reminder? reminder;
  final VoidCallback? onBack;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late final TextEditingController _contentController;
  late DateTime _dueAt;
  late String _dateLabel;
  late String _timeLabel;
  late NovaReminder? _synced;
  int _strategy = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    _synced = reminder?.synced;
    _dueAt = _synced?.dueAt ?? _parseWhen(reminder?.when);
    _dateLabel = _formatDate(_dueAt);
    _timeLabel = _formatTime(_dueAt);
    _contentController = TextEditingController(text: reminder?.title ?? '');
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueAt,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueAt = DateTime(
              picked.year, picked.month, picked.day, _dueAt.hour, _dueAt.minute)
          .toUtc();
      _dateLabel = _formatDate(_dueAt);
    });
  }

  Future<void> _pickTime() async {
    final local = _dueAt.toLocal();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: local.hour, minute: local.minute),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueAt = DateTime(local.year, local.month, local.day, picked.hour,
              picked.minute)
          .toUtc();
      _timeLabel = _formatTime(_dueAt);
    });
  }

  Future<void> _save(NovaRepository repository) async {
    if (_saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final current = _synced;
      if (current != null && repository.hasReminder(current.id)) {
        await repository.updateReminder(
          current,
          content: _contentController.text,
          dueAt: _dueAt,
          recurrence: current.recurrence,
          seriesId: current.seriesId,
        );
      } else {
        await repository.createReminder(
          content: _contentController.text,
          dueAt: _dueAt,
          recurrence: _synced?.recurrence,
          seriesId: _synced?.seriesId,
          id: _synced?.id,
        );
      }
      if (!mounted) return;
      messenger?.showSnackBar(
        const SnackBar(
          key: Key('reminder-saved-notice'),
          content: Text('Recordatorio guardado y sincronizado.'),
        ),
      );
      widget.onBack?.call();
    } on Object catch (error) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          key: const Key('reminder-error-notice'),
          content: Text('No se pudo guardar: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(NovaRepository repository) async {
    final current = _synced;
    if (current == null || !repository.hasReminder(current.id)) {
      widget.onBack?.call();
      return;
    }
    await repository.deleteReminder(current);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        key: Key('reminder-deleted-notice'),
        content: Text('Recordatorio borrado (tombstone).'),
      ),
    );
    widget.onBack?.call();
  }

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final notice = repository.reminderNotice;
    final originLabel = switch (widget.reminder?.origin) {
      NovaReminderOrigin.desktop => 'Escritorio',
      NovaReminderOrigin.device => 'Voz (dispositivo)',
      _ => 'Móvil (Flutter App)',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(
          reminder: widget.reminder,
          originLabel: originLabel,
          onBack: widget.onBack ?? () {},
        ),
        const SizedBox(height: NovaSpacing.md),
        _ContentCard(
          controller: _contentController,
          dateLabel: _dateLabel,
          timeLabel: _timeLabel,
          onDateTap: _pickDate,
          onTimeTap: _pickTime,
        ),
        const SizedBox(height: NovaSpacing.md),
        _ConflictCard(
          strategy: _strategy,
          version: _synced?.version ?? 0,
          notice: notice,
          onChanged: (int value) => setState(() => _strategy = value),
        ),
        if (notice != null) ...<Widget>[
          const SizedBox(height: NovaSpacing.sm),
          Container(
            key: const Key('reminder-conflict-notice'),
            padding: const EdgeInsets.all(NovaSpacing.md),
            decoration: BoxDecoration(
              color: NovaColors.errorContainer,
              borderRadius: NovaShape.medium,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  notice,
                  style: NovaTypography.bodyMedium.copyWith(
                    color: NovaColors.onErrorContainer,
                  ),
                ),
                if (repository.hasPendingReminderRetry) ...<Widget>[
                  const SizedBox(height: NovaSpacing.xs),
                  NovaButton(
                    key: const Key('reminder-retry'),
                    label: 'Reintentar cambios locales',
                    icon: Icons.replay,
                    onPressed: () => unawaited(
                      repository.retryReminderMutation(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: NovaSpacing.lg),
        NovaButton(
          key: const Key('reminder-save'),
          label: 'Guardar recordatorio',
          icon: Icons.save,
          onPressed: _saving ? null : () => unawaited(_save(repository)),
        ),
        const SizedBox(height: NovaSpacing.xs),
        if (_synced != null && repository.hasReminder(_synced!.id))
          NovaButton(
            key: const Key('reminder-delete'),
            label: 'Eliminar recordatorio (Crear Tombstone)',
            icon: Icons.delete_outline,
            variant: NovaButtonVariant.destructive,
            onPressed: () => unawaited(_delete(repository)),
          ),
      ],
    );
  }
}

DateTime _parseWhen(String? value) {
  final now = DateTime.now();
  if (value == null || value.trim().isEmpty) {
    return DateTime(now.year, now.month, now.day, 17).toUtc();
  }
  final parts = value.split(',');
  final time = parts.length > 1 ? parts.last.trim() : '17:00';
  final bits = time.split(':');
  final hour = int.tryParse(bits.isNotEmpty ? bits.first : '') ?? 17;
  final minute = int.tryParse(bits.length > 1 ? bits[1] : '') ?? 0;
  final date = parts.first.trim();
  var day = DateTime(now.year, now.month, now.day);
  if (date == 'Mañana') {
    day = day.add(const Duration(days: 1));
  } else if (date.contains('/')) {
    final pieces = date.split('/');
    if (pieces.length == 2) {
      day = DateTime(now.year, int.tryParse(pieces[1]) ?? now.month,
          int.tryParse(pieces[0]) ?? now.day);
    }
  }
  return DateTime(day.year, day.month, day.day, hour, minute).toUtc();
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  if (day == today) return 'Hoy';
  if (day == today.add(const Duration(days: 1))) return 'Mañana';
  return '${_two(local.day)}/${_two(local.month)}';
}

String _formatTime(DateTime value) {
  final local = value.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');

class _Header extends StatelessWidget {
  const _Header({
    required this.reminder,
    required this.originLabel,
    required this.onBack,
  });

  final Reminder? reminder;
  final String originLabel;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        NovaIconButton(
          icon: Icons.arrow_back,
          label: 'Volver a lista',
          onPressed: onBack,
          size: 22,
        ),
        const SizedBox(width: NovaSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Recordatorios',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right,
                    size: 12,
                    color: NovaColors.muted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Editar',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                reminder == null
                    ? 'Nuevo recordatorio'
                    : 'Editar recordatorio',
                style: NovaTypography.headlineMedium,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: NovaColors.mist,
            borderRadius: NovaShape.pill,
          ),
          child: Text(
            originLabel,
            style: NovaTypography.labelSmall.copyWith(
              color: NovaColors.secondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.controller,
    required this.dateLabel,
    required this.timeLabel,
    required this.onDateTap,
    required this.onTimeTap,
  });

  final TextEditingController controller;
  final String dateLabel;
  final String timeLabel;
  final VoidCallback onDateTap;
  final VoidCallback onTimeTap;

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Contenido del recordatorio',
                style: NovaTypography.titleMedium,
              ),
              const Spacer(),
              Text(
                'Requerido',
                style: NovaTypography.caption.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Stack(
            children: <Widget>[
              TextField(
                key: const Key('reminder-content-field'),
                controller: controller,
                style: NovaTypography.titleMedium,
                decoration: InputDecoration(
                  hintText: 'Ej: Tomar medicamento o llamar al dentista',
                  hintStyle: NovaTypography.bodyMedium.copyWith(
                    color: NovaColors.muted,
                  ),
                  filled: true,
                  fillColor: NovaColors.surface,
                  contentPadding: const EdgeInsets.only(
                    left: NovaSpacing.md,
                    right: 56,
                    top: 16,
                    bottom: 16,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: NovaShape.medium,
                    borderSide: const BorderSide(color: NovaColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: NovaShape.medium,
                    borderSide: const BorderSide(
                      color: NovaColors.primary,
                      width: 2,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 10,
                top: 8,
                child: NovaIconButton(
                  icon: Icons.mic,
                  label: 'Dictar por voz',
                  onPressed: () {},
                  color: NovaColors.primary,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: _ReadonlyField(
                  label: 'Fecha',
                  value: dateLabel,
                  icon: Icons.calendar_today,
                  onTap: onDateTap,
                ),
              ),
              const SizedBox(width: NovaSpacing.sm),
              Expanded(
                child: _ReadonlyField(
                  label: 'Hora',
                  value: timeLabel,
                  icon: Icons.schedule,
                  onTap: onTimeTap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadonlyField extends StatelessWidget {
  const _ReadonlyField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: NovaShape.medium,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: NovaColors.mist,
          borderRadius: NovaShape.medium,
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: NovaColors.primary),
            const SizedBox(width: NovaSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  label,
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
                Text(value, style: NovaTypography.labelSmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard({
    required this.strategy,
    required this.version,
    required this.notice,
    required this.onChanged,
  });

  final int strategy;
  final int version;
  final String? notice;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return NovaCard(
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.call_split,
                size: 20,
                color: NovaColors.secondary,
              ),
              const SizedBox(width: NovaSpacing.xs),
              Text('Resolución de conflictos', style: NovaTypography.titleMedium),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: NovaColors.secondaryContainer,
              borderRadius: NovaShape.pill,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: NovaColors.secondary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Última versión aceptada por servidor prevalece',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: NovaSpacing.sm),
          _RadioRow(
            title: 'Mantener versión servidor',
            subtitle: 'v$version — versión actual compartida',
            selected: strategy == 0,
            onTap: () => onChanged(0),
          ),
          const SizedBox(height: NovaSpacing.xs),
          _RadioRow(
            title: 'Sobrescribir con cambios locales',
            subtitle: notice == null
                ? 'Sin cambios pendientes de reintento'
                : 'Cambio local en espera de confirmación',
            selected: strategy == 1,
            onTap: () => onChanged(1),
          ),
        ],
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: NovaShape.control,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? NovaColors.mist : NovaColors.mist.withValues(alpha:0.5),
          borderRadius: NovaShape.control,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? NovaColors.primary : NovaColors.border,
            ),
            const SizedBox(width: NovaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: NovaTypography.labelLarge),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
