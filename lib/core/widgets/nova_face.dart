import 'package:material_ui/material_ui.dart';

import '../../data/models/nova_voice_state.dart';
import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';
import '../theme/nova_shadows.dart';

/// Cara expresiva pasiva.
///
/// El widget solo recibe un [NovaVoiceState] ya decidido por el core: no publica,
/// no cronometra cambios de estado y no reproduce audio. Los dos controladores
/// locales son exclusivamente animación (interpolación de expresión y un
/// parpadeo lento finito en ESPERA) y se liberan en [State.dispose].
class NovaFace extends StatefulWidget {
  const NovaFace({required this.state, this.size = 112, super.key});

  final NovaVoiceState state;
  final double size;

  @override
  State<NovaFace> createState() => _NovaFaceState();
}

enum _FaceIcon { none, wave, dots, action, speaker, bell, warning }

/// Valores numéricos de una expresión. Todo se interpola para que ojos, boca,
/// color y ornamentos cambien a la vez; el icono se cruza aparte.
class _FaceExpression {
  const _FaceExpression({
    required this.color,
    required this.eyeWidth,
    required this.eyeHeight,
    required this.mouthWidth,
    required this.mouthHeight,
    required this.eyeLift,
    required this.eyeTilt,
    required this.brow,
    required this.lid,
    required this.mouthCurve,
    required this.mouthOpen,
    required this.caption,
  });

  final Color color;
  final double eyeWidth;
  final double eyeHeight;
  final double mouthWidth;
  final double mouthHeight;
  final double eyeLift;
  final double eyeTilt;
  final double brow;
  final double lid;
  final double mouthCurve;
  final double mouthOpen;
  final double caption;

