// Design tokens from docs/DESIGN_LANGUAGE.md. The only place colours,
// spacing and type styles are defined.

import 'package:flutter/material.dart';

class C {
  C._();
  static const paper = Color(0xFFE9EFF0);
  static const paperShade = Color(0xFFD3DEE1);
  static const ink = Color(0xFF1E2E3C);
  static const inkSoft = Color(0xFF4C6172);
  static const sea = Color(0xFF14304A);
  static const seaSwell = Color(0xFF1C3F5E);
  static const iceTop = Color(0xFFF3F8FA);
  static const iceSide = Color(0xFFA9C7D4);
  static const iceLine = Color(0xFFC8DCE4);
  static const snow = Color(0xFFFFFFFF);
  static const snowShade = Color(0xFFDCE6EC);
  static const thinIce = Color(0xFF8FC1D4);
  static const rock = Color(0xFF5A5E66);
  static const rockShadow = Color(0xFF2E3238);
  /// Bright survey orange: sleds and markers on the sea (graphics only).
  static const survey = Color(0xFFE0662F);

  /// Deep survey orange: primary button fill and orange text (5.2:1 with
  /// surveyInk, 4.8:1 on paper).
  static const surveyDeep = Color(0xFFB24516);
  static const surveyInk = Color(0xFFFFF6EF);
  static const moss = Color(0xFF5F7F35);
  static const plum = Color(0xFF7A4877);
  static const ochre = Color(0xFFB98A1F);
  static const lichen = Color(0xFF2F6B4B);
  static const dusk = Color(0xFF665670);
  static const aurora = Color(0xFF6FD3C1);

  /// Igloo/parcel colour for igloo index 0..2 (always pair with [IglooShape]).
  static const igloo = [moss, plum, ochre];
}

/// Shape paired with each igloo colour, so colour is never alone.
enum IglooShape { circle, triangle, square }

const iglooShapes = [IglooShape.circle, IglooShape.triangle, IglooShape.square];

class S {
  S._();
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x6 = 24.0;
  static const x8 = 32.0;
  static const x12 = 48.0;

  /// Screen margin (16, or 20 on wide phones).
  static double margin(BuildContext c) => MediaQuery.sizeOf(c).width >= 400 ? 20 : 16;

  static const minTap = 48.0;
  static const counterTap = 56.0;
}

class T {
  T._();
  static const family = 'AsapCondensed';

  static const display = TextStyle(
      fontFamily: family, fontSize: 44, fontWeight: FontWeight.w700, letterSpacing: 1.76, color: C.ink, height: 1.05);
  static const title = TextStyle(fontFamily: family, fontSize: 28, fontWeight: FontWeight.w600, color: C.ink, height: 1.15);
  static const heading = TextStyle(fontFamily: family, fontSize: 20, fontWeight: FontWeight.w600, color: C.ink, height: 1.2);
  static const body = TextStyle(fontFamily: family, fontSize: 16, fontWeight: FontWeight.w400, color: C.ink, height: 1.4);
  static const label = TextStyle(
      fontFamily: family, fontSize: 14, fontWeight: FontWeight.w500, letterSpacing: 0.84, color: C.inkSoft, height: 1.2);
  static const hud = TextStyle(
      fontFamily: family,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: C.iceTop,
      fontFeatures: [FontFeature.tabularFigures()]);
  static const button = TextStyle(fontFamily: family, fontSize: 18, fontWeight: FontWeight.w700, color: C.ink, height: 1.15);
  static const stencil = TextStyle(
      fontFamily: family,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      color: C.ink,
      fontFeatures: [FontFeature.tabularFigures()]);
}

class M {
  M._();
  static const screen = Duration(milliseconds: 280);
  static const screenReduced = Duration(milliseconds: 120);
  static const curve = Curves.easeOutCubic;
}
