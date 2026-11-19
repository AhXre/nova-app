import 'package:material_ui/material_ui.dart';

import '../../core/theme/nova_colors.dart';
import '../../core/theme/nova_shape.dart';
import '../../core/theme/nova_spacing.dart';
import '../../core/theme/nova_typography.dart';
import '../../core/widgets/nova_button.dart';
import '../../core/widgets/nova_card.dart';
import '../../core/widgets/nova_qr_mock.dart';
import '../../core/widgets/nova_status_pill.dart';

class PairingPage extends StatelessWidget {
  const PairingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _Intro(),
        const SizedBox(height: NovaSpacing.lg),
        NovaCard(
          padding: const EdgeInsets.all(NovaSpacing.md),
          child: Column(
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: const NovaQrMock(),
              ),
              const SizedBox(height: NovaSpacing.md),
              const _DetectedDevice(),
            ],
          ),
        ),
        const SizedBox(height: NovaSpacing.lg),
        const _Steps(),
        const SizedBox(height: NovaSpacing.lg),
        const _Actions(),
      ],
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
        Text(
          'Vincular dispositivo',
          style: NovaTypography.headlineLarge,
        ),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          'Apunta la cámara al código QR que muestra la pantalla de tu Raspberry Pi para asociar Nova a tu cuenta con JWT.',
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
  const _DetectedDevice();

  @override
  Widget build(BuildContext context) {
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
                Text('Nova-Pi4-8GB', style: NovaTypography.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'B8:27:EB:14:9A',
                  style: NovaTypography.mono.copyWith(
                    color: NovaColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const NovaStatusPill(
            label: 'JWT válido',
            color: NovaColors.primary,
            icon: Icons.verified,
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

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
        'Nova se conectará a WSS y SQLite local',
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
  const _Actions();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        NovaButton(
          label: 'Emparejar y autorizar',
          icon: Icons.link,
          onPressed: () {},
        ),
        const SizedBox(height: NovaSpacing.xs),
        NovaButton(
          label: 'Introducir código manual (PIN)',
          icon: Icons.pin,
          variant: NovaButtonVariant.subtle,
          onPressed: () {},
        ),
        const SizedBox(height: NovaSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(
              Icons.lock_clock,
              size: 16,
              color: NovaColors.muted,
            ),
            const SizedBox(width: NovaSpacing.xs),
            Expanded(
              child: Text(
                'El token de dispositivo se renueva automáticamente tras expiración (HTTP 401 recovery).',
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
