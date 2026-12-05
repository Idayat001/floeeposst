// The floe in 2.5D (GDD §4.3, DESIGN_LANGUAGE §1, §6, §7).
//
// Layers, back to front, each its own RepaintBoundary:
//   TilePainter   board plane: extruded ice slabs, water insets, thin ice,
//                 bridges. Repaints only when a crack or bridge completes.
//   WaterPainter  board plane: ripples on open water (ambient clock).
//   GuidePainter  screen space through the board matrix: compass arrow,
//                 lesson ghost arrow, aurora glow (ambient clock).
//   PiecePainter  screen space: contact shadows, crack/splash effects,
//                 selection ring, then every standing piece in row order.
//   SeaPainter    the screen background: depth falloff, swell, brash ice.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/floe.dart';
import '../state/kennel_catalog.dart';
import '../state/progress.dart';
import '../ui/tokens.dart';
import 'board_art.dart';
import 'board_geometry.dart';
import 'floe_controller.dart';
import 'slide_animator.dart';

const Color _waterDeep = Color(0xFF0D2236);
const Color _faceShade = Color(0xFF8DB0C0);
const Color _bridgeTop = Color(0xFFDCEAF0);

bool _isSlab(FloeLevel level, TileView v, int x, int y) {
  if (x < 0 || y < 0 || x >= level.w || y >= level.h) return false;
  final i = y * level.w + x;
  if (v.filled.contains(i)) return true;
  if (v.broke.contains(i)) return false;
  return level.base[i] != '~';
}

bool _isWater(FloeLevel level, TileView v, int x, int y) {
  if (x < 0 || y < 0 || x >= level.w || y >= level.h) return false;
  return !_isSlab(level, v, x, y);
}

/// Deterministic crack polyline for a thin-ice cell (board units, inside
/// [r]); [grow] 0..1 draws part of each crack.
Path crackPath(Rect r, int seed, {double grow = 1}) {
  final rnd = math.Random(seed * 7919 + 13);
  final p = Path();
  final c = r.center + Offset((rnd.nextDouble() - 0.5) * r.width * 0.3, (rnd.nextDouble() - 0.5) * r.height * 0.3);
  final arms = 3 + rnd.nextInt(2);
  for (var a = 0; a < arms; a++) {
    var ang = (a / arms) * math.pi * 2 + rnd.nextDouble() * 0.8;
    var pt = c;
    p.moveTo(pt.dx, pt.dy);
    final segs = 3;
    for (var s = 0; s < segs; s++) {
      final f = (grow * segs - s).clamp(0.0, 1.0);
      if (f <= 0) break;
      ang += (rnd.nextDouble() - 0.5) * 0.9;
      final len = r.width * (0.13 + rnd.nextDouble() * 0.06) * f;
      final next = pt + Offset(math.cos(ang), math.sin(ang)) * len;
      final cl = Offset(next.dx.clamp(r.left + 1, r.right - 1), next.dy.clamp(r.top + 1, r.bottom - 1));
      p.lineTo(cl.dx, cl.dy);
      pt = cl;
    }
  }
  return p;
}

// ============================================================== tiles

class TilePainter extends CustomPainter {
  TilePainter({required this.level, required this.tile, required this.view}) : super(repaint: view);

  final FloeLevel level;
  final double tile;
  final ValueNotifier<TileView> view;

  @override
  void paint(Canvas canvas, Size size) {
    final v = view.value;
    final t = tile;
    final face = t * BoardGeometry.faceRatio;
    final w = level.w, h = level.h;
    final floe = Rect.fromLTWH(0, 0, w * t, h * t);

    // Shadow of the slab in the water, and the ice below the waterline.
    canvas.drawRRect(
      RRect.fromRectAndRadius(floe.inflate(t * 0.12).translate(t * 0.1, t * 0.34), Radius.circular(t * 0.3)),
      Paint()
        ..color = const Color(0xFF07131F).withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, t * 0.28),
    );

