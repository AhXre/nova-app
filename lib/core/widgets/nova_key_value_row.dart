import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_typography.dart';

class NovaKeyValueRow extends StatelessWidget {
  const NovaKeyValueRow({
    required this.label,
    required this.value,
    this.mono = false,
    this.valueColor,
    super.key,
  });

  final String label;
  final String value;
  final bool mono;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(label, style: NovaTypography.caption.copyWith(color: NovaColors.muted)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: (mono ? NovaTypography.mono : NovaTypography.labelSmall)
                  .copyWith(color: valueColor ?? NovaColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
