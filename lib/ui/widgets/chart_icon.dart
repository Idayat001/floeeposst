import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';

/// The game's own drawn icon set (DESIGN_LANGUAGE §5): one 2 dp stroke,
/// rounded caps. No emoji, no stock icons.
enum ChartGlyph {
  fish,
  compass,
  stamp,
  undo,
  restart,
  bell,
  book,
  paw,
  album,
  dateStamp,
  back,
  close,
  check,
  lock,
  pennant,
  kennel,
  clipboard,
  arrowUp,
}

class ChartIcon extends StatelessWidget {
  const ChartIcon(this.glyph, {super.key, this.size = 24, this.color = C.ink, this.fill});

  final ChartGlyph glyph;
  final double size;
  final Color color;

  /// Optional fill for closed shapes (e.g. a pawprint earned).
  final Color? fill;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GlyphPainter(glyph, color, fill)),
      );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.g, this.color, this.fill);
  final ChartGlyph g;
  final Color color;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.scale(s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final f = fill == null ? null : (Paint()..color = fill!);
    switch (g) {
      case ChartGlyph.fish:
        final body = Path()
          ..moveTo(3, 12)
          ..quadraticBezierTo(9, 5, 16, 12)
          ..quadraticBezierTo(9, 19, 3, 12)
          ..close();
        if (f != null) canvas.drawPath(body, f);
        canvas.drawPath(body, p);
        canvas.drawPath(
            Path()
              ..moveTo(16, 12)
              ..lineTo(21, 8)
              ..lineTo(21, 16)
              ..close(),
            p);
        canvas.drawCircle(const Offset(7, 11), 0.6, p..style = PaintingStyle.fill);
        p.style = PaintingStyle.stroke;
      case ChartGlyph.compass:
        canvas.drawCircle(const Offset(12, 12), 9, p);
        final needle = Path()
          ..moveTo(12, 5)
          ..lineTo(14.5, 12)
          ..lineTo(12, 19)
          ..lineTo(9.5, 12)
          ..close();
        if (f != null) canvas.drawPath(needle, f);
        canvas.drawPath(needle, p);
      case ChartGlyph.stamp:
        final r = RRect.fromRectAndRadius(const Rect.fromLTWH(4, 4, 16, 16), const Radius.circular(1.5));
        if (f != null) canvas.drawRRect(r, f);
        canvas.drawRRect(r, p);
        // perforation dots
        final dot = Paint()..color = color;
        for (var i = 0; i < 4; i++) {
          final t = 6.0 + i * 4;
          canvas.drawCircle(Offset(t, 2.5), 0.7, dot);
          canvas.drawCircle(Offset(t, 21.5), 0.7, dot);
        }
        canvas.drawCircle(const Offset(12, 12), 3.5, p);
      case ChartGlyph.undo:
        canvas.drawPath(
            Path()
              ..moveTo(8, 8)
              ..lineTo(15, 8)
              ..arcToPoint(const Offset(15, 18), radius: const Radius.circular(5))
              ..lineTo(9, 18),
            p);
        canvas.drawPath(
            Path()
              ..moveTo(11, 4.5)
              ..lineTo(7.5, 8)
              ..lineTo(11, 11.5),
            p);
      case ChartGlyph.restart:
        canvas.drawArc(Rect.fromCircle(center: const Offset(12, 12), radius: 7.5), -math.pi * 0.35, math.pi * 1.7, false, p);
        canvas.drawPath(
            Path()
              ..moveTo(16.5, 3.5)
              ..lineTo(18.4, 6.4)
              ..lineTo(15, 7.5),
            p);
      case ChartGlyph.bell:
        canvas.drawPath(
            Path()
              ..moveTo(5, 17)
              ..lineTo(19, 17)
              ..quadraticBezierTo(17, 15, 17, 11)
              ..quadraticBezierTo(17, 5, 12, 5)
              ..quadraticBezierTo(7, 5, 7, 11)
              ..quadraticBezierTo(7, 15, 5, 17),
            p);
        canvas.drawLine(const Offset(10.5, 20), const Offset(13.5, 20), p);
      case ChartGlyph.book:
        canvas.drawPath(
            Path()
              ..moveTo(12, 6)
              ..quadraticBezierTo(8, 4, 3.5, 5)
              ..lineTo(3.5, 18)
              ..quadraticBezierTo(8, 17, 12, 19)
              ..quadraticBezierTo(16, 17, 20.5, 18)
              ..lineTo(20.5, 5)
              ..quadraticBezierTo(16, 4, 12, 6)
              ..lineTo(12, 19),
            p);
      case ChartGlyph.paw:
        final pad = Paint()..color = color;
        canvas.drawOval(Rect.fromCenter(center: const Offset(12, 15), width: 8, height: 6.5), pad);
        for (final o in const [Offset(6.5, 10), Offset(9.8, 6.5), Offset(14.2, 6.5), Offset(17.5, 10)]) {
          canvas.drawOval(Rect.fromCenter(center: o, width: 3.2, height: 4), pad);
        }
      case ChartGlyph.album:
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4, 3, 16, 18), const Radius.circular(1.5)), p);
        canvas.drawCircle(const Offset(12, 10), 3.5, p);
        canvas.drawLine(const Offset(8, 17), const Offset(16, 17), p);
      case ChartGlyph.dateStamp:
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4, 13, 16, 7), const Radius.circular(1.5)), p);
        canvas.drawLine(const Offset(12, 13), const Offset(12, 8), p);
        canvas.drawOval(Rect.fromCenter(center: const Offset(12, 6), width: 7, height: 4), p);
      case ChartGlyph.back:
        canvas.drawPath(
            Path()
              ..moveTo(14, 5)
              ..lineTo(7, 12)
              ..lineTo(14, 19),
            p);
      case ChartGlyph.close:
        canvas.drawLine(const Offset(6, 6), const Offset(18, 18), p);
        canvas.drawLine(const Offset(18, 6), const Offset(6, 18), p);
      case ChartGlyph.check:
        canvas.drawPath(
            Path()
              ..moveTo(5, 12.5)
              ..lineTo(10, 17)
              ..lineTo(19, 7),
            p);
      case ChartGlyph.pennant:
        canvas.drawLine(const Offset(5, 3), const Offset(5, 21), p);
        final flag = Path()
          ..moveTo(5, 4)
          ..lineTo(20, 8.5)
          ..lineTo(5, 13)
          ..close();
        if (f != null) canvas.drawPath(flag, f);
        canvas.drawPath(flag, p);
      case ChartGlyph.kennel:
        canvas.drawPath(
            Path()
              ..moveTo(3, 11)
              ..lineTo(12, 4)
              ..lineTo(21, 11)
              ..moveTo(5, 9.5)
              ..lineTo(5, 20)
              ..lineTo(19, 20)
              ..lineTo(19, 9.5),
            p);
        canvas.drawPath(
            Path()
              ..moveTo(9, 20)
              ..lineTo(9, 15)
              ..arcToPoint(const Offset(15, 15), radius: const Radius.circular(3))
              ..lineTo(15, 20),
            p);
      case ChartGlyph.clipboard:
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(5, 5, 14, 16), const Radius.circular(1.5)), p);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(9, 3, 6, 4), const Radius.circular(1)), p);
        for (final y in const [11.0, 14.5, 18.0]) {
          canvas.drawLine(Offset(8, y), Offset(16, y), p);
        }
      case ChartGlyph.arrowUp:
        canvas.drawLine(const Offset(12, 20), const Offset(12, 5), p);
        canvas.drawPath(
            Path()
              ..moveTo(6, 11)
              ..lineTo(12, 5)
              ..lineTo(18, 11),
            p);
      case ChartGlyph.lock:
        // A shutter: slats, not a padlock.
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(4, 4, 16, 16), const Radius.circular(1.5)), p);
        for (var y = 8.0; y <= 16; y += 4) {
          canvas.drawLine(Offset(6, y), Offset(18, y), p);
        }
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.g != g || old.color != color || old.fill != fill;
}

