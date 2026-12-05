import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/widgets/chart_paper.dart';

/// The route's postcard art (`assets/images/ui/route_{n}.png`) filling a
/// square, with a painted ice-chart fallback underneath (shown while the
/// image loads, or for good when it is missing).
///
/// [parallax] in -1..1 shifts the picture sideways inside its frame (the
/// hub passes the page offset × 0.3 feel; 0 under Reduce Motion).
/// [greyed] is the "route not reached" look: desaturated, washed, hatched.
class RouteArt extends StatelessWidget {
  const RouteArt({super.key, required this.route, this.parallax = 0, this.greyed = false});

  /// Route index 0..4.
  final int route;
  final double parallax;
  final bool greyed;

  static String assetFor(int route) => 'assets/images/ui/route_${route + 1}.png';

  static const _grey = ColorFilter.matrix(<double>[
    0.30, 0.55, 0.15, 0, 18, //
    0.30, 0.55, 0.15, 0, 22,
    0.30, 0.55, 0.15, 0, 26,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    // The art file is 1080² and only its middle 80% is meant to show, so it
    // is drawn at 1.25×; the spare margin is what the parallax slides into.
    Widget art = LayoutBuilder(
      builder: (context, box) {
        final side = box.biggest.shortestSide;
        final spare = side * 0.125;
        return ClipRect(
          child: Transform.translate(
            offset: Offset(-parallax.clamp(-1.0, 1.0) * spare, 0),
            child: Transform.scale(
              scale: 1.25,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: RouteArtFallbackPainter(route)),
                  Image.asset(
                    assetFor(route),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (c, e, s) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (greyed) {
      art = Stack(
        fit: StackFit.expand,
        children: [
          ColorFiltered(colorFilter: _grey, child: art),
          ColoredBox(color: C.paper.withValues(alpha: 0.38)),
          CustomPaint(painter: HatchPainter(spacing: 7, color: C.ink.withValues(alpha: 0.18))),
        ],
      );
    }
    return art;
  }
}

/// A hand-drawn ice-chart vignette per route, in palette colours only:
/// a 2.5D ice floe on the sea, chart hatching, the route's own idea
/// (rocks, snowdrifts, thin ice, blocks, the aurora) and the orange sled.
class RouteArtFallbackPainter extends CustomPainter {
  RouteArtFallbackPainter(this.route);
  final int route;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rnd = math.Random(17 + route * 31);

    // Sea with its real depth falloff (lighter toward the floe).
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.2, -0.1),
          radius: 0.9,
          colors: route == 4 ? const [C.seaSwell, Color(0xFF0E2236)] : const [C.seaSwell, C.sea],
        ).createShader(Offset.zero & size),
    );
    if (route == 4) _aurora(canvas, size);

    // Swell bands.
    final swell = Paint()
      ..color = C.iceSide.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.012;
    for (var i = 0; i < 5; i++) {
      final y = h * (0.62 + i * 0.085);
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(w * 0.3, y - h * 0.03, w * 0.55, y)
          ..quadraticBezierTo(w * 0.8, y + h * 0.03, w, y - h * 0.01),
        swell,
      );
    }

    // The floe: an irregular slab, front face first (2.5D), then the top.
    final floe = Path();
    const n = 11;
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2;
      final r = 0.30 + rnd.nextDouble() * 0.06;
      final p = Offset(w * (0.5 + math.cos(a) * r * 1.05), h * (0.48 + math.sin(a) * r * 0.72));
      if (i == 0) {
        floe.moveTo(p.dx, p.dy);
      } else {
        floe.lineTo(p.dx, p.dy);
      }
    }
    floe.close();
    final depth = h * 0.05;
    canvas.drawPath(
      floe.shift(Offset(w * 0.01, depth * 1.6)),
      Paint()..color = const Color(0xFF0A1A2A).withValues(alpha: 0.35),
    ); // contact shadow on the sea
    canvas.drawPath(floe.shift(Offset(0, depth)), Paint()..color = C.iceSide);
    canvas.drawPath(floe, Paint()..color = C.iceTop);
    canvas.save();
    canvas.clipPath(floe);
    paintHatch(canvas, Offset.zero & size, spacing: w * 0.035, color: C.iceLine);
    canvas.restore();
    canvas.drawPath(
      floe,
      Paint()
        ..color = C.iceLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.006,
    );

    // The route's idea, on the floe.
    switch (route) {
      case 0:
        _rock(canvas, Offset(w * 0.34, h * 0.40), w * 0.06);
        _rock(canvas, Offset(w * 0.68, h * 0.56), w * 0.05);
        _igloo(canvas, Offset(w * 0.64, h * 0.36), w * 0.08, C.moss);
      case 1:
        for (final c in [Offset(w * 0.32, h * 0.42), Offset(w * 0.55, h * 0.58), Offset(w * 0.70, h * 0.38)]) {
          _snow(canvas, c, w * 0.09);
        }
        _igloo(canvas, Offset(w * 0.45, h * 0.32), w * 0.07, C.plum);
      case 2:
        _thin(canvas, Rect.fromCenter(center: Offset(w * 0.42, h * 0.50), width: w * 0.26, height: h * 0.14));
        _water(canvas, Rect.fromCenter(center: Offset(w * 0.66, h * 0.40), width: w * 0.14, height: h * 0.08));
        _igloo(canvas, Offset(w * 0.68, h * 0.58), w * 0.07, C.ochre);
      case 3:
        _water(canvas, Rect.fromCenter(center: Offset(w * 0.52, h * 0.50), width: w * 0.22, height: h * 0.10));
        _block(canvas, Offset(w * 0.33, h * 0.48), w * 0.07);
        _block(canvas, Offset(w * 0.70, h * 0.38), w * 0.06);
        _rock(canvas, Offset(w * 0.40, h * 0.34), w * 0.045);
      default:
        _igloo(canvas, Offset(w * 0.40, h * 0.36), w * 0.07, C.moss);
        _igloo(canvas, Offset(w * 0.66, h * 0.40), w * 0.07, C.plum);
        _sled(canvas, Offset(w * 0.62, h * 0.60), w * 0.06, const Color(0xFFE8DCC8));
    }
    _sled(canvas, Offset(w * 0.40, h * 0.60), w * 0.065, C.survey);
  }

