import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_shadows.dart';

class NovaCard extends StatelessWidget {
  const NovaCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = NovaColors.surface,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: NovaShape.card,
        border: Border.all(color: NovaColors.border),
        boxShadow: NovaShadow.card,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
