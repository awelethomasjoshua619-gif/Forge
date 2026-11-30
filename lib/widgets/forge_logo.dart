import 'package:flutter/material.dart';
import '../core/theme/forge_theme.dart';

/// Original FORGE wordmark lockup. The emblem is drawn in code so it is
/// scalable and does not depend on a third-party logo asset.
class ForgeLogo extends StatelessWidget {
  final bool compact;
  final bool light;
  const ForgeLogo({super.key, this.compact = false, this.light = false});

  @override
  Widget build(BuildContext context) {
    final foreground = light ? Colors.white : ForgeTheme.textPrimary;
    final emblemSize = compact ? 28.0 : 38.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: emblemSize,
          height: emblemSize,
          child: CustomPaint(
            painter: _ForgeEmblemPainter(
              color: light ? Colors.black : Colors.white,
              backgroundColor: light ? Colors.white : const Color(0xFF141414),
              isDarkTheme: !light,
            ),
          ),
        ),
        SizedBox(width: compact ? 8 : 10),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('FORGE', style: ForgeTheme.brandFont(fontSize: compact ? 19 : 25, color: foreground, letterSpacing: 2.8)),
            if (!compact)
              Text('STRONGER TOGETHER', style: TextStyle(color: light ? Colors.white70 : ForgeTheme.textSecondary, fontSize: 8, fontWeight: FontWeight.w700, letterSpacing: 2.0)),
          ],
        ),
      ],
    );
  }
}

class _ForgeEmblemPainter extends CustomPainter {
  final Color color;
  final Color backgroundColor;
  final bool isDarkTheme;

  const _ForgeEmblemPainter({
    required this.color,
    required this.backgroundColor,
    this.isDarkTheme = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Dark rounded background container matching the new logo
    final bgPaint = Paint()
      ..color = isDarkTheme ? Colors.black : Colors.white
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = isDarkTheme ? const Color(0xFF282828) : const Color(0xFFE5E7EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(w * 0.22),
    );
    canvas.drawRRect(rrect, bgPaint);
    canvas.drawRRect(rrect, borderPaint);

    // Centered Equilateral Triangle with crisp vector stroke
    final strokePaint = Paint()
      ..color = isDarkTheme ? Colors.white : Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.08
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.square;

    final topX = w * 0.50;
    final topY = h * 0.23;
    final botLeftX = w * 0.23;
    final botLeftY = h * 0.73;
    final botRightX = w * 0.77;
    final botRightY = h * 0.73;

    final path = Path()
      ..moveTo(topX, topY)
      ..lineTo(botRightX, botRightY)
      ..lineTo(botLeftX, botLeftY)
      ..close();

    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ForgeEmblemPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.isDarkTheme != isDarkTheme;
}
