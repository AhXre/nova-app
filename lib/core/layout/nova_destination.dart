import 'package:material_ui/material_ui.dart';

class NovaDestination {
  const NovaDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
