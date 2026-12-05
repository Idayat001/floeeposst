// Standing pieces on the floe: pre-rendered sprites when they are loaded,
// drawn 2.5D shapes in the same palette and light (upper-left) when not.
//
// Every function draws in screen space around `base`, the projected centre
// of the tile the piece stands on, scaled by `w`, the projected tile width.
// Sprites are centred on that point with their base at 72% of the image
// height (DESIGN_LANGUAGE §7).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/floe.dart';
import '../ui/sprites.dart';
import '../ui/tokens.dart';
import '../ui/widgets/chart_icon.dart';

class BoardArt {
  BoardArt._();

  static const double spriteBase = 0.72;

  /// The art is rendered at 128 px per tile: 256 px sprites span 2 tiles,
  /// 128 px parcels span 1 (tool/render3d).
  static const double spriteTiles = 2.0;

  /// Sprite direction index: 0 up, 1 right, 2 down, 3 left.
  static int dirIndex(Dir d) => switch (d) { Dir.up => 0, Dir.right => 1, Dir.down => 2, Dir.left => 3 };

  /// Draws [name] scaled to width [width], base at [base]. Returns false
  /// when the sprite is not loaded (caller draws the fallback).
  static bool sprite(Canvas c, String name, Offset base, double width,
      {Color? tint, double opacity = 1, double baseFrac = spriteBase, double squashX = 1, double squashY = 1}) {
    final img = Sprites.get(name);
    if (img == null) return false;
    _drawImage(c, img, base, width, tint: tint, opacity: opacity, baseFrac: baseFrac, sx: squashX, sy: squashY);
    return true;
  }

  static void _drawImage(Canvas c, ui.Image img, Offset base, double width,
      {Color? tint, double opacity = 1, double baseFrac = spriteBase, double sx = 1, double sy = 1}) {
    final h = width * img.height / img.width;
    final dst = Rect.fromLTWH(base.dx - width * sx / 2, base.dy - h * sy * baseFrac, width * sx, h * sy);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (tint != null) {
      paint.colorFilter = ColorFilter.mode(tint.withValues(alpha: tint.a * opacity), BlendMode.srcIn);
    } else if (opacity < 1) {
      paint.color = Color.fromRGBO(0, 0, 0, opacity);
    }
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst, paint);
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = color
    ..strokeWidth = width;

  // ------------------------------------------------------------------ rock

  static void rock(Canvas c, Offset base, double w, int variant) {
    final name = 'rock_${'abc'[variant % 3]}';
    if (sprite(c, name, base, w * spriteTiles)) return;
    c.save();
    c.translate(base.dx, base.dy);
    final v = variant % 3;
    final hgt = [0.52, 0.42, 0.6][v];
    final lean = [0.0, 0.06, -0.05][v];
    final outline = Path()
      ..moveTo(-0.42 * w, 0.06 * w)
      ..lineTo(-0.4 * w, -0.18 * w)
      ..lineTo((-0.2 + lean) * w, -hgt * w)
      ..lineTo((0.12 + lean) * w, -(hgt + 0.04) * w)
      ..lineTo(0.38 * w, -0.24 * w)
      ..lineTo(0.43 * w, 0.06 * w)
      ..quadraticBezierTo(0, 0.18 * w, -0.42 * w, 0.06 * w)
      ..close();
    c.drawPath(outline, Paint()..color = C.rock);
    // lit facet (upper left) and shadow side (right)
    final lit = Path()
      ..moveTo(-0.4 * w, -0.18 * w)
      ..lineTo((-0.2 + lean) * w, -hgt * w)
      ..lineTo((0.12 + lean) * w, -(hgt + 0.04) * w)
      ..lineTo((0.02 + lean) * w, -0.16 * w)
      ..lineTo(-0.26 * w, -0.04 * w)
      ..close();
    c.drawPath(lit, Paint()..color = const Color(0xFF7C818B));
    final dark = Path()
      ..moveTo((0.12 + lean) * w, -(hgt + 0.04) * w)
      ..lineTo(0.38 * w, -0.24 * w)
      ..lineTo(0.43 * w, 0.06 * w)
      ..quadraticBezierTo(0.2 * w, 0.14 * w, 0.06 * w, 0.12 * w)
      ..lineTo((0.02 + lean) * w, -0.16 * w)
      ..close();
    c.drawPath(dark, Paint()..color = C.rockShadow);
    // a skim of snow on the top facet
    final cap = Path()
      ..moveTo((-0.22 + lean) * w, -(hgt - 0.02) * w)
      ..quadraticBezierTo((-0.04 + lean) * w, -(hgt + 0.08) * w, (0.1 + lean) * w, -(hgt + 0.02) * w)
      ..quadraticBezierTo((-0.02 + lean) * w, -(hgt - 0.08) * w, (-0.22 + lean) * w, -(hgt - 0.02) * w);
    c.drawPath(cap, Paint()..color = C.snow.withValues(alpha: 0.85));
    c.drawPath(outline, _stroke(C.ink.withValues(alpha: 0.45), math.max(1, w * 0.02)));
    c.restore();
  }

