import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_icon_button.dart';
import '../../core/widgets/nova_qr_mock.dart';
import '../../core/widgets/nova_status_pill.dart';
import '../../data/config/nova_api_config.dart';
import '../../data/models/pairing_code.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';

/// QR capture port so widget tests can supply a code without a camera plugin.
abstract class PairingScanner {
  const PairingScanner();

  Future<String?> scan(BuildContext context);
}

class MobileScannerPairingScanner implements PairingScanner {
  const MobileScannerPairingScanner();

  @override
  Future<String?> scan(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const _QrScannerScreen()),
    );
  }
}

class _QrScannerScreen extends StatelessWidget {
  const _QrScannerScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NovaColors.background,
      appBar: AppBar(
        title: const Text('Escanear código QR'),
        backgroundColor: NovaColors.surface,
        foregroundColor: NovaColors.ink,
      ),
      body: MobileScanner(
        onDetect: (BarcodeCapture capture) {
          final raw = capture.barcodes.firstOrNull?.rawValue;
          if (raw != null && raw.isNotEmpty && context.mounted) {
            Navigator.of(context).pop(raw);
          }
        },
      ),
    );
  }
}

class PairingPage extends StatefulWidget {
  const PairingPage({
    super.key,
    this.scanner = const MobileScannerPairingScanner(),
    this.onBack,
    this.backLabel = 'Volver a dispositivos',
  });

  final PairingScanner scanner;
  final String backLabel;

  /// Return to Devices; the shell owns navigation, so this is the only
  /// back affordance while the sub-page is visible.
  final VoidCallback? onBack;

  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _versionController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _manualMode = false;
  String? _localError;

  NovaRepository get _repository => NovaRepositoryScope.of(context);

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController();
    _nameController = TextEditingController(text: 'Nova Sala');
    _versionController = TextEditingController(text: NovaAppInfo.appVersion);
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _versionController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _scanQr() async {
    final raw = await widget.scanner.scan(context);
    if (raw == null) return;
    final code = PairingCodeParser.parse(raw);
    if (!mounted) return;
    setState(() {
      if (code == null) {
        _localError = 'El QR no contiene un código de vinculación válido.';
      } else {
        _codeController.text = code;
        _localError = null;
      }
    });
  }

  Future<void> _confirmPairing() async {
    final code = PairingCodeParser.parse(_codeController.text);
    final name = _nameController.text.trim();
    if (code == null) {
      setState(
        () => _localError =
            'Introduce el código de vinculación (6 a 8 caracteres).',
      );
      return;
    }
    if (name.isEmpty) {
      setState(() => _localError = 'Escribe un nombre para el dispositivo.');
      return;
    }
    setState(() => _localError = null);
    await _repository.pair(
      code: code,
      name: name,
      appVersion: _versionController.text.trim().isEmpty
          ? NovaAppInfo.appVersion
          : _versionController.text.trim(),
    );
  }

