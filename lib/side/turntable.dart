// Kennel turntable (GDD §4.12): Pip harnessed to the sled, 8 angles.
// Uses `pip_turntable_{a}` with tinted `pip_turntable_mask_{slot}_{a}` when
// the sprites exist; otherwise paints a simple 2.5D fallback in the palette.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../state/kennel_catalog.dart';
import '../ui/sprites.dart';
import '../ui/tokens.dart';

class KennelTurntable extends StatefulWidget {
  const KennelTurntable({super.key, required this.tints});

  /// Colour per slot (harness, paint, bag) being shown.
  final Map<KennelSlot, Color> tints;

  @override
  State<KennelTurntable> createState() => _KennelTurntableState();
}

class _KennelTurntableState extends State<KennelTurntable> {
  int _angle = 1;
  double _drag = 0;

  void _turn(int by) => setState(() => _angle = (_angle + by) % 8);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Pip and the sled, turned to view ${_angle + 1} of 8. Swipe to turn.',
      onIncrease: () => _turn(1),
      onDecrease: () => _turn(7),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragUpdate: (d) {
          _drag += d.delta.dx;
          while (_drag > 36) {
            _drag -= 36;
            _turn(7);
          }
          while (_drag < -36) {
            _drag += 36;
            _turn(1);
          }
        },
        child: CustomPaint(
          painter: TurntablePainter(angle: _angle, tints: widget.tints),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class TurntablePainter extends CustomPainter {
  TurntablePainter({required this.angle, required this.tints});
  final int angle;
  final Map<KennelSlot, Color> tints;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final rect = Rect.fromCenter(center: size.center(Offset.zero), width: side, height: side);
    // Turntable plate.
    final plate = Rect.fromCenter(center: rect.center.translate(0, side * 0.22), width: side * 0.9, height: side * 0.3);
    canvas.drawOval(plate.translate(0, side * 0.03), Paint()..color = C.iceSide);
    canvas.drawOval(plate, Paint()..color = C.iceTop);
    canvas.drawOval(
      plate,
      Paint()
        ..color = C.iceLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final base = Sprites.get('pip_turntable_$angle');
    if (base != null) {
      _image(canvas, base, rect, null);
      for (final slot in KennelSlot.values) {
        final mask = Sprites.get('pip_turntable_mask_${slot.name}_$angle');
        final tint = tints[slot];
        if (mask != null && tint != null) _image(canvas, mask, rect, tint);
      }
      return;
    }
    _fallback(canvas, rect, plate);
  }

  void _image(Canvas canvas, ui.Image img, Rect dst, Color? tint) {
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (tint != null) paint.colorFilter = ColorFilter.mode(tint, BlendMode.srcIn);
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst, paint);
  }

  /// Painted stand-in: a top-down team squashed onto the plate and rotated
  /// to the current angle, with the three tinted parts.
  void _fallback(Canvas canvas, Rect rect, Rect plate) {
    final u = rect.width / 84;
    final harness = tints[KennelSlot.harness] ?? C.survey;
    final paint = tints[KennelSlot.paint] ?? C.survey;
    final bag = tints[KennelSlot.bag] ?? C.paperShade;
    final outline = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * u / 2
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(plate.center.dx, plate.center.dy - 4 * u);
    canvas.scale(1, 0.5);
    canvas.rotate(angle * math.pi / 4);
    // Shadow.
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-12 * u, -30 * u, 26 * u, 64 * u), Radius.circular(8 * u)),
        Paint()
          ..color = C.ink.withValues(alpha: 0.18)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * u));
    // Sled runners (behind) and body.
    final runner = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-10 * u, 2 * u), Offset(-10 * u, 34 * u), runner);
    canvas.drawLine(Offset(10 * u, 2 * u), Offset(10 * u, 34 * u), runner);
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(-9 * u, 4 * u, 18 * u, 28 * u), Radius.circular(3 * u));
    canvas.drawRRect(body, Paint()..color = paint);
    canvas.drawRRect(body, outline);
    // Mailbag on the sled.
    final bagR = RRect.fromRectAndRadius(Rect.fromLTWH(-6 * u, 12 * u, 12 * u, 14 * u), Radius.circular(3 * u));
    canvas.drawRRect(bagR, Paint()..color = bag);
    canvas.drawRRect(bagR, outline);
    // Traces from sled to harness.
    final trace = Paint()
      ..color = harness
      ..strokeWidth = 1.4 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-5 * u, 4 * u), Offset(-3 * u, -10 * u), trace);
    canvas.drawLine(Offset(5 * u, 4 * u), Offset(3 * u, -10 * u), trace);
    // Pip: body, head, ears, tail.
    final coat = Color.lerp(C.inkSoft, C.paper, 0.35)!;
    final dog = Rect.fromCenter(center: Offset(0, -20 * u), width: 12 * u, height: 22 * u);
    canvas.drawOval(dog, Paint()..color = coat);
    canvas.drawOval(dog.deflate(2.5 * u), Paint()..color = C.iceTop.withValues(alpha: 0.55));
    final head = Offset(0, -33 * u);
    canvas.drawCircle(head, 5.5 * u, Paint()..color = coat);
    canvas.drawPath(
      Path()
        ..moveTo(-5 * u, -35 * u)
        ..lineTo(-4 * u, -40 * u)
        ..lineTo(-1.5 * u, -36 * u)
        ..moveTo(5 * u, -35 * u)
        ..lineTo(4 * u, -40 * u)
        ..lineTo(1.5 * u, -36 * u),
      Paint()..color = C.ink,
    );
    canvas.drawCircle(head.translate(0, -5 * u), 1.4 * u, Paint()..color = C.ink);
    canvas.drawPath(
      Path()
        ..moveTo(0, -9 * u)
        ..quadraticBezierTo(5 * u, -6 * u, 2 * u, -3 * u),
      Paint()
        ..color = coat
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * u
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawOval(dog, outline);
    // Harness band across the chest.
    final band = Paint()
      ..color = harness
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCenter(center: Offset(0, -22 * u), width: 13 * u, height: 10 * u), math.pi * 0.05, math.pi * 0.9, false, band);
    canvas.drawLine(Offset(0, -28 * u), Offset(0, -14 * u), band);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TurntablePainter old) => old.angle != angle || !_sameTints(old.tints);

  bool _sameTints(Map<KennelSlot, Color> o) => KennelSlot.values.every((s) => o[s] == tints[s]);
}