  static _FaceExpression lerp(_FaceExpression a, _FaceExpression b, double t) {
    return _FaceExpression(
      color: Color.lerp(a.color, b.color, t) ?? a.color,
      eyeWidth: _lerp(a.eyeWidth, b.eyeWidth, t),
      eyeHeight: _lerp(a.eyeHeight, b.eyeHeight, t),
      mouthWidth: _lerp(a.mouthWidth, b.mouthWidth, t),
      mouthHeight: _lerp(a.mouthHeight, b.mouthHeight, t),
      eyeLift: _lerp(a.eyeLift, b.eyeLift, t),
      eyeTilt: _lerp(a.eyeTilt, b.eyeTilt, t),
      brow: _lerp(a.brow, b.brow, t),
      lid: _lerp(a.lid, b.lid, t),
      mouthCurve: _lerp(a.mouthCurve, b.mouthCurve, t),
      mouthOpen: _lerp(a.mouthOpen, b.mouthOpen, t),
      caption: _lerp(a.caption, b.caption, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _FaceExpression &&
      other.color == color &&
      other.eyeWidth == eyeWidth &&
      other.eyeHeight == eyeHeight &&
      other.mouthWidth == mouthWidth &&
      other.mouthHeight == mouthHeight &&
      other.eyeLift == eyeLift &&
      other.eyeTilt == eyeTilt &&
      other.brow == brow &&
      other.lid == lid &&
      other.mouthCurve == mouthCurve &&
      other.mouthOpen == mouthOpen &&
      other.caption == caption;

  @override
  int get hashCode => Object.hash(
    color,
    eyeWidth,
    eyeHeight,
    mouthWidth,
    mouthHeight,
    eyeLift,
    eyeTilt,
    brow,
    lid,
    mouthCurve,
    mouthOpen,
    caption,
  );
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _atLeast(double value, double minimum) =>
    value < minimum ? minimum : value;

/// Parpadeo lento y finito: no se repite ni decide nada, solo modula el párpado
/// mientras la expresión recibida sigue siendo ESPERA.
double _blinkAmount(double t) {
  if (t <= 0.30 || t >= 0.70) return 0;
  final close = Curves.easeInOut.transform(((t - 0.30) / 0.12).clamp(0.0, 1.0));
  final open = Curves.easeInOut.transform(((0.70 - t) / 0.12).clamp(0.0, 1.0));
  return (close * open).clamp(0.0, 1.0);
}

class _NovaFaceState extends State<NovaFace> with TickerProviderStateMixin {
  static const Duration _transitionDuration = Duration(milliseconds: 200);
  static const Duration _blinkDuration = Duration(milliseconds: 1600);

  late final AnimationController _transition;
  late final AnimationController _blink;
  late _FaceExpression _from;
  late _FaceExpression _to;
  late NovaVoiceState _outgoingState;

  @override
  void initState() {
    super.initState();
    _transition = AnimationController(
      vsync: this,
      duration: _transitionDuration,
      value: 1,
    )..addListener(_onAnimationTick);
    _blink = AnimationController(
      vsync: this,
      duration: _blinkDuration,
    )..addListener(_onAnimationTick);

    _from = _expressionFor(widget.state);
    _to = _from;
    _outgoingState = widget.state;
    if (widget.state == NovaVoiceState.espera) {
      _blink.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(NovaFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == widget.state) return;

    final current = _currentExpression;
    // Si la transición anterior iba por la mitad, conservamos el icono que
    // todavía se veía para que el cruce no dé un salto.
    _outgoingState =
        _transition.value < 0.5 ? _outgoingState : oldWidget.state;
    _from = current;
    _to = _expressionFor(widget.state);
    _transition
      ..reset()
      ..forward();

    if (widget.state == NovaVoiceState.espera) {
      _blink.forward(from: 0);
    } else {
      _blink
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _transition.removeListener(_onAnimationTick);
    _blink.removeListener(_onAnimationTick);
    _transition.dispose();
    _blink.dispose();
    super.dispose();
  }

  void _onAnimationTick() {
    if (mounted) setState(() {});
  }

  _FaceExpression get _currentExpression => _FaceExpression.lerp(
    _from,
    _to,
    Curves.easeInOut.transform(_transition.value),
  );

  @override
  Widget build(BuildContext context) {
    final expression = _currentExpression;
    final progress = _transition.value;
    final blink = widget.state == NovaVoiceState.espera
        ? _blinkAmount(_blink.value)
        : 0.0;
    final borderWidth = widget.size >= 80 ? 3.0 : 2.0;

    return Semantics(
      container: true,
      label: 'Estado ${widget.state.label}',
      hint: widget.state.summary,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: NovaColors.surface,
          borderRadius: NovaShape.face,
          border: Border.all(color: expression.color, width: borderWidth),
          boxShadow: NovaShadow.card,
        ),
        child: ExcludeSemantics(
          child: CustomPaint(
            key: const Key('nova-face-glyphs'),
            painter: _FacePainter(
              expression: expression,
              outgoingIcon: _iconFor(_outgoingState),
              incomingIcon: _iconFor(widget.state),
              iconProgress: progress,
              blink: blink,
            ),
          ),
        ),
      ),
    );
  }

  static _FaceExpression _expressionFor(NovaVoiceState state) {
    return switch (state) {
      NovaVoiceState.espera => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: 0,
        eyeTilt: 0,
        brow: 0,
        lid: 0.25,
        mouthCurve: 0,
        mouthOpen: 0,
        caption: 0,
      ),
      NovaVoiceState.escucha => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: 0,
        eyeTilt: 0,
        brow: 0,
        lid: 0,
        mouthCurve: 0,
        mouthOpen: 0.2,
        caption: 0,
      ),
      NovaVoiceState.procesamiento => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: -0.045,
        eyeTilt: 0,
        brow: 0.2,
        lid: 0,
        mouthCurve: 0,
        mouthOpen: 0,
        caption: 0,
      ),
      NovaVoiceState.ejecucion => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: 0,
        eyeTilt: 0,
        brow: 0.25,
        lid: 0.2,
        mouthCurve: 0.05,
        mouthOpen: 0,
        caption: 0,
      ),
      NovaVoiceState.respuesta => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: -0.01,
        eyeTilt: 0,
        brow: 0,
        lid: 0,
        mouthCurve: 0.15,
        mouthOpen: 0.9,
        caption: 1,
      ),
      NovaVoiceState.notificacion => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: -0.02,
        eyeTilt: 0,
        brow: 1,
        lid: 0,
        mouthCurve: 0.35,
        mouthOpen: 0.55,
        caption: 0,
      ),
      NovaVoiceState.error => _FaceExpression(
        color: state.color,
        eyeWidth: state.eyeWidth,
        eyeHeight: state.eyeHeight,
        mouthWidth: state.mouthWidth,
        mouthHeight: state.mouthHeight,
        eyeLift: 0,
        eyeTilt: 0.22,
        brow: 0.7,
        lid: 0.1,
        mouthCurve: -0.9,
        mouthOpen: 0,
        caption: -1,
      ),
    };
  }

  static _FaceIcon _iconFor(NovaVoiceState state) => switch (state) {
    NovaVoiceState.espera => _FaceIcon.none,
    NovaVoiceState.escucha => _FaceIcon.wave,
    NovaVoiceState.procesamiento => _FaceIcon.dots,
    NovaVoiceState.ejecucion => _FaceIcon.action,
    NovaVoiceState.respuesta => _FaceIcon.speaker,
    NovaVoiceState.notificacion => _FaceIcon.bell,
    NovaVoiceState.error => _FaceIcon.warning,
  };
}

class _FacePainter extends CustomPainter {
  const _FacePainter({
    required this.expression,
    required this.outgoingIcon,
    required this.incomingIcon,
    required this.iconProgress,
    required this.blink,
  });

