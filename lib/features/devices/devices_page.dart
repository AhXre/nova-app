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
import '../../data/models/paired_device.dart';
import '../../data/repository/nova_repository.dart';
import '../../data/repository/nova_repository_scope.dart';

class DevicesPage extends StatelessWidget {
  const DevicesPage({required this.onOpenAccount, super.key});

  /// Opens the shared account modal; Devices itself never pairs hardware.
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.of(context);
    final devices = repository.devices;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Mis dispositivos', style: NovaTypography.headlineLarge),
        const SizedBox(height: NovaSpacing.xs),
        Text(
          'Identidad, versión y estado en vivo de tu asistente. '
          'El estado llega desde el backend por WebSocket.',
          style: NovaTypography.bodyMedium.copyWith(color: NovaColors.muted),
        ),
        const SizedBox(height: NovaSpacing.lg),
        if (!repository.isUserAuthenticated)
          NovaCard(
            key: const Key('devices-login-card'),
            padding: const EdgeInsets.all(NovaSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Icon(
                  Icons.account_circle,
                  size: 40,
                  color: NovaColors.primary,
                ),
                const SizedBox(height: NovaSpacing.xs),
                Text(
                  'Inicia sesión para ver tus dispositivos',
                  style: NovaTypography.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'La vinculación se hace desde INICIO con el código QR de tu '
                  'Raspberry Pi.',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.muted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: NovaSpacing.sm),
                NovaButton(
                  key: const Key('devices-login-button'),
                  label: 'Ir a iniciar sesión',
                  icon: Icons.login,
                  height: 48,
                  onPressed: onOpenAccount,
                ),
              ],
            ),
          )
        else ...<Widget>[
          NovaSectionHeader(
            title: 'VINCULADOS A MI CUENTA',
            hint: repository.isOnline
                ? '${devices.length} dispositivo(s)'
                : 'Sin conexión: ${repository.pendingCount} cambio(s) pendiente(s)',
            trailing: NovaStatusPill(
              label: repository.isOnline ? 'En línea' : 'Sin conexión',
              color: repository.isOnline
                  ? NovaColors.primary
                  : NovaColors.muted,
              icon: repository.isOnline ? Icons.cloud_done : Icons.cloud_off,
            ),
          ),
          const SizedBox(height: NovaSpacing.sm),
          if (devices.isEmpty)
            NovaCard(
              child: Column(
                children: <Widget>[
                  const Icon(
                    Icons.developer_board,
                    size: 40,
                    color: NovaColors.muted,
                  ),
                  const SizedBox(height: NovaSpacing.xs),
                  Text(
                    'Aún no hay dispositivos vinculados.',
                    style: NovaTypography.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Vincula tu Raspberry Pi desde la pantalla de INICIO.',
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.muted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            for (final device in devices)
              Padding(
                padding: const EdgeInsets.only(bottom: NovaSpacing.md),
                child: _DeviceCard(
                  device: device,
                  onRename: () =>
                      _showRenameDialog(context, repository, device),
                  onUnpair: () => _confirmUnpair(context, repository, device),
                ),
              ),
        ],
      ],
    );
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    NovaRepository repository,
    PairedDevice device,
  ) async {
    final controller = TextEditingController(text: device.name);
    final result = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Renombrar dispositivo'),
          content: TextField(
            key: const Key('device-rename-field'),
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nombre',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (String value) =>
                Navigator.of(dialogContext).pop(value),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            NovaButton(
              label: 'Guardar',
              expanded: false,
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            ),
          ],
        );
      },
    );
    controller.dispose();
    final name = result?.trim();
    if (name != null && name.isNotEmpty && context.mounted) {
      await repository.renameDevice(device.id, name);
    }
  }

  Future<void> _confirmUnpair(
    BuildContext context,
    NovaRepository repository,
    PairedDevice device,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Desvincular dispositivo'),
          content: Text(
            '¿Revocar el acceso de «${device.name}»? El dispositivo dejará de '
            'sincronizar hasta que se vincule de nuevo.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            NovaButton(
              label: 'Desvincular',
              expanded: false,
              variant: NovaButtonVariant.destructive,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    if (confirmed == true && context.mounted) {
      await repository.revokeDevice(device.id);
    }
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.onRename,
    required this.onUnpair,
  });

  final PairedDevice device;
  final VoidCallback onRename;
  final VoidCallback onUnpair;

  @override
  Widget build(BuildContext context) {
    final state = device.voiceState;
    final stateColor = state?.color ?? NovaColors.muted;
    final online = device.isOnline();

    return NovaCard(
      key: Key('device-card-${device.id}'),
      padding: const EdgeInsets.all(NovaSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: NovaColors.mist,
                  borderRadius: NovaShape.control,
                ),
                child: const Icon(
                  Icons.developer_board,
                  size: 22,
                  color: NovaColors.primary,
                ),
              ),
              const SizedBox(width: NovaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      device.name,
                      key: Key('device-name-${device.id}'),
                      style: NovaTypography.titleMedium,
                    ),
                    Text(
                      device.isRevoked ? 'Acceso revocado' : device.id,
                      style: NovaTypography.mono.copyWith(
                        color: NovaColors.muted,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              NovaStatusPill(
                label: device.onlineLabel,
                color: device.isRevoked
                    ? NovaColors.error
                    : (online ? NovaColors.primary : NovaColors.muted),
                icon: online ? Icons.wifi : Icons.wifi_off,
              ),
            ],
          ),
          const SizedBox(height: NovaSpacing.sm),
          NovaKeyValueRow(
            label: 'Versión de la app',
            value: device.appVersion ?? 'Desconocida',
            mono: true,
          ),
          NovaKeyValueRow(
            label: 'Último estado',
            value: state?.label ?? device.lastState ?? 'Sin estado',
            valueColor: stateColor,
          ),
          NovaKeyValueRow(label: 'Última conexión', value: device.seenLabel),
          if (device.pairedAt != null)
            NovaKeyValueRow(
              label: 'Vinculado',
              value: _formatDate(device.pairedAt!),
            ),
          const SizedBox(height: NovaSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: NovaButton(
                  label: 'Renombrar',
                  icon: Icons.edit,
                  variant: NovaButtonVariant.subtle,
                  height: 44,
                  onPressed: onRename,
                ),
              ),
              const SizedBox(width: NovaSpacing.xs),
              Expanded(
                child: NovaButton(
                  label: 'Desvincular',
                  icon: Icons.link_off,
                  variant: NovaButtonVariant.destructive,
                  height: 44,
                  onPressed: onUnpair,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime value) =>
      '${_twoDigits(value.day)}/${_twoDigits(value.month)}/${value.year}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
