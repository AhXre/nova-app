import 'package:material_ui/material_ui.dart';

import '../../data/models/nova_voice_state.dart';
import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_shadows.dart';

class NovaFace extends StatelessWidget {
  const NovaFace({required this.state, this.size = 112, super.key});

  final NovaVoiceState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final eyeWidth = _scaled(state.eyeWidth);
    final eyeHeight = _scaled(state.eyeHeight);
    final mouthWidth = _scaled(state.mouthWidth);
    final mouthHeight = _scaled(state.mouthHeight);
    final eyeGap = size >= 80 ? 24.0 : size >= 50 ? 12.0 : 6.0;
    final borderWidth = size >= 80 ? 3.0 : 2.0;

    return Semantics(
      container: true,
      label: 'Estado ${state.label}',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: NovaColors.surface,
          borderRadius: NovaShape.face,
          border: Border.all(color: state.color, width: borderWidth),
          boxShadow: NovaShadow.card,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: eyeWidth,
                  height: eyeHeight,
                  decoration: BoxDecoration(
                    color: NovaColors.ink,
                    borderRadius: NovaShape.pill,
                  ),
                ),
                SizedBox(width: eyeGap),
                Container(
                  width: eyeWidth,
                  height: eyeHeight,
                  decoration: BoxDecoration(
                    color: NovaColors.ink,
                    borderRadius: NovaShape.pill,
                  ),
                ),
              ],
            ),
            SizedBox(height: size >= 80 ? 10 : 4),
            Container(
              width: mouthWidth,
              height: mouthHeight,
              decoration: BoxDecoration(
                color: NovaColors.ink,
                borderRadius: NovaShape.pill,
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _scaled(double value) {
    return (value * size / 112).clamp(2.0, value).toDouble();
  }
}