/// Igloo/parcel tag: colour + shape + numeral (never colour alone).
class IglooTag extends StatelessWidget {
  const IglooTag(this.igloo, {super.key, this.size = 20});
  final int igloo;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: IglooTagPainter(igloo)),
      );
}

class IglooTagPainter extends CustomPainter {
  IglooTagPainter(this.igloo);
  final int igloo;

  static void paintTag(Canvas canvas, Rect r, int igloo) {
    final paint = Paint()..color = C.igloo[igloo];
    switch (iglooShapes[igloo]) {
      case IglooShape.circle:
        canvas.drawCircle(r.center, r.width / 2, paint);
      case IglooShape.triangle:
        canvas.drawPath(
            Path()
              ..moveTo(r.center.dx, r.top)
              ..lineTo(r.right, r.bottom)
              ..lineTo(r.left, r.bottom)
              ..close(),
            paint);
      case IglooShape.square:
        canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(r.width * 0.06), Radius.circular(r.width * 0.12)), paint);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: '${igloo + 1}',
        style: TextStyle(
            fontFamily: T.family, fontWeight: FontWeight.w700, fontSize: r.height * 0.58, color: C.surveyInk, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dy = iglooShapes[igloo] == IglooShape.triangle ? r.height * 0.12 : 0.0;
    tp.paint(canvas, r.center - Offset(tp.width / 2, tp.height / 2 - dy));
  }

  @override
  void paint(Canvas canvas, Size size) => paintTag(canvas, Offset.zero & size, igloo);

  @override
  bool shouldRepaint(IglooTagPainter old) => old.igloo != igloo;
}
