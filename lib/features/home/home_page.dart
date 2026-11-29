import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/models/nova_voice_state.dart';
import '../../data/models/reminder.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';
import 'widgets/conversation_history_sheet.dart';
import 'widgets/device_status_card.dart';
import 'widgets/outbox_card.dart';
import 'widgets/reminders_sheet.dart';
import 'widgets/reminders_summary_card.dart';
import 'widgets/sync_prompt_card.dart';
import 'widgets/voice_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onOpenPairing,
    required this.onOpenDiagnostics,
    required this.onOpenEditor,
  });

  final VoidCallback onOpenPairing;
  final VoidCallback onOpenDiagnostics;
  final ValueChanged<Reminder?> onOpenEditor;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Local-only selection for the demo gallery. It never drives the live face
  /// and never writes to the backend or the device.
  NovaVoiceState _previewState = NovaVoiceState.escucha;

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final deviceMissing =
        !repository.isDevicePaired || repository.devices.isEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (deviceMissing || repository.pendingCount > 0) ...<Widget>[
          SyncPromptCard(
            isDeviceMissing: deviceMissing,
            pendingCount: repository.pendingCount,
            onOpenPairing: widget.onOpenPairing,
            onOpenDiagnostics: widget.onOpenDiagnostics,
          ),
          const SizedBox(height: 24),
        ],
        const DeviceStatusCard(),
        const SizedBox(height: 24),
        VoiceCard(
          deviceState: _liveDeviceState(repository),
          previewState: _previewState,
          onPreviewChanged: (NovaVoiceState state) {
            setState(() => _previewState = state);
          },
          onOpenHistory: _openConversationHistory,
        ),
        const SizedBox(height: 24),
        const OutboxCard(),
        const SizedBox(height: 24),
        RemindersSummaryCard(onTap: _openReminders),
      ],
    );
  }

  /// Mirrors the authoritative state received from `device.state` WSS events
  /// (or the `last_state` field of the paired device loaded over REST). The app
  /// only displays it; the core is the sole publisher of state changes.
  NovaVoiceState? _liveDeviceState(NovaRepository repository) {
    final pairedId = repository.deviceId;
    for (final device in repository.devices) {
      if (pairedId == null || device.id == pairedId) {
        final state = device.voiceState;
        if (state != null) return state;
      }
    }
    return null;
  }

  void _openConversationHistory() {
    // Opening the chat is the explicit catch-up point for `turn` changes;
    // the sheet listens to the repository and rebuilds when they arrive.
    final repository = NovaRepositoryScope.of(context);
    unawaited(repository.syncChanges());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NovaRepositoryScope(
        repository: repository,
        child: const ConversationHistorySheet(),
      ),
    );
  }

  void _openReminders() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RemindersSheet(onOpenEditor: widget.onOpenEditor),
    );
  }
}
