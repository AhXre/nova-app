enum LogCategory { webSocket, sync, reminders }

class LogEntry {
  const LogEntry({
    required this.time,
    required this.badge,
    required this.message,
    required this.categories,
  });

  final String time;
  final String badge;
  final String message;
  final Set<LogCategory> categories;

  bool matches(int filterIndex) {
    if (filterIndex == 0) return true;
    if (filterIndex == 1) return categories.contains(LogCategory.webSocket);
    if (filterIndex == 2) return categories.contains(LogCategory.sync);
    return categories.contains(LogCategory.reminders);
  }
}
