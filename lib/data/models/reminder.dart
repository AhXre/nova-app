import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';

/// Presentation status kept for the existing cards. The canonical backend
/// statuses are exposed by [NovaReminderStatus].
enum ReminderStatus { pending, queued, fired, snoozed, done }

enum NovaReminderStatus { pending, fired, snoozed, done }

enum NovaReminderOrigin { device, mobile, desktop }

NovaReminderOrigin novaReminderOrigin(String? value) {
  return switch (value?.toLowerCase()) {
    'device' => NovaReminderOrigin.device,
    'desktop' => NovaReminderOrigin.desktop,
    _ => NovaReminderOrigin.mobile,
  };
}

String novaReminderOriginName(NovaReminderOrigin origin) {
  return switch (origin) {
    NovaReminderOrigin.device => 'device',
    NovaReminderOrigin.mobile => 'mobile',
    NovaReminderOrigin.desktop => 'desktop',
  };
}

NovaReminderStatus novaReminderStatus(String? value) {
  return switch (value?.toLowerCase()) {
    'fired' => NovaReminderStatus.fired,
    'snoozed' => NovaReminderStatus.snoozed,
    'done' => NovaReminderStatus.done,
    _ => NovaReminderStatus.pending,
  };
}

String novaReminderStatusName(NovaReminderStatus status) {
  return switch (status) {
    NovaReminderStatus.pending => 'pending',
    NovaReminderStatus.fired => 'fired',
    NovaReminderStatus.snoozed => 'snoozed',
    NovaReminderStatus.done => 'done',
  };
}

/// Canonical reminder projection of the shared backend model. Reminders are
/// never created locally as authoritative: [id] is a client-generated UUID so
/// POST is idempotent and every mutation carries the version it was based on.
class NovaReminder {
  const NovaReminder({
    required this.id,
    required this.content,
    required this.dueAt,
    required this.version,
    required this.status,
    required this.origin,
    this.recurrence,
    this.seriesId,
    this.createdAt,
    this.updatedAt,
    this.deletedAt,
    this.fireId,
  });

  final String id;
  final String content;
  final DateTime dueAt;
  final int version;
  final NovaReminderStatus status;
  final NovaReminderOrigin origin;
  final String? recurrence;
  final String? seriesId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? deletedAt;
  final String? fireId;

  bool get isDeleted => deletedAt != null;

  bool get isPending =>
      !isDeleted && status == NovaReminderStatus.pending;

