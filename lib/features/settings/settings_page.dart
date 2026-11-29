import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_key_value_row.dart';
import '../../core/widgets/nova_section_header.dart';
import '../../core/widgets/nova_status_pill.dart';
import '../../data/config/nova_api_config.dart';
import '../../data/models/assistant_settings.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';

const List<String> _voices = <String>[
  'es-ES-piper',
  'es-MX-piper',
  'en-US-piper',
];

/// Budget only: stage timings stay local to the device and are never received,
/// invented or exported by this app.
const String _performanceMeasurementStatus =
    'Las mediciones por etapa se registran localmente en el dispositivo; '
    'esta app no recibe ni exporta medidas';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.timeZoneValidator = isValidTimeZone,
    this.onOpenDiagnostics,
    this.onOpenAccount,
  });

  /// Injectable IANA validator (defaults to the timezone package).
  final NovaTimeZoneValidator timeZoneValidator;

  /// Opens the Diagnostics sub-page (hosted under Settings).
  final VoidCallback? onOpenDiagnostics;

  /// Opens the account modal (sign in / register / sign out).
  final VoidCallback? onOpenAccount;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _voiceController;
  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _timezoneController;
  bool _quietEnabled = false;
  bool _initialized = false;
  int? _lastVersion;

  NovaRepository get _repository => NovaRepositoryScope.of(context);

  @override
  void initState() {
    super.initState();
    _voiceController = TextEditingController(text: _voices.first);
    _startController = TextEditingController(text: '22:00');
    _endController = TextEditingController(text: '07:00');
    _timezoneController = TextEditingController(text: 'America/Mexico_City');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = _repository.settings;
    if (!_initialized) {
      _initialized = true;
      if (settings == null) unawaited(_repository.loadSettings());
    }
    if (settings != null && settings.version != _lastVersion) {
      _lastVersion = settings.version;
      _voiceController.text = settings.voice;
      _timezoneController.text = settings.timezone;
      _startController.text = settings.quietHours?.start ?? '22:00';
      _endController.text = settings.quietHours?.end ?? '07:00';
      _quietEnabled = settings.quietHours != null;
    }
  }

  @override
  void dispose() {
    _voiceController.dispose();
    _startController.dispose();
    _endController.dispose();
    _timezoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final current = _repository.settings;
    final draft = NovaAssistantSettings(
      userId: current?.userId,
      // PUT /settings replaces the whole document: keep the existing name
      // even though the UI no longer exposes an editable field for it.
      assistantName: current?.assistantName ?? 'Nova',
      voice: _voiceController.text,
      timezone: _timezoneController.text,
      origin: _repository.origin,
      quietHours: _quietEnabled
          ? QuietHours(start: _startController.text, end: _endController.text)
          : null,
      version: current?.version ?? 0,
      updatedAt: current?.updatedAt,
    );
    await _repository.saveSettings(
      draft,
      timeZoneValidator: widget.timeZoneValidator,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Ajustes de Nova', style: NovaTypography.headlineLarge),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          'Una sola configuración para el dispositivo, el móvil y el escritorio.',
          style: NovaTypography.bodyMedium.copyWith(color: NovaColors.muted),
        ),
        const SizedBox(height: NovaSpacing.lg),
        NovaSectionHeader(
          title: 'CUENTA',
          hint: repository.isUserAuthenticated
              ? 'Sesión iniciada'
              : 'Inicia sesión o crea una cuenta',
        ),
        const SizedBox(height: NovaSpacing.sm),
        NovaButton(
          key: const Key('settings-account-entry'),
          label: repository.isUserAuthenticated
              ? 'Administrar sesión'
              : 'Iniciar sesión / Crear cuenta',
          icon: Icons.account_circle,
          variant: NovaButtonVariant.subtle,
          onPressed: widget.onOpenAccount ?? () {},
        ),
        const SizedBox(height: NovaSpacing.lg),
        NovaSectionHeader(
          title: 'ASISTENTE',
          trailing: NovaStatusPill(
            label: repository.origin == NovaOrigin.mobile
                ? 'Origen: móvil'
                : 'Origen: escritorio',
            color: NovaColors.primary,
            icon: repository.origin == NovaOrigin.mobile
                ? Icons.smartphone
                : Icons.desktop_windows,
          ),
        ),
        const SizedBox(height: NovaSpacing.sm),
        NovaCard(
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DropdownButtonFormField<String>(
                key: const Key('settings-voice-field'),
                initialValue: _voices.contains(_voiceController.text)
                    ? _voiceController.text
                    : _voices.first,
                decoration: const InputDecoration(
                  labelText: 'Voz',
                  prefixIcon: Icon(Icons.record_voice_over),
                  border: OutlineInputBorder(),
                ),
                items: <DropdownMenuItem<String>>[
                  for (final voice in _voices)
                    DropdownMenuItem<String>(value: voice, child: Text(voice)),
                ],
                onChanged: (String? value) {
                  if (value != null) {
                    setState(() => _voiceController.text = value);
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: NovaSpacing.lg),
        NovaSectionHeader(
          title: 'HORARIO SILENCIOSO',
          hint:
              'Durante este intervalo Nova muestra NOTIFICACIÓN pero no habla.',
        ),
        const SizedBox(height: NovaSpacing.sm),
        NovaCard(
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  key: const Key('settings-quiet-switch'),
                  title: const Text('Activar horario silencioso'),
                  value: _quietEnabled,
                  activeThumbColor: NovaColors.primary,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (bool value) =>
                      setState(() => _quietEnabled = value),
                ),
              ),
              if (_quietEnabled) ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _field(
                        key: const Key('settings-quiet-start'),
                        controller: _startController,
                        label: 'Inicio (HH:MM)',
                        icon: Icons.nightlight_round,
                      ),
                    ),
                    const SizedBox(width: NovaSpacing.sm),
                    Expanded(
                      child: _field(
                        key: const Key('settings-quiet-end'),
                        controller: _endController,
                        label: 'Fin (HH:MM)',
                        icon: Icons.sunny,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: NovaSpacing.xs),
                Text(
                  'Se permiten rangos que cruzan la medianoche, por ejemplo 22:00–07:00.',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: NovaSpacing.lg),
        NovaSectionHeader(title: 'ZONA HORARIA'),
        const SizedBox(height: NovaSpacing.sm),
        NovaCard(
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: _field(
            key: const Key('settings-timezone-field'),
            controller: _timezoneController,
            label: 'Zona IANA (por ejemplo America/Mexico_City)',
            icon: Icons.public,
          ),
        ),
        if (repository.settingsMessage != null) ...<Widget>[
          const SizedBox(height: NovaSpacing.md),
          Container(
            padding: const EdgeInsets.all(NovaSpacing.sm),
            decoration: BoxDecoration(
              color: NovaColors.errorContainer,
              borderRadius: NovaShape.control,
            ),
            child: Text(
              repository.settingsMessage!,
              key: const Key('settings-message'),
              style: NovaTypography.bodyMedium.copyWith(
                color: NovaColors.onErrorContainer,
              ),
            ),
          ),
        ],
        const SizedBox(height: NovaSpacing.lg),
        NovaSectionHeader(title: 'MANTENIMIENTO'),
        const SizedBox(height: NovaSpacing.sm),
        NovaButton(
          key: const Key('settings-diagnostics-entry'),
          label: 'Diagnóstico y sincronización',
          icon: Icons.monitor_heart,
          variant: NovaButtonVariant.subtle,
          onPressed: widget.onOpenDiagnostics ?? () {},
        ),
        const SizedBox(height: NovaSpacing.lg),
        NovaButton(
          key: const Key('settings-save'),
          label: repository.pendingCount > 0
              ? 'Guardar (${repository.pendingCount} pendiente(s))'
              : 'Guardar ajustes',
          icon: Icons.save,
          onPressed: _save,
        ),
        const SizedBox(height: NovaSpacing.lg),
        const NovaSectionHeader(
          key: Key('settings-performance-section'),
          title: 'Rendimiento',
          hint: 'Presupuesto en modo en línea; el modo degradado se registra por separado.',
        ),
        const SizedBox(height: NovaSpacing.sm),
        NovaCard(
          key: const Key('settings-performance-card'),
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const NovaKeyValueRow(label: 'Fin de voz (VAD)', value: '300 ms'),
              const NovaKeyValueRow(label: 'STT streaming', value: '700 ms'),
              const NovaKeyValueRow(label: 'NLU + validación', value: '900 ms'),
              const NovaKeyValueRow(label: 'Habilidad', value: '200 ms'),
              const NovaKeyValueRow(
                label: 'TTS primera frase',
                value: '500 ms',
              ),
              const NovaKeyValueRow(label: 'Suma de etapas', value: '2600 ms'),
              const NovaKeyValueRow(label: 'Meta en línea', value: '< 3000 ms'),
              const SizedBox(height: NovaSpacing.xs),
              Text(
                _performanceMeasurementStatus,
                key: const Key('settings-performance-status'),
                style: NovaTypography.caption.copyWith(color: NovaColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return TextField(
      key: key,
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: NovaColors.muted),
        border: const OutlineInputBorder(),
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: NovaColors.primary),
        ),
      ),
    );
  }
}
