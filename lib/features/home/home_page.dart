import 'package:material_ui/material_ui.dart';

import '../../../data/models/nova_voice_state.dart';
import 'widgets/device_status_card.dart';
import 'widgets/outbox_card.dart';
import 'widgets/reminders_sheet.dart';
import 'widgets/reminders_summary_card.dart';
import 'widgets/voice_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  NovaVoiceState _selectedState = NovaVoiceState.escucha;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const DeviceStatusCard(),
        const SizedBox(height: 24),
        VoiceCard(
          state: _selectedState,
          onStateChanged: (NovaVoiceState state) {
            setState(() => _selectedState = state);
          },
        ),
        const SizedBox(height: 24),
        const OutboxCard(),
        const SizedBox(height: 24),
        RemindersSummaryCard(onTap: _openReminders),
      ],
    );
  }

  void _openReminders() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RemindersSheet(),
    );
  }
}
