import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/sprites.dart';
import '../ui/tokens.dart';

/// The Station Door scene (GDD §4.1): a 2.5D ice slab with Pip's sled on it
/// glides in from the left and settles against a rock with a soft bump.
///
/// [t] runs 0..1 over the whole splash; 1 is the settled pose (used as the
/// static frame under Reduce Motion).
class StationDoorPainter extends CustomPainter {
  StationDoorPainter(this.t);
  final double t;

  // Timeline (fractions of the 1.4 s splash).
  static const double _arrive = 0.62; // slab reaches the rock
  static const double _settle = 0.80; // squash finished

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final slabW = math.min(w * 0.46, h * 1.25);
    final slabD = slabW * 0.48; // top-face depth (foreshortened)
    final front = slabD * 0.36; // front face 18% of a tile-ish slab
    final rockR = slabW * 0.17;
    final groundY = h * 0.5;

    final rockC = Offset(w * 0.5 + slabW * 0.5 + rockR * 0.95, groundY + slabD * 0.05);
    final restLeft = rockC.dx - rockR * 0.95 - slabW;

    // Glide: a long, almost even slide that eases only at the end; then
    // the bump squash (8%, easeOutBack feel) when it meets the rock.
    double x;
    double squash = 0;
    if (t < _arrive) {
      final u = t / _arrive;
      final eased = 1 - math.pow(1 - u, 2.2).toDouble();
      x = -slabW - 24 + (restLeft + slabW + 24) * eased;
    } else {
      x = restLeft;
      final u = ((t - _arrive) / (_settle - _arrive)).clamp(0.0, 1.0);
      squash = math.sin(u * math.pi) * (1 - u * 0.4);
    }
    final shake = t > _arrive && t < _settle
        ? math.sin((t - _arrive) * 120) * 1.2 * (1 - (t - _arrive) / (_settle - _arrive))
        : 0.0;

