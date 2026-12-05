// The tilted floe widget: fits the board, stacks its paint layers, turns
// swipes into slides and taps into sled selection (hit-tested through the
// board transform), and speaks the board summary (GDD §4.3).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../engine/floe.dart';
import 'board_geometry.dart';
import 'board_painter.dart';
import 'floe_controller.dart';
import 'slide_animator.dart';

class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.controller,
    required this.animator,
    required this.clock,
    required this.reduceMotion,
  });

  final FloeController controller;
  final SlideAnimator animator;

  /// Ambient 12 s loop (stopped under Reduce Motion).
  final Animation<double> clock;
  final bool reduceMotion;

  /// A drag this long (dp) along its dominant axis is a swipe.
  static const double swipeDistance = 24;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  Offset _drag = Offset.zero;
  bool _fired = false;
  BoardGeometry? _geo;

  void _onPanStart(DragStartDetails d) {
    _drag = Offset.zero;
    _fired = false;
  }

  void _onPanUpdate(DragUpdateDetails d) {
    _drag += d.delta;
    if (_fired || _drag.distance < BoardView.swipeDistance) return;
    _fired = true;
    final dir = _drag.dx.abs() >= _drag.dy.abs()
        ? (_drag.dx > 0 ? Dir.right : Dir.left)
        : (_drag.dy > 0 ? Dir.down : Dir.up);
    widget.controller.swipe(dir);
  }

  void _onPanEnd(DragEndDetails d) {
    _drag = Offset.zero;
    _fired = false;
  }

  /// Selects the sled under (or nearest within 48 dp of) the tap.
  void _onTapUp(TapUpDetails d) {
    final g = _geo;
    final c = widget.controller;
    if (g == null || c.level.sledCount < 2) return;
    final w = c.level.w;
    var best = -1;
    var bestDist = double.infinity;
    for (var s = 0; s < c.state.sleds.length; s++) {
      final cell = c.state.sleds[s];
      final x = (cell % w).toDouble(), y = (cell ~/ w).toDouble();
      final width = g.tileWidthAt(x, y);
      // the sled's body stands above its ground point
      final body = g.groundAt(x, y) - Offset(0, width * 0.25);
      final reach = (width * 0.6).clamp(24.0, double.infinity);
      final dist = (d.localPosition - body).distance;
      if (dist <= reach && dist < bestDist) {
        best = s;
        bestDist = dist;
      }
    }
    if (best >= 0) c.select(best);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final level = c.level;
    final hasWater = level.base.contains('~') || level.base.contains('-');
    return LayoutBuilder(builder: (context, cons) {
      final area = cons.biggest;
      final g = _geo = (_geo != null && _geo!.area == area && _geo!.cols == level.w && _geo!.rows == level.h)
          ? _geo!
          : BoardGeometry.fit(level.w, level.h, area);
      final bs = g.boardSize;
      return ListenableBuilder(
        listenable: c,
        builder: (context, child) => Semantics(
          container: true,
          label: c.describe(),
          hint: level.sledCount > 1 ? 'Swipe to slide the selected sled. Tap a sled to drive it.' : 'Swipe to slide.',
          child: child,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          onTapUp: _onTapUp,
          child: ExcludeSemantics(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: bs.width,
                  height: bs.height,
                  child: Transform(
                    transform: g.matrix,
                    transformHitTests: false,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: TilePainter(level: level, tile: g.tile, view: widget.animator.tiles),
                            ),
                          ),
                        ),
                        if (hasWater)
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: WaterPainter(
                                    level: level, tile: g.tile, view: widget.animator.tiles, clock: widget.clock),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: GuidePainter(
                          geo: g, controller: c, clock: widget.clock, reduce: widget.reduceMotion),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: PiecePainter(geo: g, controller: c, animator: widget.animator),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
