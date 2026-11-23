import 'nova_voice_state.dart';

/// Read-only projection of the backend `Device` record.
class PairedDevice {
  const PairedDevice({
    required this.id,
    required this.name,
    this.appVersion,
    this.lastState,
    this.lastSeenAt,
    this.pairedAt,
    this.revokedAt,
  });

  final String id;
  final String name;
  final String? appVersion;
  final String? lastState;
  final DateTime? lastSeenAt;
  final DateTime? pairedAt;
  final DateTime? revokedAt;

  factory PairedDevice.fromJson(Map<String, dynamic> json) {
    return PairedDevice(
      id: (json['id'] ?? json['device_id'] ?? '').toString(),
      name: (json['name'] ?? 'Dispositivo').toString(),
      appVersion: json['app_version']?.toString(),
      lastState: json['last_state']?.toString(),
      lastSeenAt: _date(json['last_seen_at']),
      pairedAt: _date(json['paired_at']),
      revokedAt: _date(json['revoked_at']),
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  PairedDevice copyWith({
    String? id,
    String? name,
    String? appVersion,
    String? lastState,
    DateTime? lastSeenAt,
    DateTime? pairedAt,
    DateTime? revokedAt,
  }) {
    return PairedDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      appVersion: appVersion ?? this.appVersion,
      lastState: lastState ?? this.lastState,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      pairedAt: pairedAt ?? this.pairedAt,
      revokedAt: revokedAt ?? this.revokedAt,
    );
  }

  bool get isRevoked => revokedAt != null;

  /// Online status is derived from the server timestamp, never decided locally.
  bool isOnline({DateTime? now, Duration threshold = const Duration(seconds: 120)}) {
    final seen = lastSeenAt;
    if (seen == null || isRevoked) return false;
    return (now ?? DateTime.now()).difference(seen) <= threshold;
  }

  NovaVoiceState? get voiceState => NovaVoiceStateX.fromBackend(lastState);

  String get onlineLabel => isRevoked ? 'Desvinculado' : (isOnline() ? 'En línea' : 'Desconectado');

  String get seenLabel {
    final seen = lastSeenAt;
    if (seen == null) return 'Sin contacto';
    return '${_two(seen.day)}/${_two(seen.month)} '
        '${_two(seen.hour)}:${_two(seen.minute)}';
  }
}

String _two(int value) => value.toString().padLeft(2, '0');

/// Maps the seven core states to the existing voice-state design tokens.
extension NovaVoiceStateX on NovaVoiceState {
  static NovaVoiceState? fromBackend(String? value) {
    if (value == null || value.isEmpty) return null;
    final normalized = value.toLowerCase().replaceAll(RegExp(r'[^a-záéíóú]'), '');
    for (final state in NovaVoiceState.values) {
      if (state.name.toLowerCase() == normalized) return state;
    }
    switch (normalized) {
      case 'ejecución':
      case 'ejecucion':
        return NovaVoiceState.ejecucion;
      case 'notificación':
      case 'notificacion':
        return NovaVoiceState.notificacion;
      default:
        return null;
    }
  }
}

/// Payload for `POST /api/v1/auth/pair`.
class NovaPairRequest {
  const NovaPairRequest({
    required this.code,
    required this.name,
    required this.appVersion,
  });

  final String code;
  final String name;
  final String appVersion;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'name': name,
        'app_version': appVersion,
      };
}

class NovaPairResult {
  const NovaPairResult({required this.accessToken, required this.deviceId});

  final String accessToken;
  final String deviceId;

  factory NovaPairResult.fromJson(Map<String, dynamic> json) {
    return NovaPairResult(
      accessToken: (json['access_token'] ?? '').toString(),
      deviceId: (json['device_id'] ?? '').toString(),
    );
  }
}