    // Sea pool under the scene: a soft wash of the deep sea, so the slab
    // floats rather than sits on paper.
    final pool = Rect.fromCenter(center: Offset(w / 2, groundY + slabD * 0.15), width: w * 0.92, height: slabD * 1.9);
    canvas.drawOval(pool, Paint()..color = C.sea.withValues(alpha: 0.10));
    final swell = Paint()
      ..color = C.seaSwell.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = pool.center.dy + pool.height * (0.12 + i * 0.12);
      final half = pool.width * (0.32 - i * 0.07);
      canvas.drawLine(Offset(pool.center.dx - half, y), Offset(pool.center.dx + half - 30, y), swell);
    }

    // Rock (sprite when available).
    canvas.save();
    canvas.translate(shake * 0.5, 0);
    _rock(canvas, rockC, rockR);
    canvas.restore();

    // Slab: squashes along the slide (x shorter, y slightly taller), anchored at the rock.
    final sx = 1 - 0.08 * squash;
    final sy = 1 + 0.04 * squash;
    final anchor = Offset(x + slabW, groundY);
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.scale(sx, sy);
    canvas.translate(-anchor.dx, -anchor.dy);

    final top = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, groundY - slabD / 2, slabW, slabD),
      Radius.circular(slabW * 0.05),
    );
    // contact shadow on the water
    canvas.drawRRect(
      top.shift(Offset(slabW * 0.03, front + 6)),
      Paint()
        ..color = C.sea.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRRect(top.shift(Offset(0, front)), Paint()..color = C.iceSide);
    canvas.drawRect(Rect.fromLTWH(x, groundY, slabW, front), Paint()..color = C.iceSide);
    canvas.drawRRect(top, Paint()..color = C.iceTop);
    // light from the upper left: a soft sheen band on the top face
    canvas.save();
    canvas.clipRRect(top);
    canvas.drawRect(
      top.outerRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [C.snow, C.iceTop, C.iceLine.withValues(alpha: 0.6)],
          stops: const [0, 0.45, 1],
        ).createShader(top.outerRect),
    );
    final seam = Paint()
      ..color = C.iceLine
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final sxLine = x + slabW * i / 3;
      canvas.drawLine(Offset(sxLine, top.top), Offset(sxLine, top.bottom), seam);
    }
    canvas.restore();
    canvas.drawRRect(
      top,
      Paint()
        ..color = C.iceSide
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.restore();

    // Sled on the slab: slides with it, lurches forward on the bump, then settles back.
    final lurch = squash * slabW * 0.05;
    final sledC = Offset(x + slabW * 0.55 + lurch, groundY - slabD * 0.12);
    _sled(canvas, sledC, slabW * 0.36);
  }

  void _rock(Canvas canvas, Offset c, double r) {
    final img = Sprites.get('rock_a');
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(r * 0.2, r * 0.75), width: r * 2.4, height: r * 0.8),
      Paint()..color = C.rockShadow.withValues(alpha: 0.35),
    );
    if (img != null) {
      final dst = Rect.fromCenter(center: c - Offset(0, r * 0.35), width: r * 2.8, height: r * 2.8);
      canvas.drawImageRect(
        img,
        Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
    final body = Path()
      ..moveTo(c.dx - r, c.dy + r * 0.55)
      ..lineTo(c.dx - r * 0.82, c.dy - r * 0.45)
      ..lineTo(c.dx - r * 0.1, c.dy - r * 1.05)
      ..lineTo(c.dx + r * 0.75, c.dy - r * 0.6)
      ..lineTo(c.dx + r, c.dy + r * 0.5)
      ..close();
    canvas.drawPath(body, Paint()..color = C.rock);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 0.82, c.dy - r * 0.45)
        ..lineTo(c.dx - r * 0.1, c.dy - r * 1.05)
        ..lineTo(c.dx - r * 0.05, c.dy - r * 0.05)
        ..lineTo(c.dx - r * 0.6, c.dy + r * 0.2)
        ..close(),
      Paint()..color = const Color(0xFF777C85),
    );
    canvas.drawPath(
      Path()
        ..moveTo(c.dx + r * 0.75, c.dy - r * 0.6)
        ..lineTo(c.dx + r, c.dy + r * 0.5)
        ..lineTo(c.dx + r * 0.2, c.dy + r * 0.55)
        ..close(),
      Paint()..color = C.rockShadow,
    );
  }

  void _sled(Canvas canvas, Offset c, double size) {
    final img = Sprites.get('sled_pip_1');
    if (img != null) {
      final dst = Rect.fromCenter(center: c - Offset(0, size * 0.22), width: size * 1.5, height: size * 1.5);
      canvas.drawImageRect(
        img,
        Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
    final r = size / 2;
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(0, r * 0.45), width: r * 2.3, height: r * 0.5),
      Paint()..color = C.ink.withValues(alpha: 0.16),
    );
    final runner = Paint()
      ..color = C.ink
      ..strokeWidth = r * 0.09
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r, c.dy + r * 0.32)
        ..lineTo(c.dx + r * 0.75, c.dy + r * 0.32)
        ..quadraticBezierTo(c.dx + r * 1.08, c.dy + r * 0.32, c.dx + r * 1.08, c.dy + r * 0.02),
      runner,
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - r * 0.95, c.dy - r * 0.3, r * 1.6, r * 0.55),
      Radius.circular(r * 0.12),
    );
    canvas.drawRRect(body, Paint()..color = C.survey);
    canvas.drawRRect(
      body,
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // parcel on board
    canvas.drawRect(Rect.fromLTWH(c.dx - r * 0.75, c.dy - r * 0.68, r * 0.5, r * 0.4), Paint()..color = C.paperShade);
    canvas.drawRect(
      Rect.fromLTWH(c.dx - r * 0.75, c.dy - r * 0.68, r * 0.5, r * 0.4),
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Pip in front of the sled: a simple husky silhouette.
    final dog = Paint()..color = C.inkSoft;
    canvas.drawOval(Rect.fromLTWH(c.dx + r * 0.78, c.dy - r * 0.25, r * 0.7, r * 0.38), dog);
    canvas.drawCircle(Offset(c.dx + r * 1.45, c.dy - r * 0.32), r * 0.19, dog);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx + r * 1.38, c.dy - r * 0.45)
        ..lineTo(c.dx + r * 1.42, c.dy - r * 0.68)
        ..lineTo(c.dx + r * 1.53, c.dy - r * 0.47)
        ..close(),
      dog,
    );
    final leg = Paint()
      ..color = C.inkSoft
      ..strokeWidth = r * 0.07
      ..strokeCap = StrokeCap.round;
    for (final lx in [0.88, 1.0, 1.25, 1.36]) {
      canvas.drawLine(Offset(c.dx + r * lx, c.dy + r * 0.05), Offset(c.dx + r * lx, c.dy + r * 0.3), leg);
    }
    canvas.drawLine(
      Offset(c.dx + r * 0.65, c.dy - r * 0.05),
      Offset(c.dx + r * 0.85, c.dy - r * 0.08),
      Paint()
        ..color = C.ink
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(StationDoorPainter old) => old.t != t;
}
