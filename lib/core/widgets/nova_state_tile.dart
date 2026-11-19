import 'package:material_ui/material_ui.dart';

import '../../data/models/nova_voice_state.dart';
import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_typography.dart';
import 'nova_face.dart';

class NovaStateTile extends StatelessWidget {
  const NovaStateTile({
    required this.state,
    this.onTap,
    this.selected = false,
    this.showHex = false,
    super.key,
  });

  final NovaVoiceState state;
  final VoidCallback? onTap;
  final bool selected;
  final bool showHex;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: 'Estado ${state.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: NovaShape.control,
          child: Container(
            height: showHex ? 116 : 80,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:
                  selected
                      ? NovaColors.tint(NovaColors.primary, 0.08)
                      : NovaColors.surface,
              borderRadius: NovaShape.control,
              border: Border.all(
                color: selected ? NovaColors.primary : NovaColors.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment:
                  showHex ? CrossAxisAlignment.start : CrossAxisAlignment.center,
              children: <Widget>[
                NovaFace(state: state, size: showHex ? 40 : 36),
                SizedBox(height: showHex ? 8 : 4),
                Text(
                  state.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NovaTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (showHex) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    state.hex,
                    style: NovaTypography.mono.copyWith(
                      fontSize: 10,
                      color: NovaColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