  final _FaceExpression expression;
  final _FaceIcon outgoingIcon;
  final _FaceIcon incomingIcon;
  final double iconProgress;
  final double blink;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final k = size.width / 112;
    final eyeGap = (size.width * 0.21).clamp(6.0, 24.0);
    final eyeY = size.height * (0.38 + expression.eyeLift);
    final eyeW = _atLeast(expression.eyeWidth * k, 2);
    final visibleEyeH = _atLeast(
      expression.eyeHeight *
          k *
          (1 - expression.lid) *
          (1 - 0.92 * blink),
      1,
    );

    final stroke = Paint()
      ..color = expression.color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = (size.width * 0.018).clamp(1.2, 2.4);
    final fill = Paint()
      ..color = expression.color
      ..style = PaintingStyle.fill;
    final ink = Paint()
      ..color = NovaColors.ink
      ..style = PaintingStyle.fill;

    // Cejas: elevación sorprendida o ceño de confusión.
    if (expression.brow > 0.01) {
      final browPaint = Paint()
        ..color = expression.color.withValues(
          alpha: (expression.brow * 0.75).clamp(0.0, 1.0),
        )
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke.strokeWidth;
      for (final side in <double>[-1, 1]) {
        final x = cx + side * eyeGap / 2;
        final lift = size.height * 0.035 * expression.brow;
        final tilt = expression.eyeTilt * side * size.height * 0.05;
        canvas.drawLine(
          Offset(x - eyeW * 0.55, eyeY - visibleEyeH - lift + tilt),
          Offset(x + eyeW * 0.55, eyeY - visibleEyeH - lift - tilt),
          browPaint,
        );
      }
    }

