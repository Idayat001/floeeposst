import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../ui/widgets/chart_paper.dart';

/// The four notch states on a route dial (GDD §4.2).
enum NotchState { delivered, next, open, closed }

/// Geometry shared by the dial's painters and its notch widgets.
class DialGeometry {
  DialGeometry(this.diameter, this.count);

  final double diameter;

  /// Number of floes on the route (8–14).
  final int count;

  static const double notch = S.minTap; // 48 dp markers
  double get outerR => diameter / 2;
  Offset get center => Offset(outerR, outerR);

  /// Radius of the ring the notches sit on (paw marks go outside it).
  double get ringR => outerR - 13 - notch / 2;

  /// Radius of the route art circle inside the ring.
  double get artR => ringR - notch / 2 - 10;

  /// Clock position of notch [i]: 12 o'clock first, then clockwise.
  double angleOf(int i) => -math.pi / 2 + i * 2 * math.pi / count;

  Offset notchCenter(int i) => center + Offset(math.cos(angleOf(i)), math.sin(angleOf(i))) * ringR;

  /// Smallest diameter that keeps [count] 48 dp notches apart (4 dp gaps).
  static double minDiameterFor(int count) => (count * (notch + 4)) / (2 * math.pi) * 2 + 2 * (13 + notch / 2);
}

/// Paints the dial body behind the notches: the route trail through the
/// notch positions (solid where delivered, dashed ahead), the graduated
/// bezel round the art (it turns as the carousel is swiped, like a dial
/// being set) and the tiny pawprints outside delivered notches.
class DialBodyPainter extends CustomPainter {
  DialBodyPainter({required this.geo, required this.states, required this.paws, required this.turn});

  final DialGeometry geo;
  final List<NotchState> states;

  /// Best pawprints per notch (0 when not delivered).
  final List<int> paws;

  /// Bezel rotation in radians.
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = geo.center;
    final n = geo.count;

    // Soft paper disc so the dial reads as one object on the chart.
    canvas.drawCircle(
      c + const Offset(0, 3),
      geo.outerR - 4,
      Paint()
        ..color = C.ink.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(c, geo.outerR - 4, Paint()..color = C.paper);
    canvas.drawCircle(
      c,
      geo.outerR - 4,
      Paint()
        ..color = C.ink.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // Route trail: an arc from the first notch to the last, leaving the gap
    // between them as the start mark.
    final ring = Rect.fromCircle(center: c, radius: geo.ringR);
    final step = 2 * math.pi / n;
    final solid = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final dashed = Paint()
      ..color = C.inkSoft.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n - 1; i++) {
      final a0 = geo.angleOf(i);
      final done =
          states[i] == NotchState.delivered && states[i + 1] == NotchState.delivered ||
          states[i] == NotchState.delivered && states[i + 1] == NotchState.next;
      if (done) {
        canvas.drawArc(ring, a0, step, false, solid);
      } else {
        const dashes = 5;
        final d = step / (dashes * 2);
        for (var k = 0; k < dashes; k++) {
          canvas.drawArc(ring, a0 + d * (2 * k + 0.5), d, false, dashed);
        }
      }
    }
    // A small chevron on the trail after the first notch: the route runs
    // clockwise from 12 o'clock.
    final ca = geo.angleOf(0) + step / 2;
    final at = c + Offset(math.cos(ca), math.sin(ca)) * geo.ringR;
    final fwd = Offset(-math.sin(ca), math.cos(ca));
    final side = Offset(math.cos(ca), math.sin(ca));
    canvas.drawPath(
      Path()
        ..moveTo((at - fwd * 3 + side * 4.5).dx, (at - fwd * 3 + side * 4.5).dy)
        ..lineTo((at + fwd * 3).dx, (at + fwd * 3).dy)
        ..lineTo((at - fwd * 3 - side * 4.5).dx, (at - fwd * 3 - side * 4.5).dy),
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Graduated bezel just outside the art.
    final tick = Paint()
      ..color = C.inkSoft.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    final r0 = geo.artR + 2;
    for (var k = 0; k < 72; k++) {
      final a = k * math.pi / 36 + turn;
      final long = k % 6 == 0;
      final u = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + u * r0, c + u * (r0 + (long ? 7 : 3.5)), tick..strokeWidth = long ? 1.5 : 1);
    }

    // Pawprints outside each delivered notch, side by side along the rim.
    final pawR = geo.outerR - 7.5;
    for (var i = 0; i < n; i++) {
      final k = paws[i];
      if (k <= 0) continue;
      final a = geo.angleOf(i);
      const gap = 10.5;
      for (var j = 0; j < k; j++) {
        final along = (j - (k - 1) / 2) * gap;
        final pa = a + along / pawR;
        final pc = c + Offset(math.cos(pa), math.sin(pa)) * pawR;
        paintPaw(canvas, pc, 4.6, C.ink, rotation: pa + math.pi / 2);
      }
    }
  }

