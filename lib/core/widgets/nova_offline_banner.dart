import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';
import '../../data/repository/nova_repository_scope.dart';
import 'nova_card.dart';

/// Global connectivity / health / device-error notices shown by the shell on
/// every destination.
///
/// These are read-only signals: the app reports connectivity and the health
/// probe result, and displays the authoritative `device.state`. It never
/// decides device state, publishes an event or changes the `/sync` cursor.
class NovaOfflineBanner extends StatelessWidget {
  const NovaOfflineBanner({super.key});

  /// Phrase from the robustness contract; shared by offline and degraded mode.
  static const String degradedMessage =
      'Estoy sin conexión, algunas funciones son limitadas';

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.maybeOf(context);
    if (repository == null) return const SizedBox.shrink();

    final notices = <Widget>[];
    if (!repository.isOnline) {
      notices.add(
        _Notice(
          noticeKey: const Key('offline-banner'),
          icon: Icons.wifi_off,
          title: 'Sin conexión',
          message: degradedMessage,
          detail:
              'Las acciones disponibles se guardan en el outbox local '
              'y se envían al reconectar.',
        ),
      );
    } else if (repository.isDegraded) {
      notices.add(
        _Notice(
          noticeKey: const Key('degraded-banner'),
          icon: Icons.cloud_off,
          title: 'Modo degradado',
          message: degradedMessage,
          detail: 'No se pudo verificar GET /health. Se reintentará '
              'automáticamente al recuperar la conexión.',
        ),
      );
    }

    final deviceError = repository.deviceErrorMessage;
    if (deviceError != null) {
      notices.add(
        _Notice(
          noticeKey: const Key('device-error-notice'),
          icon: Icons.error_outline,
          title: 'Dispositivo en ERROR',
          message: deviceError,
          color: NovaColors.error,
          background: NovaColors.errorContainer,
        ),
      );
    }

    if (notices.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final notice in notices)
          Padding(
            padding: const EdgeInsets.only(bottom: NovaSpacing.md),
            child: notice,
          ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.noticeKey,
    required this.icon,
    required this.title,
    required this.message,
    this.detail,
    this.color = NovaColors.secondary,
    this.background = NovaColors.mist,
  });

  final Key noticeKey;
  final IconData icon;
  final String title;
  final String message;
  final String? detail;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: title,
      child: NovaCard(
        key: noticeKey,
        padding: const EdgeInsets.all(NovaSpacing.md),
        color: background,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: NovaColors.secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: NovaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: NovaTypography.labelLarge.copyWith(color: color),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: NovaTypography.caption.copyWith(
                      color: NovaColors.ink,
                    ),
                  ),
                  if (detail != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      detail!,
                      style: NovaTypography.caption.copyWith(
                        color: NovaColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