  // ---------------------------------------------------------------- igloo

  /// [wave] 0..1 flag wave progress after a delivery (0 = still).
  static void igloo(Canvas c, Offset base, double w, int igloo, {double wave = 0}) {
    if (sprite(c, 'igloo_${igloo + 1}', base, w * spriteTiles)) {
      if (wave > 0 && wave < 1) _flagRipple(c, base, w, wave);
      return;
    }
    c.save();
    c.translate(base.dx, base.dy);
    // footing ring of packed snow
    c.drawOval(Rect.fromLTRB(-0.48 * w, -0.06 * w, 0.48 * w, 0.2 * w), Paint()..color = C.snowShade);
    final domeRect = Rect.fromLTRB(-0.44 * w, -0.56 * w, 0.44 * w, 0.62 * w);
    final dome = Path()
      ..moveTo(-0.44 * w, 0.03 * w)
      ..arcTo(domeRect, math.pi, math.pi, false)
      ..quadraticBezierTo(0, 0.16 * w, -0.44 * w, 0.03 * w)
      ..close();
    c.drawPath(dome, Paint()..color = C.snow);
    c.save();
    c.clipPath(dome);
    c.drawOval(Rect.fromLTRB(0.02 * w, -0.5 * w, 0.8 * w, 0.4 * w), Paint()..color = C.snowShade);
    final course = _stroke(C.iceLine, math.max(1, w * 0.018));
    for (final y in [-0.36, -0.2, -0.05]) {
      c.drawArc(Rect.fromLTRB(-0.6 * w, (y - 0.02) * w, 0.6 * w, (y + 0.3) * w), math.pi * 1.08, math.pi * 0.84, false,
          course);
    }
    c.restore();
    c.drawPath(dome, _stroke(C.ink.withValues(alpha: 0.35), math.max(1, w * 0.02)));
    // entrance tunnel, facing the viewer
    final door = Path()
      ..moveTo(-0.15 * w, 0.12 * w)
      ..lineTo(-0.15 * w, -0.06 * w)
      ..arcToPoint(Offset(0.15 * w, -0.06 * w), radius: Radius.circular(0.15 * w))
      ..lineTo(0.15 * w, 0.12 * w)
      ..close();
    c.drawPath(door, Paint()..color = C.snowShade);
    c.drawPath(door, _stroke(C.ink.withValues(alpha: 0.3), math.max(1, w * 0.016)));
    final hole = Path()
      ..moveTo(-0.08 * w, 0.12 * w)
      ..lineTo(-0.08 * w, 0.0)
      ..arcToPoint(Offset(0.08 * w, 0.0), radius: Radius.circular(0.08 * w))
      ..lineTo(0.08 * w, 0.12 * w)
      ..close();
    c.drawPath(hole, Paint()..color = C.ink);
    // flag pole and flag (colour + shape + numeral)
    final poleTop = Offset(0.2 * w, -0.98 * w);
    c.drawLine(Offset(0.2 * w, -0.42 * w), poleTop, _stroke(C.ink, math.max(1.2, w * 0.03)));
    final sway = wave > 0 && wave < 1 ? math.sin(wave * math.pi * 4) * (1 - wave) * 0.05 * w : 0.0;
    final flag = Rect.fromLTWH(0.2 * w + 0.03 * w + sway, -0.98 * w, 0.32 * w, 0.32 * w);
    c.drawRRect(RRect.fromRectAndRadius(flag.inflate(0.035 * w), Radius.circular(0.05 * w)), Paint()..color = C.paper);
    IglooTagPainter.paintTag(c, flag, igloo);
    c.restore();
  }

  static void _flagRipple(Canvas c, Offset base, double w, double wave) {
    final a = (1 - wave) * 0.5;
    c.drawCircle(base + Offset(0.3 * w, -0.85 * w), (0.12 + wave * 0.25) * w,
        _stroke(C.paper.withValues(alpha: a), math.max(1, w * 0.025)));
  }