    final iceTop = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFBFDFE), C.iceTop, Color(0xFFE5EFF3)],
        stops: [0, 0.45, 1],
      ).createShader(floe);
    final faceFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [C.iceSide, _faceShade],
      ).createShader(Rect.fromLTWH(0, 0, t, face));
    final seam = Paint()
      ..color = C.iceLine
      ..strokeWidth = math.max(1, t * 0.02);
    final rim = Paint()
      ..color = C.snow.withValues(alpha: 0.9)
      ..strokeWidth = math.max(1, t * 0.035)
      ..strokeCap = StrokeCap.round;

    // Water insets first, so slab faces fall over them.
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!_isWater(level, v, x, y)) continue;
        final r = Rect.fromLTWH(x * t, y * t, t, t);
        canvas.drawRect(r.inflate(0.5), Paint()..color = _waterDeep);
        // depth: darker under the slab behind
        canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [const Color(0xFF040B13).withValues(alpha: 0.7), const Color(0x00040B13)],
            ).createShader(Rect.fromLTWH(r.left, r.top, t, t * 0.6)),
        );
      }
    }

    // Slabs, back row first.
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!_isSlab(level, v, x, y)) continue;
        final i = y * w + x;
        final top = Rect.fromLTWH(x * t, y * t, t, t);
        if (!_isSlab(level, v, x, y + 1)) {
          // Front face, then the ice continuing under the water.
          final f = Rect.fromLTWH(x * t, (y + 1) * t, t, face);
          canvas.save();
          canvas.translate(f.left, f.top);
          canvas.drawRect(Rect.fromLTWH(0, 0, t + 0.5, face), faceFill);
          canvas.restore();
          canvas.drawLine(f.bottomLeft, f.bottomRight,
              Paint()
                ..color = C.ink.withValues(alpha: 0.35)
                ..strokeWidth = math.max(1, t * 0.02));
          final under = Rect.fromLTWH(f.left, f.bottom, t + 0.5, t * 0.36);
          canvas.drawRect(
            under,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [C.iceSide.withValues(alpha: 0.34), C.iceSide.withValues(alpha: 0)],
              ).createShader(under),
          );
        }
        final kind = v.filled.contains(i) ? 'bridge' : level.base[i];
        switch (kind) {
          case '-':
            _thinIce(canvas, top, i);
          case '*':
            canvas.drawRect(top.inflate(0.3), Paint()..color = C.snow);
            canvas.drawOval(
                Rect.fromLTWH(top.left + t * 0.45, top.top + t * 0.55, t * 0.5, t * 0.38), Paint()..color = C.snowShade);
          case 'bridge':
            canvas.drawRect(top.inflate(0.3), Paint()..color = _bridgeTop);
            final inset = RRect.fromRectAndRadius(top.deflate(t * 0.12), Radius.circular(t * 0.08));
            canvas.drawRRect(
                inset,
                Paint()
                  ..style = PaintingStyle.stroke
                  ..color = C.iceSide
                  ..strokeWidth = math.max(1, t * 0.04));
            canvas.drawLine(inset.outerRect.topLeft + Offset(t * 0.1, t * 0.2), inset.outerRect.center,
                Paint()
                  ..color = C.iceLine
                  ..strokeWidth = math.max(1, t * 0.02));
          default:
            canvas.drawRect(top.inflate(0.3), iceTop);
        }
        // seams between neighbouring slabs
        if (_isSlab(level, v, x + 1, y)) canvas.drawLine(top.topRight, top.bottomRight, seam);
        if (_isSlab(level, v, x, y + 1)) canvas.drawLine(top.bottomLeft, top.bottomRight, seam);
        // lit rim where the slab meets water or the floe edge (light from the upper left)
        if (!_isSlab(level, v, x, y - 1)) canvas.drawLine(top.topLeft, top.topRight, rim);
        if (!_isSlab(level, v, x - 1, y)) canvas.drawLine(top.topLeft, top.bottomLeft, rim);
      }
    }
  }

  void _thinIce(Canvas canvas, Rect r, int cell) {
    canvas.drawRect(r.inflate(0.3), Paint()..color = C.thinIce);
    canvas.save();
    canvas.clipRect(r);
    final hatch = Paint()
      ..color = C.ink.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    final step = math.max(4.0, r.width * 0.12);
    for (var d = -r.height; d < r.width; d += step) {
      canvas.drawLine(Offset(r.left + d, r.bottom), Offset(r.left + d + r.height, r.top), hatch);
    }
    canvas.drawPath(
        crackPath(r, cell),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = C.ink.withValues(alpha: 0.3)
          ..strokeWidth = math.max(1, r.width * 0.025)
          ..strokeJoin = StrokeJoin.round);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TilePainter old) => old.level != level || old.tile != tile || old.view != view;
}