  @override
  bool shouldRepaint(DialBodyPainter old) =>
      old.turn != turn || old.geo.diameter != geo.diameter || !_same(old.states, states) || !_same(old.paws, paws);

  static bool _same<E>(List<E> a, List<E> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// A tiny filled pawprint centred on [c], about 2r wide.
void paintPaw(Canvas canvas, Offset c, double r, Color color, {double rotation = 0}) {
  final p = Paint()..color = color;
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(rotation);
  canvas.drawOval(Rect.fromCenter(center: Offset(0, r * 0.35), width: r * 1.35, height: r * 1.1), p);
  for (final o in [
    Offset(-r * 0.92, -r * 0.35),
    Offset(-r * 0.36, -r * 0.92),
    Offset(r * 0.36, -r * 0.92),
    Offset(r * 0.92, -r * 0.35),
  ]) {
    canvas.drawOval(Rect.fromCenter(center: o, width: r * 0.55, height: r * 0.7), p);
  }
  canvas.restore();
}

/// One 48 dp floe notch disc (the numeral is a Text widget on top).
class NotchPainter extends CustomPainter {
  NotchPainter(this.state);
  final NotchState state;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    final ring = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // soft lift so markers sit on the chart, not in it
    canvas.drawCircle(
      c + const Offset(0, 2),
      r,
      Paint()
        ..color = C.ink.withValues(alpha: state == NotchState.closed ? 0.0 : 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    switch (state) {
      case NotchState.delivered:
        canvas.drawCircle(c, r, Paint()..color = C.ink);
      case NotchState.next:
        canvas.drawCircle(c, r, Paint()..color = C.survey);
        canvas.drawCircle(c, r, ring);
        // Double ring: the "you are here" mark, so the next floe never
        // relies on its colour alone.
        canvas.drawCircle(c, r - 5, ring..strokeWidth = 1.5);
      case NotchState.open:
        canvas.drawCircle(c, r, Paint()..color = C.paper);
        canvas.drawCircle(c, r, ring);
      case NotchState.closed:
        canvas.drawCircle(c, r, Paint()..color = C.paperShade);
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
        paintHatch(canvas, Offset.zero & size, spacing: 5, color: C.ink.withValues(alpha: 0.22));
        canvas.restore();
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = C.inkSoft
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
    }
  }

  @override
  bool shouldRepaint(NotchPainter old) => old.state != state;
}

/// The route name lettered along the inner top edge of the art circle, on
/// a paper band, like a chart's curved place-name.
class ArcLabelPainter extends CustomPainter {
  ArcLabelPainter({required this.text, required this.center, required this.radius, required this.fontSize});

  final String text;
  final Offset center;

  /// Radius of the art circle; the band sits just inside it.
  final double radius;
  final double fontSize;

  static const double maxSweep = 2.5; // radians, ≈ 143°

  @override
  void paint(Canvas canvas, Size size) {
    final letters = text.toUpperCase().split('');
    var fs = fontSize;
    List<TextPainter> lay(double f) => [
      for (final ch in letters)
        TextPainter(
          text: TextSpan(
            text: ch,
            style: TextStyle(fontFamily: T.family, fontSize: f, fontWeight: FontWeight.w700, color: C.ink, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    var tps = lay(fs);
    double spacingOf(double f) => f * 0.14;
    double width(List<TextPainter> t, double f) => t.fold(0.0, (a, p) => a + p.width) + spacingOf(f) * (t.length - 1);

    double band = fs * 1.15 + 8;
    double rText = radius - band / 2;
    var total = width(tps, fs);
    if (total / rText > maxSweep) {
      fs = fs * maxSweep * rText / total;
      tps = lay(fs);
      band = fs * 1.15 + 8;
      rText = radius - band / 2;
      total = width(tps, fs);
    }
    final sweep = total / rText;
    final start = -math.pi / 2 - sweep / 2;

    // Paper band behind the letters (art keeps showing past its ends).
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: rText),
      start - 0.12,
      sweep + 0.24,
      false,
      Paint()
        ..color = C.paper.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = band
        ..strokeCap = StrokeCap.round,
    );

    var acc = 0.0;
    final sp = spacingOf(fs);
    for (final tp in tps) {
      final mid = start + (acc + tp.width / 2) / rText;
      canvas.save();
      canvas.translate(center.dx + math.cos(mid) * rText, center.dy + math.sin(mid) * rText);
      canvas.rotate(mid + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      acc += tp.width + sp;
    }
  }

  @override
  bool shouldRepaint(ArcLabelPainter old) =>
      old.text != text || old.radius != radius || old.fontSize != fontSize || old.center != center;
}
