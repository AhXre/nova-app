import 'package:material_ui/material_ui.dart';

import '../layout/nova_destination.dart';
import '../theme/nova_colors.dart';
import '../theme/nova_shadows.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';

class NovaBottomNav extends StatelessWidget {
  const NovaBottomNav({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationChanged,
    super.key,
  });

  final List<NovaDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: NovaSpacing.navHeight,
      padding: const EdgeInsets.symmetric(horizontal: NovaSpacing.gutter),
      decoration: BoxDecoration(
        color: NovaColors.surface,
        border: const Border(
          top: BorderSide(color: NovaColors.border, width: 1),
        ),
        boxShadow: NovaShadow.nav,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: <Widget>[
          for (var i = 0; i < destinations.length; i++)
            Expanded(
              child: _NavItem(
                destination: destinations[i],
                selected: i == selectedIndex,
                onTap: () => onDestinationChanged(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NovaDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? NovaColors.primary : NovaColors.muted;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: NovaSpacing.navHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: 22,
                  color: color,
                ),
                const SizedBox(height: 2),
                Text(
                  destination.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NovaTypography.caption.copyWith(
                    color: color,
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
