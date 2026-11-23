import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../config/nova_api_config.dart';

/// Validates an IANA zone name with the same tz database the backend uses.
bool isValidTimeZone(String name) {
  if (name.isEmpty || !RegExp(r'^[A-Za-z0-9_+\-/]+$').hasMatch(name)) {
    return false;
  }
  try {
    tzdata.initializeTimeZones();
    tz.getLocation(name);
    return true;
  } on Object {
    return false;
  }
}

/// IANA validation hook, injectable in widget tests.
typedef NovaTimeZoneValidator = bool Function(String value);

class QuietHours {
  const QuietHours({required this.start, required this.end});

  final String start;
  final String end;

  factory QuietHours.fromJson(Map<String, dynamic> json) {
    return QuietHours(
      start: (json['start'] ?? '22:00').toString(),
      end: (json['end'] ?? '07:00').toString(),
    );
  }

  static bool isClockTime(String value) {
    if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(value)) return false;
    final parts = value.split(':');
    final hour = int.tryParse(parts.first);
    final minute = int.tryParse(parts.last);
    return hour != null &&
        minute != null &&
        hour >= 0 &&
        hour <= 23 &&
        minute >= 0 &&
        minute <= 59;
  }

  bool get isValid => isClockTime(start) && isClockTime(end);

  /// Overnight ranges (e.g. 22:00–07:00) are valid configuration.
  bool get crossesMidnight => isValid && start.compareTo(end) > 0;

  Map<String, dynamic> toJson() => <String, dynamic>{'start': start, 'end': end};

  @override
  String toString() => '$start–$end';
}

/// Full replacement payload for `GET/PUT /api/v1/settings`.
class NovaAssistantSettings {
  const NovaAssistantSettings({
    required this.assistantName,
    required this.voice,
    required this.timezone,
    required this.origin,
    this.quietHours,
    this.userId,
    this.version = 0,
    this.updatedAt,
  });

  final String assistantName;
  final String voice;
  final String timezone;
  final NovaOrigin origin;
  final QuietHours? quietHours;
  final String? userId;
  final int version;
  final String? updatedAt;

  factory NovaAssistantSettings.defaults(NovaOrigin origin) {
    return NovaAssistantSettings(
      assistantName: 'Nova',
      voice: 'es-ES-piper',
      timezone: 'America/Mexico_City',
      origin: origin,
    );
  }

  factory NovaAssistantSettings.fromJson(Map<String, dynamic> json) {
    final rawQuietHours = json['quiet_hours'];
    return NovaAssistantSettings(
      userId: json['user_id']?.toString(),
      assistantName: (json['assistant_name'] ?? 'Nova').toString(),
      voice: (json['voice'] ?? 'es-ES-piper').toString(),
      quietHours: rawQuietHours is Map<String, dynamic>
          ? QuietHours.fromJson(rawQuietHours)
          : null,
      timezone: (json['timezone'] ?? 'America/Mexico_City').toString(),
      origin: NovaOrigin.parse(json['origin']?.toString()),
      version: int.tryParse(json['version']?.toString() ?? '') ?? 0,
      updatedAt: json['updated_at']?.toString(),
    );
  }

  NovaAssistantSettings copyWith({
    String? assistantName,
    String? voice,
    String? timezone,
    NovaOrigin? origin,
    QuietHours? quietHours,
    bool clearQuietHours = false,
    String? userId,
    int? version,
    String? updatedAt,
  }) {
    return NovaAssistantSettings(
      assistantName: assistantName ?? this.assistantName,
      voice: voice ?? this.voice,
      timezone: timezone ?? this.timezone,
      origin: origin ?? this.origin,
      quietHours: clearQuietHours ? null : (quietHours ?? this.quietHours),
      userId: userId ?? this.userId,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'assistant_name': assistantName.trim(),
        'voice': voice.trim(),
        'quiet_hours': quietHours?.toJson(),
        'timezone': timezone.trim(),
        'origin': origin.wireValue,
      };

  String? validationError([NovaTimeZoneValidator? validator]) {
    if (assistantName.trim().isEmpty) return 'Escribe el nombre del asistente.';
    if (voice.trim().isEmpty) return 'Selecciona una voz.';
    if (quietHours != null && !quietHours!.isValid) {
      return 'El horario silencioso debe usar el formato HH:MM.';
    }
    if (!(validator ?? isValidTimeZone)(timezone.trim())) {
      return 'La zona horaria no es válida (usa un nombre IANA, por ejemplo America/Mexico_City).';
    }
    return null;
  }
}
