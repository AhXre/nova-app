/// A durable interaction replayed from a `/sync` change with
/// `aggregate_type == "turn"`.
///
/// The backend change wraps the aggregate in `payload`; flat maps are accepted
/// for older/mocked payloads. `aggregate_id` is the canonical dedupe key.
class NovaTurn {
  const NovaTurn({
    required this.id,
    required this.userText,
    required this.intent,
    required this.responseText,
    required this.createdAt,
    this.deviceId,
    this.userId,
  });

  final String id;
  final String userText;
  final String intent;
  final String responseText;
  final DateTime createdAt;
  final String? deviceId;
  final String? userId;

  factory NovaTurn.fromSyncChange(Map<String, dynamic> change) {
    final payload = change['payload'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(change['payload'] as Map<String, dynamic>)
        : change;

    final rawId =
        change['aggregate_id'] ??
        payload['id'] ??
        payload['turn_id'] ??
        change['turn_id'];
    final id = rawId?.toString() ?? '';
    if (id.isEmpty) {
      throw const FormatException('Turn change has no aggregate_id');
    }

    final rawCreated =
        payload['created_at'] ??
        change['created_at'] ??
        payload['occurred_at'] ??
        change['occurred_at'];
    final createdAt = rawCreated == null
        ? DateTime.fromMicrosecondsSinceEpoch(0).toUtc()
        : (DateTime.tryParse(rawCreated.toString()) ??
                  DateTime.fromMicrosecondsSinceEpoch(0).toUtc())
            .toUtc();

    return NovaTurn(
      id: id,
      userText: (payload['user_text'] ?? change['user_text'] ?? '').toString(),
      intent: (payload['intent'] ?? change['intent'] ?? '').toString(),
      responseText:
          (payload['response_text'] ?? change['response_text'] ?? '').toString(),
      createdAt: createdAt,
      deviceId: (payload['device_id'] ?? change['device_id'])?.toString(),
      userId: (payload['user_id'] ?? change['user_id'])?.toString(),
    );
  }
}
