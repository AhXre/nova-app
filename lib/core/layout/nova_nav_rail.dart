import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';
import 'nova_destination.dart';

class NovaNavRail extends StatelessWidget {
  const NovaNavRail({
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
      width: NovaSpacing.railWidth,
      decoration: const BoxDecoration(
        color: NovaColors.surface,
        border: Border(
          right: BorderSide(color: NovaColors.border, width: 1),
        ),
      ),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 16),
          Image.asset(
            'assets/images/icon.png',
            width: 40,
            height: 40,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.graphic_eq,
              size: 28,
              color: NovaColors.primary,
            ),
          ),
          const SizedBox(height: NovaSpacing.lg),
          for (var i = 0; i < destinations.length; i++)
            _RailItem(
              destination: destinations[i],
              selected: i == selectedIndex,
              onTap: () => onDestinationChanged(i),
            ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Semantics(
        button: true,
        selected: selected,
        label: destination.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            child: Container(
              width: 80,
              height: 64,
              decoration: BoxDecoration(
                color:
                    selected ? NovaColors.tint(NovaColors.primary, 0.08) : null,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    size: 24,
                    color: color,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    destination.label,
                    textAlign: TextAlign.center,
                    style: NovaTypography.caption.copyWith(
                      color: color,
                      fontSize: 11,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