// ============================================================== water

class WaterPainter extends CustomPainter {
  WaterPainter({required this.level, required this.tile, required this.view, required this.clock})
      : super(repaint: Listenable.merge([view, clock]));

  final FloeLevel level;
  final double tile;
  final ValueNotifier<TileView> view;

  /// 0..1 over the 12 s ambient loop.
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final v = view.value;
    final t = tile;
    final face = t * BoardGeometry.faceRatio;
    final phase = clock.value * math.pi * 2;
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..color = C.seaSwell
      ..strokeWidth = math.max(1, t * 0.035)
      ..strokeCap = StrokeCap.round;
    final glint = Paint()
      ..style = PaintingStyle.stroke
      ..color = C.iceSide.withValues(alpha: 0.22)
      ..strokeWidth = math.max(1, t * 0.025)
      ..strokeCap = StrokeCap.round;
    for (var y = 0; y < level.h; y++) {
      for (var x = 0; x < level.w; x++) {
        if (!_isWater(level, v, x, y)) continue;
        final covered = _isSlab(level, v, x, y - 1) ? face + t * 0.1 : t * 0.08;
        final r = Rect.fromLTRB(x * t, y * t + covered, (x + 1) * t, (y + 1) * t);
        canvas.save();
        canvas.clipRect(r);
        for (var k = 0; k < 3; k++) {
          final yy = r.top + r.height * (0.25 + k * 0.3);
          final path = Path();
          final off = phase * (k.isEven ? 1 : -1) * 6 + (x * 1.7 + y * 2.3);
          for (var s = 0; s <= 12; s++) {
            final xx = r.left - t * 0.1 + s * (t * 1.2 / 12);
            final yv = yy + math.sin(s * 0.9 + off) * t * 0.03;
            if (s == 0) {
              path.moveTo(xx, yv);
            } else {
              path.lineTo(xx, yv);
            }
          }
          canvas.drawPath(path, k == 1 ? glint : ripple);
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(WaterPainter old) => old.level != level || old.tile != tile;
}

// ============================================================== guides

class GuidePainter extends CustomPainter {
  GuidePainter({required this.geo, required this.controller, required this.clock, required this.reduce})
      : super(repaint: Listenable.merge([controller, clock]));

  final BoardGeometry geo;
  final FloeController controller;
  final Animation<double> clock;
  final bool reduce;

  @override
  void paint(Canvas canvas, Size size) {
    final c = controller;
    if (c.busy || c.won) return;
    final hint = c.hint;
    final ghost = c.ghostMove;
    final move = hint ?? ghost;
    if (move == null) return;
    final (sled, dir) = move;
    final r = slide(c.state, sled, dir);
    final w = c.level.w;
    final from = c.state.sleds[sled];
    final to = r == null || r.path.length < 2 ? from : r.path.last;
    final t = geo.tile;
    Offset center(int cell) => geo.cellCenter((cell % w).toDouble(), (cell ~/ w).toDouble());
    final a = center(from);
    var b = center(to);
    if (from == to) b = a + Offset(dir.dx * t * 0.9, dir.dy * t * 0.9);
    final pulse = reduce ? 1.0 : 0.5 + 0.5 * math.sin(clock.value * math.pi * 2 * 6);

    canvas.save();
    canvas.transform(geo.matrix.storage);
    if (hint != null) {
      // the sled glows aurora
      canvas.drawCircle(
          a,
          t * 0.62,
          Paint()
            ..color = C.aurora.withValues(alpha: 0.35 + 0.2 * pulse)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, t * 0.22));
      _dottedArrow(canvas, a, b, t, pulse);
    } else {
      _ghostArrow(canvas, a, b, t, reduce ? 0 : clock.value);
    }
    canvas.restore();
  }

  /// Dotted aurora arrow outlined 2 dp in ink.
  void _dottedArrow(Canvas canvas, Offset a, Offset b, double t, double pulse) {
    final d = b - a;
    final len = d.distance;
    if (len <= 0) return;
    final u = d / len;
    final start = a + u * t * 0.45;
    final end = b - u * t * 0.08;
    final ink = Paint()
      ..color = C.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final fill = Paint()..color = C.aurora;
    final gap = t * 0.3;
    final head = t * 0.3;
    final dotsEnd = (end - start).distance - head;
    for (var s = 0.0; s <= dotsEnd; s += gap) {
      final p = start + u * s;
      canvas.drawCircle(p, t * 0.075, fill);
      canvas.drawCircle(p, t * 0.075, ink);
    }
    final n = Offset(-u.dy, u.dx);
    final tip = end;
    final back = end - u * head;
    final tri = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(back.dx + n.dx * head * 0.62, back.dy + n.dy * head * 0.62)
      ..lineTo(back.dx - n.dx * head * 0.62, back.dy - n.dy * head * 0.62)
      ..close();
    canvas.drawPath(tri, Paint()..color = Color.lerp(C.aurora, C.snow, 0.25 * pulse)!);
    canvas.drawPath(tri, ink..strokeJoin = StrokeJoin.round);
  }

  /// Lesson ghost arrow: a soft ink trail marching toward the first stop.
  void _ghostArrow(Canvas canvas, Offset a, Offset b, double t, double phase) {
    final d = b - a;
    final len = d.distance;
    if (len <= 0) return;
    final u = d / len;
    final start = a + u * t * 0.5;
    final end = b - u * t * 0.12;
    final total = (end - start).distance;
    final n = Offset(-u.dy, u.dx);
    final step = t * 0.42;
    final shift = (phase * 12 % 1) * step;
    for (var s = shift; s < total; s += step) {
      final p = start + u * s;
      final k = (s / total);
      final alpha = 0.16 + 0.32 * k;
      final cw = t * 0.16;
      final chevron = Path()
        ..moveTo(p.dx - u.dx * cw + n.dx * cw, p.dy - u.dy * cw + n.dy * cw)
        ..lineTo(p.dx, p.dy)
        ..lineTo(p.dx - u.dx * cw - n.dx * cw, p.dy - u.dy * cw - n.dy * cw);
      canvas.drawPath(
          chevron,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = C.ink.withValues(alpha: alpha)
            ..strokeWidth = math.max(2, t * 0.07)
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }
  }

  @override
  bool shouldRepaint(GuidePainter old) => !old.geo.sameAs(geo) || old.reduce != reduce || old.controller != controller;
}

// ============================================================== pieces

class _Item {
  _Item(this.depth, this.draw);
  final double depth;
  final VoidCallback draw;
}

class PiecePainter extends CustomPainter {
  PiecePainter({required this.geo, required this.controller, required this.animator})
      : super(repaint: Listenable.merge([controller, animator]));

  final BoardGeometry geo;
  final FloeController controller;
  final SlideAnimator animator;

  @override
  void paint(Canvas canvas, Size size) {
    final c = controller;
    final level = c.level;
    final w = level.w;
    final f = animator.frame(c.state);
    final t = geo.tile;
    final two = level.sledCount > 1;

    // ---- planar: effects, shadows, selection ring
    canvas.save();
    canvas.transform(geo.matrix.storage);
    for (final fx in f.fx) {
      final x = (fx.cell % w).toDouble(), y = (fx.cell ~/ w).toDouble();
      final r = Rect.fromLTWH(x * t, y * t, t, t);
      switch (fx.kind) {
        case CellFxKind.crack:
          canvas.drawPath(
              crackPath(r, fx.cell, grow: fx.t),
              Paint()
                ..style = PaintingStyle.stroke
                ..color = C.ink.withValues(alpha: 0.75)
                ..strokeWidth = math.max(1.2, t * 0.04)
                ..strokeJoin = StrokeJoin.round);
          if (fx.t2 > 0) canvas.drawRect(r, Paint()..color = _waterDeep.withValues(alpha: fx.t2));
        case CellFxKind.splash:
          final e = Curves.easeOut.transform(fx.t);
          canvas.drawCircle(
              r.center,
              t * (0.2 + 0.45 * e),
              Paint()
                ..style = PaintingStyle.stroke
                ..color = C.iceTop.withValues(alpha: 0.8 * (1 - fx.t))
                ..strokeWidth = math.max(1, t * 0.05 * (1 - fx.t) + 1));
        case CellFxKind.snowPuff:
          break;
      }
    }
    final shadow = Paint()
      ..color = const Color(0xFF0A1724).withValues(alpha: 0.32)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, t * 0.06);
    void contact(double x, double y, double size) {
      final cc = geo.cellCenter(x, y) + Offset(t * 0.06, t * 0.08);
      canvas.drawOval(Rect.fromCenter(center: cc, width: t * size, height: t * size * 0.7), shadow);
    }

    for (var i = 0; i < level.base.length; i++) {
      final ch = level.base[i];
      if (ch == '#') contact((i % w).toDouble(), (i ~/ w).toDouble(), 0.86);
      if ('123'.contains(ch)) contact((i % w).toDouble(), (i ~/ w).toDouble(), 0.98);
    }
    for (final b in f.blocks) {
      contact(b.x, b.y, 0.86 * b.scale);
    }
    for (final p in f.parcels.keys) {
      contact((p % w).toDouble(), (p ~/ w).toDouble(), 0.42);
    }
    for (var s = 0; s < f.sleds.length; s++) {
      contact(f.sleds[s].dx, f.sleds[s].dy, 0.9);
    }
    if (two) {
      final sp = f.sleds[c.selected];
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..color = C.ink
        ..strokeWidth = math.max(2, t * 0.05)
        ..strokeCap = StrokeCap.round;
      final rr = Rect.fromCenter(center: geo.cellCenter(sp.dx, sp.dy), width: t * 0.96, height: t * 0.96);
      const dashes = 14;
      for (var k = 0; k < dashes; k++) {
        final a0 = k / dashes * math.pi * 2;
        canvas.drawArc(rr, a0, math.pi * 2 / dashes * 0.55, false, ring);
      }
    }
    canvas.restore();

    // ---- standing pieces in row order
    final items = <_Item>[];
    Offset base(double x, double y) => geo.groundAt(x, y);
    double width(double x, double y) => geo.tileWidthAt(x, y);

    for (var i = 0; i < level.base.length; i++) {
      final ch = level.base[i];
      final x = (i % w).toDouble(), y = (i ~/ w).toDouble();
      if (ch == '#') {
        items.add(_Item(y + 0.1, () => BoardArt.rock(canvas, base(x, y), width(x, y), i)));
      } else if ('123'.contains(ch)) {
        final ig = '123'.indexOf(ch);
        final wave = f.flags[i] ?? 0;
        items.add(_Item(y + 0.1, () => BoardArt.igloo(canvas, base(x, y), width(x, y), ig, wave: wave)));
      } else if (ch == '*') {
        items.add(_Item(y - 0.45, () => BoardArt.snowMound(canvas, base(x, y), width(x, y))));
      }
    }
    for (final b in f.blocks) {
      items.add(_Item(b.y + 0.1, () => BoardArt.block(canvas, base(b.x, b.y), width(b.x, b.y), scale: b.scale, opacity: b.opacity)));
    }
    f.parcels.forEach((cell, ig) {
      final x = (cell % w).toDouble(), y = (cell ~/ w).toDouble();
      items.add(_Item(y, () => BoardArt.parcel(canvas, base(x, y), width(x, y), ig)));
    });

    final progress = Progress.instance;
    final harness = itemById(progress.worn(KennelSlot.harness)).color;
    final paintC = itemById(progress.worn(KennelSlot.paint)).color;
    final bag = itemById(progress.worn(KennelSlot.bag)).color;

    for (var s = 0; s < f.sleds.length; s++) {
      final p = f.sleds[s];
      final dir = c.facing[s];
      items.add(_Item(p.dy + 0.2, () {
        final sw = width(p.dx, p.dy);
        final b = base(p.dx, p.dy) + Offset(f.jiggle[s] * 3, 0);
        var sx = 1.0, sy = 1.0;
        final q = f.squash[s];
        if (q > 0) {
          final k = 0.08 * math.sin(q * math.pi);
          if (dir == Dir.left || dir == Dir.right) {
            sx = 1 - k;
            sy = 1 + k * 0.5;
          } else {
            sy = 1 - k;
            sx = 1 + k * 0.5;
          }
        }
        BoardArt.sled(canvas, b, sw,
            who: s, facing: dir, harness: harness, paint: paintC, bag: bag, squashX: sx, squashY: sy);
        BoardArt.carriedStack(canvas, b, sw, f.carried[s], dir);
        if (two) {
          BoardArt.letterTag(canvas, b, sw, s == 0 ? 'P' : 'J');
          if (s == c.selected && f.movingSled < 0) BoardArt.chevron(canvas, b, sw, 0);
        }
      }));
    }
    for (final h in f.hops) {
      final e = Curves.easeInOut.transform(h.t);
      final x = h.fromX + (h.toX - h.fromX) * e;
      final y = h.fromY + (h.toY - h.fromY) * e;
      items.add(_Item(y + 0.3, () {
        final sw = width(x, y);
        final lift = math.sin(h.t * math.pi) * sw * 0.55 + sw * 0.25;
        BoardArt.parcel(canvas, base(x, y), sw * (1 - 0.3 * h.t), h.igloo, lift: lift);
      }));
    }
    for (final fx in f.fx) {
      if (fx.kind != CellFxKind.snowPuff) continue;
      final x = (fx.cell % w).toDouble(), y = (fx.cell ~/ w).toDouble();
      items.add(_Item(y + 0.4, () => _puff(canvas, base(x, y), width(x, y), fx.t, fx.cell)));
    }

    items.sort((a, b) => a.depth.compareTo(b.depth));
    for (final it in items) {
      it.draw();
    }
  }

  void _puff(Canvas canvas, Offset base, double w, double t, int seed) {
    final rnd = math.Random(seed);
    final e = Curves.easeOut.transform(t);
    final p = Paint()..color = C.snow.withValues(alpha: 0.85 * (1 - t));
    for (var i = 0; i < 7; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = (0.18 + rnd.nextDouble() * 0.28) * w * e;
      final o = base + Offset(math.cos(a) * d, math.sin(a) * d * 0.5 - 0.12 * w * e);
      canvas.drawCircle(o, w * (0.05 + 0.04 * rnd.nextDouble()) * (1 - 0.4 * t), p);
    }
  }

  @override
  bool shouldRepaint(PiecePainter old) =>
      !old.geo.sameAs(geo) || old.controller != controller || old.animator != animator;
}

// ============================================================== the sea

class SeaPainter extends CustomPainter {
  SeaPainter({required this.clock, required this.aurora, required this.paintBase}) : super(repaint: clock);

  final Animation<double> clock;

  /// Route 5: the aurora band across the top of the night sea.
  final bool aurora;

  /// False when the background image is drawn underneath (only the swell
  /// and brash are painted then).
  final bool paintBase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (paintBase) {
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: aurora
                ? const [Color(0xFF0E1E33), C.sea, Color(0xFF0B1B2B)]
                : const [C.seaSwell, C.sea, Color(0xFF0B1B2B)],
            stops: const [0, 0.45, 1],
          ).createShader(r),
      );
      if (aurora) {
        final band = Rect.fromLTWH(-size.width * 0.2, -size.height * 0.05, size.width * 1.4, size.height * 0.32);
        canvas.drawOval(
          band,
          Paint()
            ..shader = RadialGradient(
              colors: [C.aurora.withValues(alpha: 0.28), C.aurora.withValues(alpha: 0)],
            ).createShader(band),
        );
      }
    }
    final ph = clock.value;
    // swell bands
    for (var k = 0; k < 6; k++) {
      final y0 = size.height * (0.08 + k * 0.17);
      final path = Path()..moveTo(-20, y0);
      final shift = ph * math.pi * 2 + k * 1.3;
      for (var x = -20.0; x <= size.width + 20; x += 16) {
        path.lineTo(x, y0 + math.sin(x / size.width * math.pi * 2 + shift) * 10);
      }
      path
        ..lineTo(size.width + 20, y0 + 26)
        ..lineTo(-20, y0 + 26)
        ..close();
      canvas.drawPath(path, Paint()..color = C.seaSwell.withValues(alpha: 0.22));
    }
    // brash ice flecks drifting
    final rnd = math.Random(4);
    final fleck = Paint()..color = C.iceTop.withValues(alpha: 0.32);
    for (var i = 0; i < 22; i++) {
      final speed = 0.4 + rnd.nextDouble() * 0.8;
      final x = ((rnd.nextDouble() + ph * speed) % 1.0) * (size.width + 40) - 20;
      final y = rnd.nextDouble() * size.height;
      final s = 1.5 + rnd.nextDouble() * 3.5;
      final p = Path()
        ..moveTo(x - s, y)
        ..lineTo(x - s * 0.2, y - s * 0.6)
        ..lineTo(x + s, y - s * 0.2)
        ..lineTo(x + s * 0.4, y + s * 0.5)
        ..close();
      canvas.drawPath(p, fleck);
    }
  }

  @override
  bool shouldRepaint(SeaPainter old) => old.aurora != aurora || old.paintBase != paintBase;
}
