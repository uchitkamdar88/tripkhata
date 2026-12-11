import 'package:material_ui/material_ui.dart';

import '../theme/tripkhata_colors.dart';

/// Custom-painted TripKhata ledger + ₹ brand mark matching the Stitch design.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 48,
    this.borderRadius = 16,
  });

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tk = context.tkColors;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: scheme.brightness == Brightness.light
            ? [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Center(
        child: CustomPaint(
          size: Size.square(size * 0.56),
          painter: _BrandMarkPainter(
            frameColor: scheme.onPrimaryContainer,
            rupeeColor: tk.brandAmber,
          ),
        ),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter({
    required this.frameColor,
    required this.rupeeColor,
  });

  final Color frameColor;
  final Color rupeeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 24;
    final scaleY = size.height / 24;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final framePaint = Paint()
      ..color = frameColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 4, 16, 16),
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, framePaint);

    final rupeePaint = Paint()
      ..color = rupeeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(8, 9)
      ..lineTo(16, 9)
      ..moveTo(8, 12.5)
      ..lineTo(14, 12.5)
      ..moveTo(10.5, 9)
      ..lineTo(10.5, 16.5)
      ..lineTo(12.5, 14.5)
      ..lineTo(14.5, 16.5);

    canvas.drawPath(path, rupeePaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter oldDelegate) =>
      frameColor != oldDelegate.frameColor ||
      rupeeColor != oldDelegate.rupeeColor;
}
