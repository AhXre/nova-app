enum LogCategory { webSocket, sync, reminders, error, health }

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
    if (filterIndex == 3) return categories.contains(LogCategory.reminders);
    if (filterIndex == 4) return categories.contains(LogCategory.error);
    if (filterIndex == 5) return categories.contains(LogCategory.health);
    return false;
  }
}