  void _aurora(Canvas canvas, Size size) {
    final band = Path()
      ..moveTo(0, size.height * 0.18)
      ..quadraticBezierTo(size.width * 0.4, size.height * 0.02, size.width, size.height * 0.16)
      ..lineTo(size.width, size.height * 0.26)
      ..quadraticBezierTo(size.width * 0.4, size.height * 0.12, 0, size.height * 0.30)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [C.aurora.withValues(alpha: 0.0), C.aurora.withValues(alpha: 0.55), C.aurora.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
  }

  void _shadow(Canvas canvas, Offset c, double r) => canvas.drawOval(
    Rect.fromCenter(center: c + Offset(r * 0.25, r * 0.55), width: r * 2.3, height: r * 0.9),
    Paint()..color = C.ink.withValues(alpha: 0.18),
  );

  void _rock(Canvas canvas, Offset c, double r) {
    _shadow(canvas, c, r);
    final p = Path()
      ..moveTo(c.dx - r, c.dy + r * 0.4)
      ..lineTo(c.dx - r * 0.7, c.dy - r * 0.5)
      ..lineTo(c.dx + r * 0.1, c.dy - r * 0.9)
      ..lineTo(c.dx + r, c.dy - r * 0.2)
      ..lineTo(c.dx + r * 0.8, c.dy + r * 0.5)
      ..close();
    canvas.drawPath(p, Paint()..color = C.rock);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 0.7, c.dy - r * 0.5)
        ..lineTo(c.dx + r * 0.1, c.dy - r * 0.9)
        ..lineTo(c.dx + r * 0.05, c.dy - r * 0.1)
        ..close(),
      Paint()..color = const Color(0xFF7A7F88),
    );
  }

  void _igloo(Canvas canvas, Offset c, double r, Color flag) {
    _shadow(canvas, c, r);
    final dome = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(dome, math.pi, math.pi, true, Paint()..color = C.snow);
    canvas.drawArc(
      dome,
      math.pi,
      math.pi,
      true,
      Paint()
        ..color = C.iceSide
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08,
    );
    canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.35), math.pi, math.pi, true, Paint()..color = C.sea);
    final pole = Paint()
      ..color = C.ink
      ..strokeWidth = r * 0.08;
    canvas.drawLine(c + Offset(r * 0.3, -r * 0.9), c + Offset(r * 0.3, -r * 1.7), pole);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx + r * 0.3, c.dy - r * 1.7)
        ..lineTo(c.dx + r * 0.95, c.dy - r * 1.5)
        ..lineTo(c.dx + r * 0.3, c.dy - r * 1.3)
        ..close(),
      Paint()..color = flag,
    );
  }

  void _snow(Canvas canvas, Offset c, double r) {
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(0, r * 0.15), width: r * 2.1, height: r * 1.0),
      Paint()..color = C.snowShade,
    );
    canvas.drawOval(Rect.fromCenter(center: c, width: r * 1.9, height: r * 0.8), Paint()..color = C.snow);
  }

  void _thin(Canvas canvas, Rect r) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.3));
    canvas.drawRRect(rr, Paint()..color = C.thinIce);
    canvas.save();
    canvas.clipRRect(rr);
    paintHatch(canvas, r, spacing: r.height * 0.22, color: C.ink.withValues(alpha: 0.18));
    final crack = Paint()
      ..color = C.ink.withValues(alpha: 0.3)
      ..strokeWidth = r.height * 0.05
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(r.left + r.width * 0.1, r.center.dy)
        ..lineTo(r.left + r.width * 0.35, r.top + r.height * 0.3)
        ..lineTo(r.left + r.width * 0.55, r.center.dy + r.height * 0.1)
        ..lineTo(r.left + r.width * 0.85, r.top + r.height * 0.25),
      crack,
    );
    canvas.restore();
  }

  void _water(Canvas canvas, Rect r) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.35));
    canvas.drawRRect(rr, Paint()..color = C.sea);
    canvas.drawLine(
      Offset(r.left + r.width * 0.25, r.center.dy),
      Offset(r.left + r.width * 0.6, r.center.dy),
      Paint()
        ..color = C.seaSwell
        ..strokeWidth = r.height * 0.12
        ..strokeCap = StrokeCap.round,
    );
  }

  void _block(Canvas canvas, Offset c, double r) {
    _shadow(canvas, c, r);
    final top = Rect.fromCenter(center: c - Offset(0, r * 0.25), width: r * 1.8, height: r * 1.1);
    canvas.drawRRect(
      RRect.fromRectAndRadius(top.shift(Offset(0, r * 0.45)), Radius.circular(r * 0.15)),
      Paint()..color = C.iceSide,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(top, Radius.circular(r * 0.15)), Paint()..color = C.iceTop);
    canvas.drawRRect(
      RRect.fromRectAndRadius(top, Radius.circular(r * 0.15)),
      Paint()
        ..color = C.iceSide
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08,
    );
  }

  void _sled(Canvas canvas, Offset c, double r, Color body) {
    _shadow(canvas, c, r);
    final runner = Paint()
      ..color = C.ink
      ..strokeWidth = r * 0.14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 1.1, c.dy + r * 0.45)
        ..lineTo(c.dx + r * 0.9, c.dy + r * 0.45)
        ..quadraticBezierTo(c.dx + r * 1.3, c.dy + r * 0.45, c.dx + r * 1.3, c.dy + r * 0.1),
      runner,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: r * 2, height: r * 0.8), Radius.circular(r * 0.2)),
      Paint()..color = body,
    );
    // a little parcel on board
    canvas.drawRect(
      Rect.fromCenter(center: c - Offset(r * 0.2, r * 0.6), width: r * 0.8, height: r * 0.55),
      Paint()..color = const Color(0xFFB7895A),
    );
  }

  @override
  bool shouldRepaint(RouteArtFallbackPainter old) => old.route != route;
}