  // ---------------------------------------------------------------- block

  static void block(Canvas c, Offset base, double w, {double scale = 1, double opacity = 1}) {
    final ww = w * 0.94 * scale;
    if (sprite(c, 'block', base, w * spriteTiles * scale, opacity: opacity)) return;
    c.save();
    c.translate(base.dx, base.dy);
    final s = ww;
    final top = Rect.fromLTRB(-0.4 * s, -0.66 * s, 0.4 * s, -0.16 * s);
    final front = Rect.fromLTRB(-0.4 * s, -0.16 * s, 0.4 * s, 0.1 * s);
    Color o(Color col) => col.withValues(alpha: col.a * opacity);
    c.drawRRect(RRect.fromRectAndRadius(front, Radius.circular(0.04 * s)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [o(C.iceSide), o(const Color(0xFF8DB0C0))],
          ).createShader(front));
    c.drawRRect(RRect.fromRectAndRadius(top, Radius.circular(0.06 * s)), Paint()..color = o(C.iceTop));
    // chipped facets on the top, lit from the upper left
    c.drawPath(
        Path()
          ..moveTo(0.4 * s, -0.66 * s)
          ..lineTo(0.4 * s, -0.16 * s)
          ..lineTo(0.12 * s, -0.16 * s)
          ..lineTo(0.22 * s, -0.42 * s)
          ..close(),
        Paint()..color = o(const Color(0xFFDDEAF0)));
    c.drawLine(Offset(-0.3 * s, -0.56 * s), Offset(-0.06 * s, -0.34 * s), _stroke(o(C.iceLine), math.max(1, s * 0.02)));
    c.drawLine(Offset(-0.34 * s, -0.62 * s), Offset(0.12 * s, -0.62 * s), _stroke(o(C.snow), math.max(1, s * 0.03)));
    c.drawLine(Offset(0.16 * s, -0.12 * s), Offset(0.22 * s, 0.06 * s),
        _stroke(o(C.ink.withValues(alpha: 0.18)), math.max(1, s * 0.016)));
    final outline =
        RRect.fromRectAndRadius(Rect.fromLTRB(top.left, top.top, front.right, front.bottom), Radius.circular(0.06 * s));
    c.drawRRect(outline, _stroke(o(C.ink.withValues(alpha: 0.4)), math.max(1, s * 0.02)));
    c.drawLine(front.topLeft, front.topRight, _stroke(o(C.ink.withValues(alpha: 0.22)), 1));
    c.restore();
  }

  // --------------------------------------------------------------- parcel

  static void parcel(Canvas c, Offset base, double w, int igloo, {double lift = 0}) {
    final b = base - Offset(0, lift);
    if (sprite(c, 'parcel_${igloo + 1}', b, w)) return;
    final s = w * 0.42;
    c.save();
    c.translate(b.dx, b.dy);
    final top = Rect.fromLTRB(-0.5 * s, -0.78 * s, 0.5 * s, -0.42 * s);
    final front = Rect.fromLTRB(-0.5 * s, -0.42 * s, 0.5 * s, 0.1 * s);
    c.drawRect(front, Paint()..color = C.paperShade);
    c.drawRect(top, Paint()..color = C.paper);
    final string = _stroke(C.ink.withValues(alpha: 0.7), math.max(1, s * 0.05));
    c.drawLine(Offset(0, top.top), Offset(0, front.bottom), string);
    c.drawLine(Offset(top.left, (top.top + top.bottom) / 2), Offset(top.right, (top.top + top.bottom) / 2), string);
    c.drawRect(Rect.fromLTRB(top.left, top.top, front.right, front.bottom), _stroke(C.ink.withValues(alpha: 0.5), 1));
    final tag = Rect.fromCenter(center: Offset(-0.18 * s, -0.14 * s), width: 0.46 * s, height: 0.46 * s);
    IglooTagPainter.paintTag(c, tag, igloo);
    c.restore();
  }

  // ----------------------------------------------------------- snow mound