  Future<void> _signIn() async {
    await _repository.signIn(_emailController.text, _passwordController.text);
  }

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    final status = repository.pairingStatus;
    final canUseNetwork = repository.isOnline;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.onBack != null)
          Row(
            key: const Key('pairing-header'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              NovaIconButton(
                icon: Icons.arrow_back,
                label: widget.backLabel,
                onPressed: widget.onBack,
                size: 22,
              ),
              const SizedBox(width: NovaSpacing.xs),
              const Expanded(child: _Intro()),
            ],
          )
        else
          const _Intro(),
        const SizedBox(height: NovaSpacing.lg),
        if (_localError != null || status != PairingStatus.idle)
          Padding(
            padding: const EdgeInsets.only(bottom: NovaSpacing.md),
            child: _StatusBanner(
              message: _localError ?? repository.pairingMessage ?? '',
              status: _localError == null ? status : PairingStatus.error,
              pendingCount: repository.pendingCount,
              canRetry: canUseNetwork,
              onRetry: () => repository.replayOutbox(),
            ),
          ),
        if (!repository.isUserAuthenticated) ...<Widget>[
          NovaCard(
            padding: const EdgeInsets.all(NovaSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Iniciar sesión', style: NovaTypography.headlineMedium),
                const SizedBox(height: NovaSpacing.xs),
                const Text(
                  'Necesitas una cuenta para autorizar el dispositivo.',
                  style: NovaTypography.bodyMedium,
                ),
                const SizedBox(height: NovaSpacing.sm),
                _field(
                  key: const Key('pairing-email-field'),
                  controller: _emailController,
                  label: 'Correo electrónico',
                  icon: Icons.alternate_email,
                ),
                const SizedBox(height: NovaSpacing.xs),
                _field(
                  key: const Key('pairing-password-field'),
                  controller: _passwordController,
                  label: 'Contraseña',
                  icon: Icons.lock_outline,
                  obscure: true,
                ),
                const SizedBox(height: NovaSpacing.sm),
                NovaButton(
                  label: status == PairingStatus.signingIn
                      ? 'Iniciando sesión…'
                      : 'Iniciar sesión',
                  icon: Icons.login,
                  onPressed: !canUseNetwork || status == PairingStatus.signingIn
                      ? null
                      : () => _signIn(),
                ),
              ],
            ),
          ),
          const SizedBox(height: NovaSpacing.lg),
        ],
        if (_manualMode) ...<Widget>[
          _field(
            key: const Key('pairing-code-field'),
            controller: _codeController,
            label: 'Código de vinculación (6 a 8 caracteres)',
            icon: Icons.pin,
          ),
          const SizedBox(height: NovaSpacing.md),
        ],
        if (!_manualMode) ...<Widget>[
          NovaCard(
            key: const Key('pairing-qr-card'),
            padding: const EdgeInsets.all(NovaSpacing.md),
            child: Column(
              children: <Widget>[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      const NovaQrMock(),
                      NovaButton(
                        label: 'Escanear QR',
                        icon: Icons.qr_code_scanner,
                        expanded: false,
                        height: 44,
                        onPressed: _scanQr,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: NovaSpacing.md),
                _DetectedDevice(
                  code: _codeController.text,
                  name: _nameController.text,
                ),
              ],
            ),
          ),
          const SizedBox(height: NovaSpacing.md),
        ],
        _Actions(
          key: const Key('pairing-actions'),
          isPairing: status == PairingStatus.pairing,
          canUseNetwork: canUseNetwork,
          manualMode: _manualMode,
          onConfirm: () => _confirmPairing(),
          onManual: () => setState(() => _manualMode = !_manualMode),
        ),
        const SizedBox(height: NovaSpacing.lg),
        NovaCard(
          key: const Key('pairing-device-card'),
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Datos del dispositivo', style: NovaTypography.titleMedium),
              const SizedBox(height: NovaSpacing.xs),
              _field(
                key: const Key('pairing-name-field'),
                controller: _nameController,
                label: 'Nombre del dispositivo',
                icon: Icons.devices_other,
              ),
              const SizedBox(height: NovaSpacing.xs),
              _field(
                key: const Key('pairing-version-field'),
                controller: _versionController,
                label: 'Versión de la app',
                icon: Icons.info_outline,
              ),
            ],
          ),
        ),
        const SizedBox(height: NovaSpacing.lg),
        const _Steps(key: Key('pairing-steps')),
      ],
    );
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
  }) {
    return Semantics(
      label: label,
      child: TextField(
        key: key,
        controller: controller,
        obscureText: obscure,
        keyboardType: obscure
            ? TextInputType.visiblePassword
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: NovaColors.muted),
          border: const OutlineInputBorder(),
          focusedBorder: const OutlineInputBorder(
            borderSide: BorderSide(color: NovaColors.primary),
          ),
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: NovaColors.mist,
            borderRadius: NovaShape.pill,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.qr_code_scanner,
                size: 16,
                color: NovaColors.primary,
              ),
              const SizedBox(width: NovaSpacing.xs),
              Text(
                'Paso único',
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: NovaSpacing.xs),
        Text('Vincular dispositivo', style: NovaTypography.headlineLarge),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          'Apunta la cámara al código QR que muestra la pantalla de tu Raspberry Pi '
          'para asociar Nova a tu cuenta con JWT.',
          style: NovaTypography.bodyMedium.copyWith(
            color: NovaColors.muted,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}

class _DetectedDevice extends StatelessWidget {
  const _DetectedDevice({required this.code, required this.name});

  final String code;
  final String name;

  @override
  Widget build(BuildContext context) {
    final hasCode = code.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NovaColors.mist,
        borderRadius: NovaShape.control,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: NovaColors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: NovaSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  hasCode ? name : 'Esperando código QR',
                  style: NovaTypography.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  hasCode ? 'Código $code' : 'Aún no se detecta ningún código',
                  style: NovaTypography.mono.copyWith(
                    color: NovaColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          NovaStatusPill(
            label: hasCode ? 'Código listo' : 'Sin código',
            color: hasCode ? NovaColors.primary : NovaColors.muted,
            icon: hasCode ? Icons.verified : Icons.qr_code,
          ),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.status,
    required this.pendingCount,
    required this.canRetry,
    required this.onRetry,
  });

  final String message;
  final PairingStatus status;
  final int pendingCount;
  final bool canRetry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      PairingStatus.success => NovaColors.primary,
      PairingStatus.offlinePending => NovaColors.stateNotification,
      PairingStatus.invalidCode ||
      PairingStatus.conflict ||
      PairingStatus.pairingRequired ||
      PairingStatus.error => NovaColors.error,
      _ => NovaColors.muted,
    };

    return Container(
      padding: const EdgeInsets.all(NovaSpacing.sm),
      decoration: BoxDecoration(
        color: NovaColors.tint(color, 0.12),
        borderRadius: NovaShape.control,
        border: Border.all(color: NovaColors.tint(color, 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(switch (status) {
            PairingStatus.invalidCode => 'Error 401 · código inválido',
            PairingStatus.conflict => 'Error 409 · dispositivo ajeno',
            PairingStatus.offlinePending =>
              'Sin conexión · vinculación pendiente',
            PairingStatus.pairingRequired => 'Se requiere un QR nuevo',
            PairingStatus.success => 'Vinculación completada',
            _ => 'Revisa el resultado',
          }, style: NovaTypography.labelLarge.copyWith(color: color)),
          const SizedBox(height: 4),
          Text(
            message,
            style: NovaTypography.bodyMedium.copyWith(color: color),
          ),
          if (status == PairingStatus.offlinePending) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '$pendingCount cambio(s) pendiente(s) en la bandeja de salida.',
              style: NovaTypography.caption.copyWith(color: color),
            ),
            const SizedBox(height: NovaSpacing.xs),
            NovaButton(
              label: 'Reintentar ahora',
              icon: Icons.refresh,
              variant: NovaButtonVariant.subtle,
              height: 44,
              onPressed: canRetry ? onRetry : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = <MapEntry<String, String>>[
      MapEntry<String, String>(
        '1',
        'Enciende tu Raspberry Pi con la pantalla conectada',
      ),
      MapEntry<String, String>('2', 'Escanea el código QR temporal'),
      MapEntry<String, String>(
        '3',
        'Nova se conectará a WSS y guardará el token de dispositivo',
      ),
    ];

    return Column(
      children: <Widget>[
        for (final step in steps)
          Padding(
            padding: const EdgeInsets.only(bottom: NovaSpacing.xs),
            child: NovaCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: NovaColors.mist,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      step.key,
                      style: NovaTypography.labelLarge.copyWith(
                        color: NovaColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Paso ${step.key}',
                          style: NovaTypography.labelSmall.copyWith(
                            color: NovaColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          step.value,
                          style: NovaTypography.bodyMedium,
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    super.key,
    required this.isPairing,
    required this.canUseNetwork,
    required this.manualMode,
    required this.onConfirm,
    required this.onManual,
  });

  final bool isPairing;
  final bool canUseNetwork;
  final bool manualMode;
  final VoidCallback onConfirm;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        NovaButton(
          key: const Key('pairing-confirm-button'),
          label: isPairing ? 'Vinculando…' : 'Emparejar y autorizar',
          icon: Icons.link,
          onPressed: isPairing || !canUseNetwork ? null : onConfirm,
        ),
        const SizedBox(height: NovaSpacing.xs),
        NovaButton(
          label: manualMode ? 'Usar escáner QR' : 'Introducir código manual',
          icon: manualMode ? Icons.qr_code_scanner : Icons.pin,
          variant: NovaButtonVariant.subtle,
          onPressed: onManual,
        ),
        if (!canUseNetwork) ...<Widget>[
          const SizedBox(height: NovaSpacing.xs),
          Text(
            'Requiere conexión para iniciar sesión y emparejar; el QR y el '
            'código manual se capturan localmente.',
            style: NovaTypography.caption.copyWith(color: NovaColors.muted),
          ),
        ],
        const SizedBox(height: NovaSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(Icons.lock_clock, size: 16, color: NovaColors.muted),
            const SizedBox(width: NovaSpacing.xs),
            Expanded(
              child: Text(
                'El token se renueva automáticamente tras un HTTP 401; '
                'los cambios sin conexión se reenvían al reconectar.',
                style: NovaTypography.caption.copyWith(
                  color: NovaColors.muted,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
