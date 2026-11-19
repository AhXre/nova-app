import 'package:material_ui/material_ui.dart';

import '../theme/nova_colors.dart';
import '../theme/nova_shape.dart';

class NovaQrMock extends StatelessWidget {
  const NovaQrMock({super.key});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: NovaColors.mist,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: NovaColors.surface,
                  borderRadius: NovaShape.medium,
                ),
                padding: const EdgeInsets.all(12),
                child: CustomPaint(painter: const _QrPainter()),
              ),
            ),
            const _Corner(top: true, left: true),
            const _Corner(top: true, left: false),
            const _Corner(top: false, left: true),
            const _Corner(top: false, left: false),
            Positioned(
              left: 24,
              right: 24,
              top: 64,
              child: Container(
                height: 2,
                color: NovaColors.primary,
              ),
            ),
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: NovaColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x2E3F55D6),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.face, color: Colors.white, size: 24),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({required this.top, required this.left});

  final bool top;
  final bool left;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top ? 8 : null,
      bottom: top ? null : 8,
      left: left ? 8 : null,
      right: left ? null : 8,
      child: SizedBox(
        width: 24,
        height: 24,
        child: CustomPaint(
          painter: _CornerPainter(top: top, left: left),
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter({required this.top, required this.left});

  final bool top;
  final bool left;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = NovaColors.primary
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final horizontalY = top ? 0.0 : size.height;
    final verticalX = left ? 0.0 : size.width;
    final direction = left ? 1.0 : -1.0;
    final verticalDirection = top ? 1.0 : -1.0;

    canvas.drawLine(
      Offset(verticalX, horizontalY),
      Offset(verticalX + 12 * direction, horizontalY),
      paint,
    );
    canvas.drawLine(
      Offset(verticalX, horizontalY),
      Offset(verticalX, horizontalY + 12 * verticalDirection),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerPainter oldDelegate) =>
      oldDelegate.top != top || oldDelegate.left != left;
}

class _QrPainter extends CustomPainter {
  const _QrPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 100;
    final dark = Paint()..color = NovaColors.ink;

    void finder(double x, double y) {
      final outline = Paint()
        ..color = NovaColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * unit;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x * unit, y * unit, 24 * unit, 24 * unit),
          Radius.circular(4 * unit),
        ),
        outline,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((x + 8) * unit, (y + 8) * unit, 8 * unit, 8 * unit),
          Radius.circular(2 * unit),
        ),
        dark,
      );
    }

    finder(2, 2);
    finder(74, 2);
    finder(2, 74);

    const modules = <List<int>>[
      <int>[32, 4, 6, 6],
      <int>[44, 2, 4, 10],
      <int>[56, 6, 6, 6],
      <int>[68, 12, 4, 6],
      <int>[32, 16, 8, 4],
      <int>[46, 18, 4, 8],
      <int>[60, 20, 6, 4],
      <int>[4, 34, 6, 6],
      <int>[16, 32, 4, 10],
      <int>[28, 36, 8, 4],
      <int>[42, 32, 4, 6],
      <int>[54, 34, 6, 8],
      <int>[68, 30, 6, 6],
      <int>[82, 36, 6, 4],
      <int>[8, 48, 10, 4],
      <int>[26, 46, 4, 8],
      <int>[38, 50, 6, 6],
      <int>[52, 48, 4, 10],
      <int>[66, 52, 8, 4],
      <int>[80, 48, 4, 8],
      <int>[4, 62, 6, 8],
      <int>[18, 64, 8, 4],
      <int>[34, 60, 4, 10],
      <int>[48, 66, 6, 4],
      <int>[62, 62, 4, 8],
      <int>[76, 66, 8, 4],
      <int>[30, 84, 8, 6],
      <int>[44, 82, 4, 8],
      <int>[56, 86, 8, 4],
      <int>[70, 84, 4, 6],
      <int>[82, 88, 6, 4],
    ];

    for (final module in modules) {
      canvas.drawRect(
        Rect.fromLTWH(
          module[0] * unit,
          module[1] * unit,
          module[2] * unit,
          module[3] * unit,
        ),
        dark,
      );
    }

    canvas.drawRect(
      Rect.fromLTWH(32 * unit, 32 * unit, 12 * unit, 12 * unit),
      dark,
    );
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) => false;
}