    for (final side in <double>[-1, 1]) {
      canvas.save();
      canvas.translate(cx + side * eyeGap / 2, eyeY);
      canvas.rotate(expression.eyeTilt * side);
      final radius = Radius.circular(
        visibleEyeH < eyeW ? visibleEyeH / 2 : eyeW / 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: eyeW,
            height: visibleEyeH,
          ),
          radius,
        ),
        ink,
      );
      canvas.restore();
    }

    _drawMouth(canvas, size, cx, ink, stroke);
    _drawCaption(canvas, size, cx, stroke);

    final iconY = size.height * 0.84;
    final iconW = (size.width * 0.22).clamp(8.0, 24.0);
    final iconH = (size.height * 0.13).clamp(5.0, 14.0);
    if (outgoingIcon != _FaceIcon.none && iconProgress < 1) {
      _drawIcon(
        canvas,
        outgoingIcon,
        cx,
        iconY,
        iconW,
        iconH,
        stroke,
        fill,
        1 - iconProgress,
      );
    }
    if (incomingIcon != _FaceIcon.none && iconProgress > 0) {
      _drawIcon(
        canvas,
        incomingIcon,
        cx,
        iconY,
        iconW,
        iconH,
        stroke,
        fill,
        iconProgress,
      );
    }
  }

  void _drawMouth(
    Canvas canvas,
    Size size,
    double cx,
    Paint ink,
    Paint stroke,
  ) {
    final my = size.height * 0.60;
    final k = size.width / 112;
    final mw = _atLeast(expression.mouthWidth * k, 2);
    final mh = _atLeast(expression.mouthHeight * k, 2);

    if (expression.mouthOpen > 0.3) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, my),
          width: mw,
          height: mh + expression.mouthOpen * size.height * 0.045,
        ),
        ink,
      );
      return;
    }

    if (expression.mouthCurve.abs() > 0.2) {
      final bend = expression.mouthCurve * size.height * 0.05;
      final path = Path()
        ..moveTo(cx - mw / 2, my)
        ..quadraticBezierTo(cx, my + bend, cx + mw / 2, my);
      canvas.drawPath(
        path,
        Paint()
          ..color = NovaColors.ink
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = _atLeast(mh, stroke.strokeWidth),
      );
      return;
    }

    final radius = Radius.circular(mh < mw ? mh / 2 : mw / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, my), width: mw, height: mh),
        radius,
      ),
      ink,
    );
  }

  /// Subtítulo esquemático de RESPUESTA (dos trazos) y confusión de ERROR
  /// (trazo quebrado). No es texto ni audio simulado.
  void _drawCaption(Canvas canvas, Size size, double cx, Paint stroke) {
    if (expression.caption.abs() <= 0.05) return;
    final paint = Paint()
      ..color = expression.color.withValues(
        alpha: (expression.caption.abs() * 0.7).clamp(0.0, 1.0),
      )
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = (size.width * 0.012).clamp(1.0, 2.0);
    final y = size.height * 0.72;
    final w = (size.width * 0.20).clamp(7.0, 22.0);

    if (expression.caption > 0) {
      canvas.drawLine(Offset(cx - w / 2, y), Offset(cx + w / 2, y), paint);
      canvas.drawLine(
        Offset(cx - w / 3, y + size.height * 0.035),
        Offset(cx + w / 5, y + size.height * 0.035),
        paint,
      );
    } else {
      final path = Path()
        ..moveTo(cx - w / 2, y + size.height * 0.02)
        ..lineTo(cx - w / 6, y - size.height * 0.02)
        ..lineTo(cx + w / 6, y + size.height * 0.02)
        ..lineTo(cx + w / 2, y - size.height * 0.02);
      canvas.drawPath(path, paint);
    }
  }

  void _drawIcon(
    Canvas canvas,
    _FaceIcon icon,
    double cx,
    double cy,
    double w,
    double h,
    Paint stroke,
    Paint fill,
    double alpha,
  ) {
    if (alpha <= 0) return;
    final outline = Paint()
      ..color = stroke.color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = stroke.strokeWidth;
    final solid = Paint()
      ..color = fill.color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;

    switch (icon) {
      case _FaceIcon.none:
        return;
      case _FaceIcon.wave:
        canvas.drawPath(
          Path()
            ..moveTo(cx - w / 2, cy)
            ..quadraticBezierTo(cx - w / 3, cy - h / 2, cx - w / 6, cy)
            ..quadraticBezierTo(cx, cy + h / 2, cx + w / 6, cy)
            ..quadraticBezierTo(cx + w / 3, cy - h / 2, cx + w / 2, cy),
          outline,
        );
      case _FaceIcon.dots:
        final r = _atLeast(h * 0.16, 1.2);
        for (final dx in <double>[-w * 0.28, 0, w * 0.28]) {
          canvas.drawCircle(Offset(cx + dx, cy), r, solid);
        }
      case _FaceIcon.action:
        canvas.drawCircle(Offset(cx, cy), h * 0.42, outline);
        canvas.drawLine(
          Offset(cx, cy),
          Offset(cx, cy - h * 0.26),
          outline,
        );
        canvas.drawLine(
          Offset(cx, cy),
          Offset(cx + w * 0.18, cy + h * 0.05),
          outline,
        );
      case _FaceIcon.speaker:
        canvas.drawPath(
          Path()
            ..moveTo(cx - w * 0.42, cy - h * 0.18)
            ..lineTo(cx - w * 0.18, cy - h * 0.18)
            ..lineTo(cx + w * 0.08, cy - h * 0.42)
            ..lineTo(cx + w * 0.08, cy + h * 0.42)
            ..lineTo(cx - w * 0.18, cy + h * 0.18)
            ..lineTo(cx - w * 0.42, cy + h * 0.18)
            ..close(),
          outline,
        );
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx + w * 0.12, cy), radius: h * 0.3),
          -0.8,
          1.6,
          false,
          outline,
        );
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx + w * 0.12, cy), radius: h * 0.52),
          -0.8,
          1.6,
          false,
          outline,
        );
      case _FaceIcon.bell:
        canvas.drawPath(
          Path()
            ..moveTo(cx - w * 0.32, cy + h * 0.22)
            ..lineTo(cx - w * 0.24, cy - h * 0.12)
            ..quadraticBezierTo(
              cx,
              cy - h * 0.6,
              cx + w * 0.24,
              cy - h * 0.12,
            )
            ..lineTo(cx + w * 0.32, cy + h * 0.22)
            ..close(),
          outline,
        );
        canvas.drawLine(
          Offset(cx - w * 0.36, cy + h * 0.22),
          Offset(cx + w * 0.36, cy + h * 0.22),
          outline,
        );
        canvas.drawCircle(
          Offset(cx, cy + h * 0.36),
          _atLeast(h * 0.1, 1),
          solid,
        );
      case _FaceIcon.warning:
        canvas.drawPath(
          Path()
            ..moveTo(cx, cy - h * 0.45)
            ..lineTo(cx + w * 0.42, cy + h * 0.38)
            ..lineTo(cx - w * 0.42, cy + h * 0.38)
            ..close(),
          outline,
        );
        canvas.drawLine(
          Offset(cx, cy - h * 0.12),
          Offset(cx, cy + h * 0.12),
          outline,
        );
        canvas.drawCircle(
          Offset(cx, cy + h * 0.27),
          _atLeast(h * 0.07, 1),
          solid,
        );
    }
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) =>
      oldDelegate.expression != expression ||
      oldDelegate.outgoingIcon != outgoingIcon ||
      oldDelegate.incomingIcon != incomingIcon ||
      oldDelegate.iconProgress != iconProgress ||
      oldDelegate.blink != blink;
}
