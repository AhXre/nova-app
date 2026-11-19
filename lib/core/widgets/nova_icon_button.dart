import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';

class NovaIconButton extends StatelessWidget {
  const NovaIconButton({
    required this.icon,
    required this.label,
    this.onPressed,
    this.badge,
    this.color,
    this.size = 20,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? badge;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? NovaColors.ink;

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: NovaSpacing.touchTarget,
            height: NovaSpacing.touchTarget,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Icon(icon, size: size, color: foreground),
                if (badge != null)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: NovaColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: NovaColors.surface, width: 2),
                      ),
                      child: Text(
                        badge!,
                        style: NovaTypography.caption.copyWith(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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
