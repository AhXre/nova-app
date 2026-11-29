import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum NovaOutboxOperation {
  pair,
  renameDevice,
  revokeDevice,
  saveSettings,
  createReminder,
  updateReminder,
  deleteReminder,
}

class OutboxEntry {
  OutboxEntry({
    required this.id,
    required this.operation,
    required this.payload,
    DateTime? createdAt,
    this.attempts = 0,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final NovaOutboxOperation operation;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int attempts;

  OutboxEntry withAttempt() => OutboxEntry(
        id: id,
        operation: operation,
        payload: payload,
        createdAt: createdAt,
        attempts: attempts + 1,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'operation': operation.name,
        'payload': payload,
        'created_at': createdAt.toIso8601String(),
        'attempts': attempts,
      };

  factory OutboxEntry.fromJson(Map<String, dynamic> json) {
    return OutboxEntry(
      id: json['id']?.toString() ?? _newId(),
      operation: NovaOutboxOperation.values.firstWhere(
        (NovaOutboxOperation op) => op.name == json['operation'],
        orElse: () => NovaOutboxOperation.saveSettings,
      ),
      payload: json['payload'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['payload'] as Map<String, dynamic>)
          : <String, dynamic>{},
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      attempts: int.tryParse(json['attempts']?.toString() ?? '') ?? 0,
    );
  }

  static String _newId() => '${DateTime.now().microsecondsSinceEpoch}';
}

/// Persistence port so replay survives an app restart.
abstract class NovaOutboxStorage {
  Future<List<OutboxEntry>> load();
  Future<void> save(List<OutboxEntry> entries);
}

class InMemoryOutboxStorage implements NovaOutboxStorage {
  List<OutboxEntry> _entries = <OutboxEntry>[];

  @override
  Future<List<OutboxEntry>> load() async => List<OutboxEntry>.from(_entries);

  @override
  Future<void> save(List<OutboxEntry> entries) async {
    _entries = List<OutboxEntry>.from(entries);
  }
}

class SecureOutboxStorage implements NovaOutboxStorage {
  SecureOutboxStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String key = 'nova.app.outbox.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<List<OutboxEntry>> load() async {
    try {
      final raw = await _storage.read(key: key);
      if (raw == null || raw.isEmpty) return <OutboxEntry>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <OutboxEntry>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(OutboxEntry.fromJson)
          .toList();
    } on Object {
      return <OutboxEntry>[];
    }
  }

  @override
  Future<void> save(List<OutboxEntry> entries) async {
    try {
      await _storage.write(
        key: key,
        value: jsonEncode(entries.map((OutboxEntry e) => e.toJson()).toList()),
      );
    } on Object {
      // Queue stays in memory for this session.
    }
  }
}

/// FIFO queue of offline mutations. Replay is driven by the connectivity listener.
class NovaOutbox {
  NovaOutbox({NovaOutboxStorage? storage})
      : _storage = storage ?? InMemoryOutboxStorage();

  final NovaOutboxStorage _storage;
  final List<OutboxEntry> _entries = <OutboxEntry>[];
  int _sequence = 0;

  List<OutboxEntry> get entries => List<OutboxEntry>.unmodifiable(_entries);
  bool get isEmpty => _entries.isEmpty;
  bool get isNotEmpty => _entries.isNotEmpty;
  int get count => _entries.length;

  Future<void> restore() async {
    _entries
      ..clear()
      ..addAll(await _storage.load());
  }

  OutboxEntry enqueue(
    NovaOutboxOperation operation,
    Map<String, dynamic> payload, {
    String? id,
  }) {
    final existing = id == null
        ? null
        : _entries.where((OutboxEntry entry) => entry.id == id).firstOrNull;
    if (existing != null) return existing;

    final entry = OutboxEntry(
      id: id ?? '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}',
      operation: operation,
      payload: payload,
    );
    _entries.add(entry);
    _persist();
    return entry;
  }

  /// Reminder mutations use the client UUID as their idempotency key. The
  /// entry id is derived from it, so replaying after a restart cannot queue a
  /// second POST for the same aggregate.
  OutboxEntry enqueueReminder(
    NovaOutboxOperation operation,
    Map<String, dynamic> payload,
  ) {
    final reminderId = payload['id']?.toString() ?? '';
    assert(reminderId.isNotEmpty, 'reminder payload needs a client id');
    return enqueue(
      operation,
      <String, dynamic>{...payload, 'id': reminderId},
      id: '${operation.name}-$reminderId',
    );
  }

  bool hasReminderMutation(String reminderId) => _entries.any(
        (OutboxEntry entry) => entry.payload['id']?.toString() == reminderId,
      );

  OutboxEntry? firstWhere(NovaOutboxOperation operation) {
    for (final entry in _entries) {
      if (entry.operation == operation) return entry;
    }
    return null;
  }

  void remove(String id) {
    _entries.removeWhere((OutboxEntry entry) => entry.id == id);
    _persist();
  }

  void markAttempt(String id) {
    final index = _entries.indexWhere((OutboxEntry entry) => entry.id == id);
    if (index == -1) return;
    _entries[index] = _entries[index].withAttempt();
    _persist();
  }

  void clear() {
    _entries.clear();
    _persist();
  }

  void _persist() => _storage.save(List<OutboxEntry>.from(_entries));
}
