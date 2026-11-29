import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_shadows.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';
import '../widgets/nova_online_pill.dart';

class NovaTopBar extends StatelessWidget {
  const NovaTopBar({
    required this.actions,
    required this.onOpenAccount,
    super.key,
  });

  final List<Widget> actions;

  /// Opens the account modal (sign in / register / sign out).
  final VoidCallback onOpenAccount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final showOnlinePill = constraints.maxWidth >= 360;

        return Container(
          height: NovaSpacing.headerHeight,
          padding: const EdgeInsets.symmetric(horizontal: NovaSpacing.margin),
          decoration: BoxDecoration(
            color: NovaColors.surface,
            border: const Border(
              bottom: BorderSide(color: NovaColors.border, width: 1),
            ),
            boxShadow: NovaShadow.header,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Image.asset(
                      'assets/images/icon.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.graphic_eq,
                        size: 24,
                        color: NovaColors.primary,
                      ),
                    ),
                    const SizedBox(width: NovaSpacing.sm),
                    Flexible(
                      child: Text(
                        'Nova',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: NovaTypography.headlineMedium,
                      ),
                    ),
                    if (showOnlinePill) ...<Widget>[
                      const SizedBox(width: NovaSpacing.xs),
                      const NovaOnlinePill(),
                    ],
                  ],
                ),
              ),
              ...actions,
              Semantics(
                button: true,
                label: 'Perfil',
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('profile-button'),
                    onTap: onOpenAccount,
                    child: Container(
                      width: NovaSpacing.touchTarget,
                      height: NovaSpacing.touchTarget,
                      alignment: Alignment.center,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: NovaColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
