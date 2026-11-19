import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_shadows.dart';
import '../theme/nova_spacing.dart';
import '../theme/nova_typography.dart';

enum NovaButtonVariant { filled, subtle, destructive }

class NovaButton extends StatelessWidget {
  const NovaButton({
    required this.label,
    this.onPressed,
    this.icon,
    this.variant = NovaButtonVariant.filled,
    this.expanded = true,
    this.height = 52,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final NovaButtonVariant variant;
  final bool expanded;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final colors = _colors(enabled);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: NovaShape.control,
          child: Container(
            height: height,
            width: expanded ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: NovaShape.control,
              boxShadow:
                  variant == NovaButtonVariant.filled && enabled
                      ? NovaShadow.button
                      : null,
            ),
            child: Row(
              mainAxisSize:
                  expanded ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 20, color: colors.foreground),
                  const SizedBox(width: NovaSpacing.xs),
                ],
                if (expanded)
                  Expanded(child: _label(colors.foreground))
                else
                  _label(colors.foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(Color color) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: NovaTypography.labelLarge.copyWith(color: color),
    );
  }

  ({Color background, Color foreground}) _colors(bool enabled) {
    if (!enabled) {
      return (background: NovaColors.mist, foreground: NovaColors.muted);
    }

    switch (variant) {
      case NovaButtonVariant.filled:
        return (background: NovaColors.primary, foreground: Colors.white);
      case NovaButtonVariant.subtle:
        return (background: NovaColors.mist, foreground: NovaColors.primary);
      case NovaButtonVariant.destructive:
        return (
          background: NovaColors.errorContainer,
          foreground: NovaColors.onErrorContainer,
        );
    }
  }
}
