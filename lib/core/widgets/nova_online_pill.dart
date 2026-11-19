import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_typography.dart';

class NovaOnlinePill extends StatelessWidget {
  const NovaOnlinePill({this.label = 'En línea', super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: NovaColors.mist,
        borderRadius: NovaShape.pill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: NovaColors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: NovaTypography.labelSmall.copyWith(color: NovaColors.primary),
          ),
        ],
      ),
    );
  }
}
