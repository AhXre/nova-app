import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_typography.dart';

class NovaSectionHeader extends StatelessWidget {
  const NovaSectionHeader({
    required this.title,
    this.trailing,
    this.hint,
    super.key,
  });

  final String title;
  final Widget? trailing;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: NovaTypography.labelSmall.copyWith(
                  color: NovaColors.muted,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (hint != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(hint!, style: NovaTypography.caption),
        ],
      ],
    );
  }
}
