// A small, self-contained live floe for the Musher's Primer (GDD §4.6).
// Uses the real engine `slide`, a flat painter tilted back in 2.5D like the
// main board, swipe input, an optional arrow pad, "Delivered!" and
// Start Again. Draws simple shapes only (no sprites needed).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sfx.dart';
import '../engine/floe.dart';
import '../state/settings.dart';
import '../ui/tokens.dart';
import '../ui/widgets/buttons.dart';
import '../ui/widgets/chart_icon.dart';
import 'arrow_pad.dart';
import 'side_common.dart';

class MiniFloe extends StatefulWidget {
  const MiniFloe({super.key, required this.rows, this.title = 'Primer floe', this.onDelivered});

  /// Layout rows (same codes as the floes), usually 4×4.
  final List<String> rows;
  final String title;
  final VoidCallback? onDelivered;

  @override
  State<MiniFloe> createState() => MiniFloeState();
}

class MiniFloeState extends State<MiniFloe> with TickerProviderStateMixin {
  late FloeLevel _level;
  late FloeState _state;
  int _selected = 0;
  int _slides = 0;
  SlideResult? _anim;
  late final AnimationController _move = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _settle();
    });
  late final AnimationController _jiggle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 140));

  FloeState get state => _state;

  @override
  void initState() {
    super.initState();
    _level = FloeLevel.parse(id: 0, title: widget.title, route: 0, rows: widget.rows, par: 0);
    _state = FloeState.start(_level);
  }

  @override
  void dispose() {
    _move.dispose();
    _jiggle.dispose();
    super.dispose();
  }

  void restart() {
    _move.stop();
    setState(() {
      _anim = null;
      _state = FloeState.start(_level);
      _slides = 0;
      _selected = 0;
    });
  }

  /// Sends the selected sled sliding in [d] (swipe or arrow pad).
  void swipe(Dir d) {
    if (_state.isWon) return;
    if (_anim != null) {
      _move.stop();
      _settle();
    }
    final r = slide(_state, _selected, d);
    final reduce = Settings.reduceMotionOf(context);
    if (r == null) {
      Sfx.play(SfxId.refuse);
      Sfx.haptic(Haptic.light);
      if (!reduce) _jiggle.forward(from: 0);
      return;
    }
    Sfx.play(SfxId.slide);
    Sfx.haptic(Haptic.light);
    setState(() {
      _state = r.state;
      _slides++;
      _anim = r;
    });
    final ms = reduce ? 80 : 60 + (math.max(r.steps, 1) * 1000 / 9).round();
    _move.duration = Duration(milliseconds: ms);
    _move.forward(from: 0);
  }

  void _settle() {
    final r = _anim;
    if (r == null || !mounted) return;
    setState(() => _anim = null);
    if (r.sank) Sfx.play(SfxId.sink);
    if (r.delivered > 0) {
      Sfx.play(SfxId.deliver);
      Sfx.haptic(Haptic.medium);
    } else if (r.events.any((e) => e.kind == SlideEventKind.snowStop)) {
      Sfx.play(SfxId.snow);
    } else {
      Sfx.play(SfxId.bump);
    }
    if (_state.isWon) {
      Sfx.play(SfxId.win);
      Sfx.haptic(Haptic.success);
      widget.onDelivered?.call();
    }
  }

  void _select(int sled) {
    if (sled == _selected || sled >= _state.sleds.length) return;
    Sfx.play(SfxId.select);
    setState(() => _selected = sled);
  }

  Offset? _panStart;
  Offset _panDelta = Offset.zero;

  void _onPanEnd() {
    final d = _panDelta;
    _panStart = null;
    if (d.distance < 24) return;
    if (d.dx.abs() > d.dy.abs()) {
      swipe(d.dx > 0 ? Dir.right : Dir.left);
    } else {
      swipe(d.dy > 0 ? Dir.down : Dir.up);
    }
  }

  void _onTapUp(Offset local, double tile) {
    if (_state.sleds.length < 2) return;
    // Nearest sled within a 48 dp radius (hit areas stay ≥ 48 dp).
    var best = -1;
    var bestD = double.infinity;
    for (var i = 0; i < _state.sleds.length; i++) {
      final c = _state.sleds[i];
      final centre = Offset((c % _level.w + 0.5) * tile, (c ~/ _level.w + 0.5) * tile);
      final dist = (centre - local).distance;
      if (dist < bestD) {
        bestD = dist;
        best = i;
      }
    }
    if (best >= 0 && bestD <= math.max(tile * 0.75, 30)) _select(best);
  }

  String _summary() {
    final names = ['Pip', 'Juno'];
    final parts = <String>[];
    for (var i = 0; i < _state.sleds.length; i++) {
      final c = _state.sleds[i];
      final n = _state.carriedTotal(i);
      parts.add('${names[i]} at column ${c % _level.w + 1} row ${c ~/ _level.w + 1}'
          '${n > 0 ? ', carrying $n parcel${n == 1 ? '' : 's'}' : ''}');
    }
    final left = _state.parcels.length;
    if (_state.isWon) {
      parts.add('all mail delivered');
    } else {
      parts.add('$left parcel${left == 1 ? '' : 's'} left on the ice');
    }
    if (_state.sleds.length > 1) parts.add('${names[_selected]} selected');
    return '${parts.join('; ')}. Swipe to slide.';
  }

  @override
  Widget build(BuildContext context) {
    final two = _state.sleds.length > 1;
    return ListenableBuilder(
      listenable: Settings.instance,
      builder: (context, _) {
        final pad = Settings.instance.arrowPad;
        return Column(
          children: [
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                final side = math.max(0.0, math.min(c.maxWidth * 0.9, c.maxHeight * 0.92));
                final tile = side / _level.w;
                final boardH = tile * _level.h;
                final face = tile * 0.18;
                return Center(
                  child: Semantics(
                    label: _summary(),
                    liveRegion: true,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateX(-0.42),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _onTapUp(d.localPosition, tile),
                        onPanStart: (d) {
                          _panStart = d.localPosition;
                          _panDelta = Offset.zero;
                        },
                        onPanUpdate: (d) {
                          if (_panStart != null) _panDelta += d.delta;
                        },
                        onPanEnd: (_) => _onPanEnd(),
                        child: AnimatedBuilder(
                          animation: Listenable.merge([_move, _jiggle]),
                          builder: (context, _) => CustomPaint(
                            size: Size(side, boardH + face),
                            painter: MiniFloePainter(
                              state: _state,
                              anim: _anim,
                              t: _anim == null ? 1 : _move.value,
                              selected: two ? _selected : -1,
                              jiggle: _jiggle.isAnimating ? math.sin(_jiggle.value * math.pi * 3) * 3 : 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            if (two)
              Padding(
                padding: const EdgeInsets.only(top: S.x1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 2; i++) ...[
                      if (i > 0) const SizedBox(width: S.x3),
                      Flexible(
                        child: _SledTag(
                          letter: i == 0 ? 'P' : 'J',
                          name: i == 0 ? 'Pip' : 'Juno',
                          selected: _selected == i,
                          onTap: () => _select(i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: S.minTap),
              child: Row(
                children: [
                  Expanded(
                    child: _state.isWon
                        ? Row(
                            children: [
                              const ChartIcon(ChartGlyph.check, size: 22, color: C.lichen),
                              const SizedBox(width: S.x1),
                              Flexible(
                                child: Text('Delivered!',
                                    style: T.heading.copyWith(color: C.lichen), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          )
                        : Text('Slides $_slides', style: T.label),
                  ),
                  if (_slides > 0) InkButton(label: 'Start Again', onPressed: restart),
                ],
              ),
            ),
            if (pad)
              Padding(
                padding: const EdgeInsets.only(bottom: S.x1),
                child: MiniArrowPad(onDir: swipe, enabled: !_state.isWon),
              ),
          ],
        );
      },
    );
  }
}

class _SledTag extends StatelessWidget {
  const _SledTag({required this.letter, required this.name, required this.selected, required this.onTap});
  final String letter;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: name,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: S.minTap, minWidth: 72),
            padding: const EdgeInsets.symmetric(horizontal: S.x3),
            decoration: BoxDecoration(
              color: selected ? C.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: C.ink, width: 1.5),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$letter · $name', maxLines: 1, style: T.button.copyWith(color: selected ? C.paper : C.ink)),
            ),
          ),
        ),
      );
}

/// Paints the mini-floe flat (the widget tilts it). Public for tests.
class MiniFloePainter extends CustomPainter {
  MiniFloePainter({required this.state, required this.anim, required this.t, required this.selected, this.jiggle = 0});

  final FloeState state;
  final SlideResult? anim;

  /// Animation progress 0..1 of [anim].
  final double t;

  /// Selected sled with a dashed ring, or -1 for none (one sled).
  final int selected;
  final double jiggle;

  bool get _done => anim == null || t >= 1;
  double get _steps => anim == null ? 0 : anim!.steps * t;

  Tile _tileAt(int cell) {
    final a = anim;
    if (!_done && a != null) {
      for (final e in a.events) {
        if (e.kind == SlideEventKind.crack && e.cell == cell && e.step > _steps) return a.before.tileAt(cell);
        if (e.kind == SlideEventKind.sink && e.toCell == cell) return a.before.tileAt(cell);
      }
    }
    return state.tileAt(cell);
  }

  Map<int, int> get _parcels {
    final a = anim;
    if (_done || a == null) return state.parcels;
    final out = Map<int, int>.of(a.before.parcels);
    for (final e in a.events) {
      if (e.kind == SlideEventKind.pickup && e.step <= _steps) out.remove(e.cell);
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final lv = state.level;
    final tile = size.width / lv.w;
    final boardH = tile * lv.h;
    final face = tile * 0.18;
    final r = tile * 0.1;

    // Soft contact shadow under the slab.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(2, 6, size.width - 4, boardH + face), Radius.circular(r)),
      Paint()
        ..color = C.ink.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    // Slab front face.
    final faceRect = Rect.fromLTWH(0, boardH - r, size.width, face + r);
    canvas.drawRRect(
      RRect.fromRectAndCorners(faceRect, bottomLeft: Radius.circular(r), bottomRight: Radius.circular(r)),
      Paint()..color = C.iceSide,
    );
    for (var x = 0; x < lv.w; x++) {
      if (_tileAt((lv.h - 1) * lv.w + x) == Tile.water) {
        canvas.drawRect(Rect.fromLTWH(x * tile, boardH, tile, face), Paint()..color = C.sea);
      }
    }

    // Tiles.
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndCorners(Rect.fromLTWH(0, 0, size.width, boardH),
        topLeft: Radius.circular(r), topRight: Radius.circular(r)));
    for (var y = 0; y < lv.h; y++) {
      for (var x = 0; x < lv.w; x++) {
        _paintTile(canvas, Rect.fromLTWH(x * tile, y * tile, tile, tile), _tileAt(y * lv.w + x));
      }
    }
    canvas.restore();

    // Objects, back to front.
    final parcels = _parcels;
    final blocks = _done ? state.blocks : anim!.before.blocks;
    for (var y = 0; y < lv.h; y++) {
      for (var x = 0; x < lv.w; x++) {
        final cell = y * lv.w + x;
        final rect = Rect.fromLTWH(x * tile, y * tile, tile, tile);
        final t = _tileAt(cell);
        if (t == Tile.rock) _paintRock(canvas, rect);
        if (t == Tile.igloo) _paintIgloo(canvas, rect, lv.iglooAt(cell));
        if (blocks.contains(cell)) _paintBlock(canvas, rect);
        final p = parcels[cell];
        if (p != null) _paintParcel(canvas, rect, p);
      }
    }
    for (var i = 0; i < state.sleds.length; i++) {
      _paintSled(canvas, tile, i);
    }
  }

  void _paintTile(Canvas canvas, Rect rect, Tile t) {
    switch (t) {
      case Tile.water:
        canvas.drawRect(rect, Paint()..color = C.sea);
        final rp = Paint()
          ..color = C.seaSwell
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, rect.width * 0.04)
          ..strokeCap = StrokeCap.round;
        for (final fy in const [0.38, 0.66]) {
          final y = rect.top + rect.height * fy;
          canvas.drawPath(
            Path()
              ..moveTo(rect.left + rect.width * 0.2, y)
              ..quadraticBezierTo(rect.left + rect.width * 0.35, y - rect.height * 0.06, rect.left + rect.width * 0.5, y)
              ..quadraticBezierTo(rect.left + rect.width * 0.65, y + rect.height * 0.06, rect.left + rect.width * 0.8, y),
            rp,
          );
        }
        return;
      case Tile.snow:
        canvas.drawRect(rect, Paint()..color = C.snow);
        canvas.drawOval(
          Rect.fromCenter(center: rect.center.translate(0, rect.height * 0.12), width: rect.width * 0.78, height: rect.height * 0.42),
          Paint()..color = C.snowShade,
        );
        canvas.drawOval(
          Rect.fromCenter(center: rect.center.translate(-rect.width * 0.06, rect.height * 0.05), width: rect.width * 0.6, height: rect.height * 0.3),
          Paint()..color = C.snow,
        );
      case Tile.thinIce:
        canvas.drawRect(rect, Paint()..color = C.thinIce);
        paintHatch(canvas, rect, spacing: math.max(5, rect.width / 9));
        final cp = Paint()
          ..color = C.ink.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        Offset at(double fx, double fy) => Offset(rect.left + rect.width * fx, rect.top + rect.height * fy);
        canvas.drawPath(
          Path()
            ..moveTo(at(0.2, 0.25).dx, at(0.2, 0.25).dy)
            ..lineTo(at(0.45, 0.45).dx, at(0.45, 0.45).dy)
            ..lineTo(at(0.4, 0.75).dx, at(0.4, 0.75).dy)
            ..moveTo(at(0.45, 0.45).dx, at(0.45, 0.45).dy)
            ..lineTo(at(0.8, 0.55).dx, at(0.8, 0.55).dy),
          cp,
        );
      default:
        canvas.drawRect(rect, Paint()..color = C.iceTop);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..color = C.iceLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  void _paintRock(Canvas canvas, Rect rect) {
    final c = rect.center;
    final w = rect.width;
    canvas.drawOval(Rect.fromCenter(center: c.translate(0, w * 0.1), width: w * 0.72, height: w * 0.6), Paint()..color = C.rockShadow);
    canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.68, height: w * 0.58), Paint()..color = C.rock);
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(-w * 0.12, -w * 0.1), width: w * 0.26, height: w * 0.16),
      Paint()..color = Color.lerp(C.rock, C.paper, 0.35)!,
    );
  }

  void _paintIgloo(Canvas canvas, Rect rect, int igloo) {
    final w = rect.width;
    final base = rect.bottom - w * 0.18;
    final dome = Rect.fromCenter(center: Offset(rect.center.dx, base), width: w * 0.8, height: w * 0.9);
    canvas.drawOval(Rect.fromCenter(center: Offset(rect.center.dx, base + w * 0.03), width: w * 0.86, height: w * 0.16),
        Paint()..color = C.ink.withValues(alpha: 0.18));
    final path = Path()
      ..moveTo(dome.left, base)
      ..arcTo(dome, math.pi, math.pi, false)
      ..close();
    canvas.drawPath(path, Paint()..color = C.snow);
    canvas.drawPath(
      path,
      Paint()
        ..color = C.iceSide
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final door = Rect.fromCenter(center: Offset(rect.center.dx, base), width: w * 0.26, height: w * 0.36);
    canvas.drawPath(
      Path()
        ..moveTo(door.left, base)
        ..arcTo(door, math.pi, math.pi, false)
        ..close(),
      Paint()..color = C.sea,
    );
    // Flag: pole + igloo tag (colour + shape + numeral).
    final poleX = rect.left + w * 0.72;
    canvas.drawLine(
      Offset(poleX, base - w * 0.3),
      Offset(poleX, rect.top + w * 0.06),
      Paint()
        ..color = C.ink
        ..strokeWidth = 1.5,
    );
    IglooTagPainter.paintTag(canvas, Rect.fromLTWH(poleX - w * 0.38, rect.top + w * 0.02, w * 0.34, w * 0.34), igloo);
  }

  void _paintBlock(Canvas canvas, Rect rect) {
    final r = rect.deflate(rect.width * 0.14);
    canvas.drawRRect(RRect.fromRectAndRadius(r.translate(0, rect.width * 0.06), Radius.circular(rect.width * 0.08)),
        Paint()..color = C.ink.withValues(alpha: 0.2));
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(rect.width * 0.08)), Paint()..color = C.iceSide);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(r.left, r.top, r.right, r.bottom - rect.width * 0.14), Radius.circular(rect.width * 0.08)),
        Paint()..color = C.iceTop);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(rect.width * 0.08)),
      Paint()
        ..color = C.ink.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _paintParcel(Canvas canvas, Rect rect, int igloo) {
    final s = rect.width * 0.5;
    final box = Rect.fromCenter(center: rect.center, width: s, height: s);
    canvas.drawRRect(RRect.fromRectAndRadius(box.translate(0, s * 0.08), Radius.circular(s * 0.1)),
        Paint()..color = C.ink.withValues(alpha: 0.2));
    canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(s * 0.1)), Paint()..color = C.paperShade);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(s * 0.1)),
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    IglooTagPainter.paintTag(canvas, Rect.fromCenter(center: box.center, width: s * 0.66, height: s * 0.66), igloo);
  }

  Offset _cellCentre(int cell, double tile) {
    final w = state.level.w;
    return Offset((cell % w + 0.5) * tile, (cell ~/ w + 0.5) * tile);
  }

  void _paintSled(Canvas canvas, double tile, int i) {
    final a = anim;
    var centre = _cellCentre(state.sleds[i], tile);
    var carried = [for (var g = 0; g < 3; g++) state.carriedBy(i, g)];
    if (a != null && !_done && a.sled == i) {
      final p = a.path;
      final s = _steps.clamp(0.0, (p.length - 1).toDouble());
      final k = s.floor().clamp(0, p.length - 1);
      final k2 = math.min(k + 1, p.length - 1);
      centre = Offset.lerp(_cellCentre(p[k], tile), _cellCentre(p[k2], tile), s - k)!;
      carried = [for (var g = 0; g < 3; g++) a.before.carriedBy(i, g)];
      for (final e in a.events) {
        if (e.kind == SlideEventKind.pickup && e.step <= _steps) carried[e.igloo]++;
      }
    }
    if (i == selected || (selected < 0 && i == 0)) centre = centre.translate(jiggle, 0);
    final juno = i == 1;
    final body = Rect.fromCenter(center: centre, width: tile * 0.66, height: tile * 0.5);
    canvas.drawRRect(RRect.fromRectAndRadius(body.translate(0, tile * 0.07), Radius.circular(tile * 0.12)),
        Paint()..color = C.ink.withValues(alpha: 0.25));
    final fill = juno ? Color.lerp(C.survey, C.paper, 0.45)! : C.survey;
    canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(tile * 0.12)), Paint()..color = fill);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(tile * 0.12)),
      Paint()
        ..color = C.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: juno ? 'J' : 'P',
        style: TextStyle(fontFamily: T.family, fontWeight: FontWeight.w700, fontSize: tile * 0.3, color: C.ink, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
    if (i == selected) {
      drawDashedPath(
        canvas,
        Path()..addOval(Rect.fromCircle(center: centre, radius: tile * 0.47)),
        Paint()
          ..color = C.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    // Carried mail: up to 4 tags above the sled, then "+n".
    final tags = <int>[
      for (var g = 0; g < 3; g++)
        for (var n = 0; n < carried[g]; n++) g,
    ];
    if (tags.isNotEmpty) {
      final ts = tile * 0.2;
      final shown = math.min(tags.length, 4);
      final startX = centre.dx - (shown * ts * 1.1) / 2;
      for (var k = 0; k < shown; k++) {
        IglooTagPainter.paintTag(canvas, Rect.fromLTWH(startX + k * ts * 1.1, body.top - ts - 2, ts, ts), tags[k]);
      }
      if (tags.length > 4) {
        final more = TextPainter(
          text: TextSpan(
            text: '+${tags.length - 4}',
            style: TextStyle(fontFamily: T.family, fontWeight: FontWeight.w700, fontSize: ts, color: C.ink),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        more.paint(canvas, Offset(startX + shown * ts * 1.1, body.top - ts - 4));
      }
    }
  }

  @override
  bool shouldRepaint(MiniFloePainter old) =>
      old.state != state || old.anim != anim || old.t != t || old.selected != selected || old.jiggle != jiggle;
}
