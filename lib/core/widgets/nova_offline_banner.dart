import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';
import '../widgets/nova_card.dart';
import '../../data/repository/nova_repository_scope.dart';

/// Global connectivity notice shown by the shell on every destination.
///
/// It only reports repository state; network mutations themselves decide
/// whether they remain enabled (outbox-backed) or are blocked.
class NovaOfflineBanner extends StatelessWidget {
  const NovaOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = NovaRepositoryScope.maybeOf(context);
    if (repository == null || repository.isOnline) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          container: true,
          label: 'Sin conexión',
          child: NovaCard(
            key: const Key('offline-banner'),
            padding: const EdgeInsets.all(NovaSpacing.md),
            color: NovaColors.mist,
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
                  child: const Icon(
                    Icons.wifi_off,
                    size: 18,
                    color: NovaColors.secondary,
                  ),
                ),
                const SizedBox(width: NovaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Sin conexión', style: NovaTypography.labelLarge),
                      const SizedBox(height: 2),
                      Text(
                        'Las acciones disponibles se guardan en el outbox local '
                        'y se envían al reconectar.',
                        style: NovaTypography.caption.copyWith(
                          color: NovaColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: NovaSpacing.md),
      ],
    );
  }
}