  static void snowMound(Canvas c, Offset base, double w) {
    if (sprite(c, 'snow_mound', base, w * spriteTiles)) return;
    c.save();
    c.translate(base.dx, base.dy);
    final shade = Paint()..color = C.snowShade;
    final white = Paint()..color = C.snow;
    c.drawOval(Rect.fromLTRB(-0.46 * w, -0.1 * w, 0.46 * w, 0.24 * w), shade);
    c.drawOval(Rect.fromLTRB(-0.42 * w, -0.2 * w, 0.06 * w, 0.14 * w), white);
    c.drawOval(Rect.fromLTRB(-0.12 * w, -0.26 * w, 0.4 * w, 0.12 * w), white);
    c.drawOval(Rect.fromLTRB(-0.3 * w, -0.08 * w, 0.3 * w, 0.2 * w), white);
    c.drawArc(Rect.fromLTRB(-0.12 * w, -0.26 * w, 0.4 * w, 0.12 * w), -0.2, 1.6, false,
        _stroke(C.snowShade, math.max(1, w * 0.03)));
    c.restore();
  }

  // ----------------------------------------------------------------- sled

  /// A sled with its husky. [who] 0 = Pip, 1 = Juno.
  static void sled(
    Canvas c,
    Offset base,
    double w, {
    required int who,
    required Dir facing,
    required Color harness,
    required Color paint,
    required Color bag,
    double squashX = 1,
    double squashY = 1,
  }) {
    final d = dirIndex(facing);
    final name = who == 0 ? 'pip' : 'juno';
    final sw = w * spriteTiles;
    if (sprite(c, 'sled_${name}_$d', base, sw, squashX: squashX, squashY: squashY)) {
      for (final (slot, col) in [('paint', paint), ('harness', harness), ('bag', bag)]) {
        sprite(c, 'sled_mask_${name}_${slot}_$d', base, sw, tint: col, squashX: squashX, squashY: squashY);
      }
      return;
    }
    c.save();
    c.translate(base.dx, base.dy);
    c.scale(squashX, squashY);
    final coat = who == 0 ? const Color(0xFF6E7F8E) : const Color(0xFFE4DCCB);
    final belly = who == 0 ? C.iceTop : C.snow;
    switch (facing) {
      case Dir.right:
        c.scale(1.18);
        _sledSide(c, w, coat, belly, harness, paint, bag);
      case Dir.left:
        c.scale(-1.18, 1.18);
        _sledSide(c, w, coat, belly, harness, paint, bag);
      case Dir.down:
        c.scale(1.4);
        _sledToward(c, w, coat, belly, harness, paint, bag);
      case Dir.up:
        c.scale(1.4);
        _sledAway(c, w, coat, belly, harness, paint, bag);
    }
    c.restore();
  }

