// Where the tilted floe sits on screen (GDD §4.3, DESIGN_LANGUAGE §3).
//
// The board plane is drawn in "board units" (one tile = [tile] logical
// pixels, origin at the top-left of the top face) and shown through one
// perspective matrix. Standing sprites are drawn upright in screen space at
// the projected point of their tile, so they are not squashed by the tilt.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';

class BoardGeometry {
  BoardGeometry._(this.cols, this.rows, this.tile, this.area, this.matrix);

  static const double tilt = -0.42;
  static const double perspective = 0.0012;

  /// Front face height as a fraction of the tile (DESIGN_LANGUAGE: 18%).
  static const double faceRatio = 0.18;

  static const double maxTile = 88;

  /// Fits a [cols] × [rows] floe into [area] (tile size before tilt is
  /// min(width / cols, height × 1.25 / rows), then shrunk until the
  /// projected board plus sprite headroom fits, and centred).
  factory BoardGeometry.fit(int cols, int rows, Size area) {
    var t = math.min(area.width / cols, area.height * 1.25 / rows).clamp(6.0, maxTile);
    var g = BoardGeometry._build(cols, rows, t, area, Offset.zero);
    for (var i = 0; i < 6; i++) {
      final b = g.bounds;
      final s = math.min(area.width / b.width, area.height / b.height);
      if ((s - 1).abs() < 0.004) break;
      final nt = (t * s).clamp(6.0, maxTile);
      if (nt == t) break;
      t = nt;
      g = BoardGeometry._build(cols, rows, t, area, Offset.zero);
    }
    final b = g.bounds;
    return BoardGeometry._build(cols, rows, t, area, area.center(Offset.zero) - b.center);
  }

  static BoardGeometry _build(int cols, int rows, double t, Size area, Offset shift) {
    final bw = cols * t;
    final bh = rows * t + t * faceRatio;
    final c = area.center(Offset.zero) + shift;
    final m = Matrix4.translationValues(c.dx, c.dy, 0)
      ..multiply(Matrix4.identity()
        ..setEntry(3, 2, perspective)
        ..rotateX(tilt))
      ..multiply(Matrix4.translationValues(-bw / 2, -bh / 2, 0));
    return BoardGeometry._(cols, rows, t, area, m);
  }

  final int cols;
  final int rows;

  /// Tile size in board units.
  final double tile;
  final Size area;

  /// Board units → screen (area) coordinates.
  final Matrix4 matrix;

  double get face => tile * faceRatio;
  Size get boardSize => Size(cols * tile, rows * tile + face);

  /// Projects a board-plane point to the screen.
  Offset project(Offset p) => MatrixUtils.transformPoint(matrix, p);

  /// Centre of a cell in board units, for fractional cell coordinates.
  Offset cellCenter(double x, double y) => Offset((x + 0.5) * tile, (y + 0.5) * tile);

  /// Screen point of a cell centre (where a sprite's base stands).
  Offset groundAt(double x, double y) => project(cellCenter(x, y));

  /// Projected width of one tile at a cell (sprite width).
  double tileWidthAt(double x, double y) {
    final c = cellCenter(x, y);
    final a = project(c - Offset(tile / 2, 0));
    final b = project(c + Offset(tile / 2, 0));
    return (b - a).distance;
  }

  /// Projected bounds of the board, with headroom for sprites standing on
  /// the back row.
  Rect get bounds {
    final r = Rect.fromLTRB(0, -tile * 0.62, cols * tile, rows * tile + face + tile * 0.12);
    final pts = [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight].map(project).toList();
    var minX = pts.first.dx, maxX = pts.first.dx, minY = pts.first.dy, maxY = pts.first.dy;
    for (final p in pts) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  bool sameAs(BoardGeometry o) => o.cols == cols && o.rows == rows && o.tile == tile && o.area == area;
}
