import 'package:material_ui/material_ui.dart';

import '../models/log_entry.dart';
import '../models/nova_voice_state.dart';
import '../models/reminder.dart';

abstract final class NovaMockData {
  static const List<NovaVoiceState> voiceStates = NovaVoiceState.values;

  static const List<Reminder> reminders = <Reminder>[
    Reminder(
      title: 'Llamar al dentista',
      when: 'Mañana, 17:00',
      status: ReminderStatus.pending,
      source: 'Origen: Voz (Nova Sala)',
      sourceIcon: Icons.record_voice_over,
      version: 'v1',
      fireId: 'f7a2-91',
    ),
    Reminder(
      title: 'Revisar backup de SQLite',
      when: 'Hoy, 19:30',
      status: ReminderStatus.queued,
      source: 'Origen: Desktop',
      sourceIcon: Icons.desktop_windows,
      version: 'v3',
      fireId: 'b19e-04',
    ),
    Reminder(
      title: 'Comprar sensores DHT22',
      when: 'Sábado, 11:00',
      status: ReminderStatus.pending,
      source: 'Origen: Móvil',
      sourceIcon: Icons.smartphone,
      version: 'v2',
      fireId: 'c34d-88',
    ),
  ];

  static const List<LogEntry> logEntries = <LogEntry>[
    LogEntry(
      time: '14:22:05',
      badge: 'WSS',
      message:
          'event reminder.created (id: rem-81, version: 1, fire_id: f7a2-91)',
      categories: <LogCategory>{LogCategory.webSocket, LogCategory.reminders},
    ),
    LogEntry(
      time: '14:21:40',
      badge: 'SYNC',
      message: 'GET /sync?since=0848 -> 200 OK (1 item updated)',
      categories: <LogCategory>{LogCategory.sync},
    ),
    LogEntry(
      time: '14:20:12',
      badge: 'OUTBOX',
      message: 'SQLite queue flushed successfully (2 items sent)',
      categories: <LogCategory>{LogCategory.sync},
    ),
    LogEntry(
      time: '14:18:03',
      badge: 'DEVICE',
      message: 'State transition ESPERA -> ESCUCHA',
      categories: <LogCategory>{LogCategory.webSocket},
    ),
  ];

  static const List<String> logFilters = <String>[
    'Todos',
    'WebSocket',
    'Sync / Cursor',
    'Recordatorios',
  ];
}