  static void _deck(Canvas c, Rect r, double w, Color paint, Color bag) {
    final lw = math.max(1.0, w * 0.022);
    // runners
    c.drawRRect(RRect.fromRectAndRadius(r.translate(0, 0.07 * w), Radius.circular(0.05 * w)),
        Paint()..color = C.ink.withValues(alpha: 0.85));
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(0.05 * w)), Paint()..color = paint);
    // slats
    final slat = _stroke(C.ink.withValues(alpha: 0.25), lw * 0.7);
    if (r.width > r.height) {
      for (var i = 1; i < 4; i++) {
        final x = r.left + r.width * i / 4;
        c.drawLine(Offset(x, r.top + lw), Offset(x, r.bottom - lw), slat);
      }
    } else {
      for (var i = 1; i < 4; i++) {
        final y = r.top + r.height * i / 4;
        c.drawLine(Offset(r.left + lw, y), Offset(r.right - lw, y), slat);
      }
    }
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(0.05 * w)), _stroke(C.ink.withValues(alpha: 0.6), lw));
    // mailbag
    final b = Rect.fromCenter(center: r.center - Offset(0, 0.06 * w), width: math.min(r.width, r.height * 2) * 0.55, height: 0.16 * w);
    c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(0.05 * w)), Paint()..color = bag);
    c.drawRRect(RRect.fromRectAndRadius(b, Radius.circular(0.05 * w)), _stroke(C.ink.withValues(alpha: 0.55), lw));
    c.drawLine(Offset(b.center.dx, b.top), Offset(b.center.dx, b.bottom), _stroke(C.ink.withValues(alpha: 0.35), lw));
  }

  static void _dogSide(Canvas c, Offset o, double w, Color coat, Color belly, Color harness) {
    final lw = math.max(1.0, w * 0.022);
    final ink = _stroke(C.ink.withValues(alpha: 0.7), lw);
    // legs
    for (final dx in [-0.1, -0.04, 0.06, 0.11]) {
      c.drawLine(o + Offset(dx * w, 0.02 * w), o + Offset(dx * w, 0.12 * w), _stroke(coat, lw * 2.2));
    }
    final body = Rect.fromCenter(center: o, width: 0.34 * w, height: 0.17 * w);
    c.drawOval(body, Paint()..color = coat);
    c.drawOval(Rect.fromLTRB(body.left + 0.05 * w, o.dy, body.right - 0.04 * w, body.bottom), Paint()..color = belly);
    c.drawOval(body, ink);
    // curled tail
    c.drawArc(Rect.fromCenter(center: o + Offset(-0.19 * w, -0.08 * w), width: 0.1 * w, height: 0.1 * w), 0.6, 4.2,
        false, _stroke(coat, lw * 2.4));
    // head, ears, muzzle
    final head = o + Offset(0.19 * w, -0.1 * w);
    c.drawPath(
        Path()
          ..moveTo(head.dx - 0.06 * w, head.dy - 0.05 * w)
          ..lineTo(head.dx - 0.04 * w, head.dy - 0.15 * w)
          ..lineTo(head.dx + 0.01 * w, head.dy - 0.06 * w)
          ..close(),
        Paint()..color = coat);
    c.drawCircle(head, 0.085 * w, Paint()..color = coat);
    c.drawOval(Rect.fromCenter(center: head + Offset(0.08 * w, 0.03 * w), width: 0.11 * w, height: 0.07 * w),
        Paint()..color = belly);
    c.drawCircle(head, 0.085 * w, ink);
    c.drawCircle(head + Offset(0.13 * w, 0.02 * w), 0.016 * w, Paint()..color = C.ink);
    c.drawCircle(head + Offset(0.02 * w, -0.02 * w), 0.014 * w, Paint()..color = C.ink);
    // harness band
    c.drawLine(o + Offset(0.07 * w, -0.08 * w), o + Offset(0.05 * w, 0.08 * w), _stroke(harness, lw * 2.4));
  }

  static void _sledSide(Canvas c, double w, Color coat, Color belly, Color harness, Color paint, Color bag) {
    final deck = Rect.fromLTRB(-0.46 * w, -0.14 * w, 0.0, 0.06 * w);
    // trace line from deck to dog
    c.drawLine(Offset(0.0, -0.04 * w), Offset(0.14 * w, -0.06 * w), _stroke(harness, math.max(1.2, w * 0.03)));
    _deck(c, deck, w, paint, bag);
    _dogSide(c, Offset(0.25 * w, -0.08 * w), w, coat, belly, harness);
  }

  static void _dogFront(Canvas c, Offset o, double w, Color coat, Color belly, Color harness, {required bool away}) {
    final lw = math.max(1.0, w * 0.022);
    final ink = _stroke(C.ink.withValues(alpha: 0.7), lw);
    final body = Rect.fromCenter(center: o, width: 0.22 * w, height: 0.26 * w);
    c.drawOval(body, Paint()..color = coat);
    if (!away) c.drawOval(body.deflate(0.04 * w).translate(0, 0.03 * w), Paint()..color = belly);
    c.drawOval(body, ink);
    c.drawLine(o + Offset(-0.1 * w, -0.02 * w), o + Offset(0.1 * w, -0.02 * w), _stroke(harness, lw * 2.4));
    final head = o + Offset(0, away ? -0.15 * w : 0.1 * w);
    for (final s in [-1.0, 1.0]) {
      c.drawPath(
          Path()
            ..moveTo(head.dx + s * 0.03 * w, head.dy - 0.05 * w)
            ..lineTo(head.dx + s * 0.08 * w, head.dy - 0.15 * w)
            ..lineTo(head.dx + s * 0.09 * w, head.dy - 0.03 * w)
            ..close(),
          Paint()..color = coat);
    }
    c.drawCircle(head, 0.09 * w, Paint()..color = coat);
    if (!away) {
      c.drawOval(Rect.fromCenter(center: head + Offset(0, 0.04 * w), width: 0.1 * w, height: 0.08 * w),
          Paint()..color = belly);
      c.drawCircle(head + Offset(-0.035 * w, -0.015 * w), 0.014 * w, Paint()..color = C.ink);
      c.drawCircle(head + Offset(0.035 * w, -0.015 * w), 0.014 * w, Paint()..color = C.ink);
      c.drawCircle(head + Offset(0, 0.035 * w), 0.016 * w, Paint()..color = C.ink);
    } else {
      c.drawArc(Rect.fromCenter(center: o + Offset(0, 0.15 * w), width: 0.1 * w, height: 0.1 * w), 3.6, 4.0, false,
          _stroke(coat, lw * 2.4));
    }
    c.drawCircle(head, 0.09 * w, ink);
  }

  static void _sledToward(Canvas c, double w, Color coat, Color belly, Color harness, Color paint, Color bag) {
    final deck = Rect.fromLTRB(-0.17 * w, -0.4 * w, 0.17 * w, -0.06 * w);
    c.drawLine(Offset(0, -0.06 * w), Offset(0, 0.04 * w), _stroke(harness, math.max(1.2, w * 0.03)));
    _deck(c, deck, w, paint, bag);
    _dogFront(c, Offset(0, 0.08 * w), w, coat, belly, harness, away: false);
  }

  static void _sledAway(Canvas c, double w, Color coat, Color belly, Color harness, Color paint, Color bag) {
    _dogFront(c, Offset(0, -0.32 * w), w, coat, belly, harness, away: true);
    c.drawLine(Offset(0, -0.2 * w), Offset(0, -0.1 * w), _stroke(harness, math.max(1.2, w * 0.03)));
    final deck = Rect.fromLTRB(-0.17 * w, -0.12 * w, 0.17 * w, 0.2 * w);
    _deck(c, deck, w, paint, bag);
  }

  // ------------------------------------------------------------ overlays

  /// Parcels carried on a sled: up to 4 stacked, then "+n".
  static void carriedStack(Canvas c, Offset base, double w, List<int> carried, Dir facing) {
    if (carried.isEmpty) return;
    final rear = switch (facing) {
      Dir.right => Offset(-0.24 * w, -0.2 * w),
      Dir.left => Offset(0.24 * w, -0.2 * w),
      Dir.down => Offset(0, -0.34 * w),
      Dir.up => Offset(0, -0.04 * w),
    };
    final s = 0.2 * w;
    final shown = math.min(4, carried.length);
    for (var i = 0; i < shown; i++) {
      final o = base + rear - Offset(0, i * s * 0.62);
      final r = Rect.fromCenter(center: o, width: s * 1.15, height: s * 0.62);
      c.drawRect(r, Paint()..color = C.paper);
      c.drawRect(r, _stroke(C.ink.withValues(alpha: 0.6), math.max(1, w * 0.016)));
      final tag = Rect.fromCenter(center: r.center, width: s * 0.5, height: s * 0.5);
      IglooTagPainter.paintTag(c, tag, carried[i]);
    }
    if (carried.length > 4) {
      final top = base + rear - Offset(0, shown * s * 0.62 + s * 0.2);
      _label(c, '+${carried.length - 4}', top, w * 0.2, C.ink, C.paper);
    }
  }

  /// Letter tag (P / J) on a sled, so sleds never rely on colour.
  static void letterTag(Canvas c, Offset base, double w, String letter) {
    final o = base + Offset(-0.36 * w, -0.62 * w);
    final r = math.max(8.0, 0.15 * w);
    c.drawCircle(o, r, Paint()..color = C.ink);
    c.drawCircle(o, r, _stroke(C.paper, math.max(1, w * 0.025)));
    _text(c, letter, o, r * 1.25, C.paper);
  }

  /// Small ink chevron above the selected sled.
  static void chevron(Canvas c, Offset base, double w, double bob) {
    final o = base + Offset(0, -0.92 * w + bob);
    final s = math.max(6.0, 0.12 * w);
    final p = Path()
      ..moveTo(o.dx - s, o.dy - s * 0.6)
      ..lineTo(o.dx, o.dy + s * 0.4)
      ..lineTo(o.dx + s, o.dy - s * 0.6);
    c.drawPath(p, _stroke(C.paper, math.max(3, w * 0.09)));
    c.drawPath(p, _stroke(C.ink, math.max(2, w * 0.05)));
  }

  static void _label(Canvas c, String text, Offset center, double size, Color fg, Color bg) {
    final tp = _layout(text, size, fg);
    final r = Rect.fromCenter(center: center, width: tp.width + size * 0.6, height: tp.height + size * 0.2);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.height / 2)), Paint()..color = bg);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(r.height / 2)), _stroke(fg.withValues(alpha: 0.6), 1));
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  static void _text(Canvas c, String text, Offset center, double size, Color color) {
    final tp = _layout(text, size, color);
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  static TextPainter _layout(String text, double size, Color color) => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontFamily: T.family, fontSize: size, fontWeight: FontWeight.w700, color: color, height: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
}
