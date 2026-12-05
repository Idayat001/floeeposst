import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';

/// Ice-chart hatching (DESIGN_LANGUAGE §1): 45° lines, 1 px ink at 12%.
/// The caller clips; this fills [rect] edge to edge.
void paintHatch(Canvas canvas, Rect rect, {double spacing = 6, Color? color, double width = 1}) {
  final p = Paint()
    ..color = color ?? C.ink.withValues(alpha: 0.12)
    ..strokeWidth = width;
  final h = rect.height;
  for (var x = rect.left - h; x < rect.right; x += spacing) {
    canvas.drawLine(Offset(x, rect.bottom), Offset(x + h, rect.top), p);
  }
}

/// Fills its box with ice-chart hatching (clip it with a ClipOval/ClipRRect).
class HatchPainter extends CustomPainter {
  const HatchPainter({this.spacing = 6, this.color});
  final double spacing;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) => paintHatch(canvas, Offset.zero & size, spacing: spacing, color: color);

  @override
  bool shouldRepaint(HatchPainter old) => old.spacing != spacing || old.color != color;
}

/// The chart-paper ground used behind the hub and the splash: paper with a
/// faint graticule (meridian and parallel lines) and one soft depth contour.
class ChartPaperBackground extends StatelessWidget {
  const ChartPaperBackground({super.key, this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _GraticulePainter(), child: child ?? const SizedBox.expand());
}

class _GraticulePainter extends CustomPainter {
  const _GraticulePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = C.paper);
    final grid = Paint()
      ..color = C.ink.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    // Parallels: gently curved, like a polar projection.
    for (var y = 64.0; y < size.height; y += 96) {
      final path = Path()..moveTo(0, y);
      path.quadraticBezierTo(size.width / 2, y - 18, size.width, y);
      canvas.drawPath(path, grid..style = PaintingStyle.stroke);
    }
    // Meridians converging slightly toward the top.
    for (var i = -2; i <= 6; i++) {
      final xb = size.width / 4 * i;
      final xt = size.width / 2 + (xb - size.width / 2) * 0.82;
      canvas.drawLine(Offset(xt, 0), Offset(xb, size.height), grid);
    }
    // One depth contour in the lower half, dashed like a sounding line.
    final contour = Paint()
      ..color = C.inkSoft.withValues(alpha: 0.10)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final c = Offset(size.width * 0.15, size.height * 1.02);
    final r = size.width * 0.75;
    const dash = 0.035;
    for (var a = -math.pi / 2; a < 0.1; a += dash * 2) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, dash, false, contour);
    }
  }

  @override
  bool shouldRepaint(_GraticulePainter old) => false;
}
