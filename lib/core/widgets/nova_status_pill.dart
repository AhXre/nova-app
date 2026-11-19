import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_typography.dart';

class NovaStatusPill extends StatelessWidget {
  const NovaStatusPill({
    required this.label,
    this.color = NovaColors.primary,
    this.icon,
    super.key,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: NovaColors.tint(color),
        borderRadius: NovaShape.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: NovaTypography.labelSmall.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
