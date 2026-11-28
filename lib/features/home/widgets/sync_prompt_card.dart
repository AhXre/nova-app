import 'package:material_ui/material_ui.dart';

import '../../../core/theme/nova_colors.dart';
import '../../../core/theme/nova_spacing.dart';
import '../../../core/theme/nova_typography.dart';
import '../../../core/widgets/nova_button.dart';
import '../../../core/widgets/nova_card.dart';

/// Contextual sync invitation shown on Home when pairing or outbox work is due.
class SyncPromptCard extends StatelessWidget {
  const SyncPromptCard({
    required this.isDeviceMissing,
    required this.pendingCount,
    required this.onOpenPairing,
    required this.onOpenDiagnostics,
    super.key,
  });

  final bool isDeviceMissing;
  final int pendingCount;
  final VoidCallback onOpenPairing;
  final VoidCallback onOpenDiagnostics;

  @override
  Widget build(BuildContext context) {
    final missingDevice = isDeviceMissing;
    return NovaCard(
      key: const Key('sync-prompt-card'),
      padding: const EdgeInsets.all(NovaSpacing.md),
      color: NovaColors.tint(NovaColors.secondary, 0.08),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: NovaColors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.sync_problem,
              size: 20,
              color: NovaColors.secondary,
            ),
          ),
          const SizedBox(width: NovaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  missingDevice
                      ? 'Sin dispositivos vinculados'
                      : 'Cambios pendientes de sincronizar',
                  style: NovaTypography.labelLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  missingDevice
                      ? 'Vincula tu Raspberry Pi para recibir su estado en vivo.'
                      : '$pendingCount cambio(s) esperan en el outbox local. '
                          'Revisa el diagnóstico para forzar la sincronización.',
                  style: NovaTypography.caption.copyWith(
                    color: NovaColors.muted,
                  ),
                ),
                const SizedBox(height: NovaSpacing.sm),
                NovaButton(
                  key: Key(missingDevice
                      ? 'sync-prompt-pair'
                      : 'sync-prompt-diagnostics'),
                  label: missingDevice
                      ? 'Vincular dispositivo'
                      : 'Ir a diagnóstico',
                  icon: missingDevice ? Icons.qr_code_scanner : Icons.sync,
                  height: 44,
                  onPressed:
                      missingDevice ? onOpenPairing : onOpenDiagnostics,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
