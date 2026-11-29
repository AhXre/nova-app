import '../models/conversation_turn.dart';

/// Local CSV export over turns already synced through `/sync`. No new endpoint
/// is consulted and the Epic 8 cap of 200 interactions is respected.
abstract final class NovaCsvExport {
  static const List<String> columns = <String>[
    'created_at',
    'user_text',
    'intent',
    'response_text',
  ];

  static String turns(List<NovaTurn> turns, {int cap = 200}) {
    final buffer = StringBuffer()
      ..writeln(columns.map(_escape).join(','));
    for (final turn in turns.take(cap)) {
      buffer.writeln(<String>[
        turn.createdAt.toUtc().toIso8601String(),
        turn.userText,
        turn.intent,
        turn.responseText,
      ].map(_escape).join(','));
    }
    return buffer.toString();
  }

  static String _escape(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