  factory NovaReminder.fromJson(Map<String, dynamic> json) {
    final rawId = (json['id'] ?? json['reminder_id'])?.toString() ?? '';
    final rawDue = json['due_at'] ?? json['snooze_until'];
    final dueAt = rawDue == null
        ? DateTime.now().toUtc()
        : (DateTime.tryParse(rawDue.toString()) ?? DateTime.now().toUtc())
            .toUtc();
    return NovaReminder(
      id: rawId,
      content: (json['content'] ?? '').toString(),
      dueAt: dueAt,
      version: int.tryParse(json['version']?.toString() ?? '') ?? 0,
      status: novaReminderStatus(json['status']?.toString()),
      origin: novaReminderOrigin(json['origin']?.toString()),
      recurrence: json['recurrence']?.toString(),
      seriesId: json['series_id']?.toString(),
      createdAt: _date(json['created_at']),
      updatedAt: _date(json['updated_at']),
      deletedAt: _date(json['deleted_at']),
      fireId: json['fire_id']?.toString(),
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  NovaReminder copyWith({
    String? id,
    String? content,
    DateTime? dueAt,
    int? version,
    NovaReminderStatus? status,
    NovaReminderOrigin? origin,
    String? recurrence,
    String? seriesId,
    bool clearSeriesId = false,
    DateTime? deletedAt,
    String? fireId,
  }) {
    return NovaReminder(
      id: id ?? this.id,
      content: content ?? this.content,
      dueAt: dueAt ?? this.dueAt,
      version: version ?? this.version,
      status: status ?? this.status,
      origin: origin ?? this.origin,
      recurrence: recurrence ?? this.recurrence,
      seriesId: clearSeriesId ? null : (seriesId ?? this.seriesId),
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      fireId: fireId ?? this.fireId,
    );
  }

  Map<String, dynamic> toCreateJson({NovaReminderOrigin? origin}) {
    return <String, dynamic>{
      'id': id,
      'content': content,
      'due_at': dueAt.toUtc().toIso8601String(),
      'recurrence': recurrence,
      'origin': novaReminderOriginName(origin ?? this.origin),
      if (seriesId != null && seriesId!.isNotEmpty) 'series_id': seriesId,
    };
  }

  Map<String, dynamic> toUpdateJson({int? expectedVersion}) {
    return <String, dynamic>{
      'content': content,
      'due_at': dueAt.toUtc().toIso8601String(),
      'recurrence': recurrence,
      'expected_version': expectedVersion ?? version,
      if (seriesId != null && seriesId!.isNotEmpty) 'series_id': seriesId,
    };
  }

  /// UI projection consumed by the shared cards and editor.
  Reminder toPresentation() {
    final source = switch (origin) {
      NovaReminderOrigin.device => 'Origen: Voz (dispositivo)',
      NovaReminderOrigin.mobile => 'Origen: Móvil',
      NovaReminderOrigin.desktop => 'Origen: Escritorio',
    };
    final icon = switch (origin) {
      NovaReminderOrigin.device => Icons.record_voice_over,
      NovaReminderOrigin.mobile => Icons.smartphone,
      NovaReminderOrigin.desktop => Icons.desktop_windows,
    };
    return Reminder(
      title: content,
      when: '${_dayLabel(dueAt)}, ${_hourLabel(dueAt)}',
      status: switch (status) {
        NovaReminderStatus.pending => ReminderStatus.pending,
        NovaReminderStatus.fired => ReminderStatus.fired,
        NovaReminderStatus.snoozed => ReminderStatus.snoozed,
        NovaReminderStatus.done => ReminderStatus.done,
      },
      source: source,
      sourceIcon: icon,
      version: 'v$version',
      fireId: fireId ?? '',
      id: id,
      dueAt: dueAt,
      versionNumber: version,
      seriesId: seriesId,
      recurrence: recurrence,
      origin: origin,
      synced: this,
    );
  }

  static String _dayLabel(DateTime value) {
    final local = value.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final difference = day.difference(today).inDays;
    if (difference == 0) return 'Hoy';
    final tomorrow = today.add(const Duration(days: 1));
    if (day == tomorrow) return 'Mañana';
    return '${_two(local.day)}/${_two(local.month)}';
  }

  static String _hourLabel(DateTime value) {
    final local = value.toLocal();
    return '${_two(local.hour)}:${_two(local.minute)}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// Client-generated UUID v4 (no extra dependency, no server round-trip).
  static String newId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

/// Presentation-only reminder. When [synced] is present the editor talks to
/// the backend through the repository; legacy instances keep the read-only
/// gallery behaviour.
class Reminder {
  const Reminder({
    required this.title,
    required this.when,
    required this.status,
    required this.source,
    required this.sourceIcon,
    required this.version,
    required this.fireId,
    this.id,
    this.dueAt,
    this.versionNumber,
    this.seriesId,
    this.recurrence,
    this.origin,
    this.synced,
  });

  final String title;
  final String when;
  final ReminderStatus status;
  final String source;
  final IconData sourceIcon;
  final String version;
  final String fireId;
  final String? id;
  final DateTime? dueAt;
  final int? versionNumber;
  final String? seriesId;
  final String? recurrence;
  final NovaReminderOrigin? origin;
  final NovaReminder? synced;

  String get statusLabel => switch (status) {
        ReminderStatus.pending => 'Pendiente',
        ReminderStatus.queued => 'En cola',
        ReminderStatus.fired => 'Disparado',
        ReminderStatus.snoozed => 'Pospuesto',
        ReminderStatus.done => 'Completado',
      };

  Color get statusColor => switch (status) {
        ReminderStatus.pending || ReminderStatus.snoozed => NovaColors.primary,
        ReminderStatus.fired => NovaColors.stateNotification,
        ReminderStatus.done => NovaColors.secondary,
        ReminderStatus.queued => NovaColors.secondary,
      };
}
