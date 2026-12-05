// Replays a committed SlideResult on the board (DESIGN_LANGUAGE §6:
// "glide then settle").
//
// Timeline of one slide (normal motion):
//   sled   first tile eases in (+60 ms), then 9 tiles/s linear; a stop on
//          snow decelerates over the last tile (easeOutCubic, 140 ms)
//   events fire when the sled reaches their `step` (sound + haptics)
//   bump   squash 8 % for 120 ms (easeOutBack)
//   block  8 tiles/s; sinking: 260 ms scale 1 → 0.6 + splash ring
//   crack  220 ms crack lines grow, then water fades in over 160 ms
//   mail   parcels hop into the igloo, 70 ms apart; the flag waves 600 ms
// Input is released at "blocking" (the sled and block have settled and the
// mail is in); flag waves, puffs and cracks finish as a tail.
// Reduce Motion: everything jumps in 80 ms, no squash, puffs or hops.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../audio/sfx.dart';
import '../engine/floe.dart';

/// Which thin-ice cells show as water and which water cells are bridges,
/// as the tile layer should draw them right now.
@immutable
class TileView {
  const TileView(this.broke, this.filled);
  static const empty = TileView({}, {});

  final Set<int> broke;
  final Set<int> filled;

  @override
  bool operator ==(Object other) =>
      other is TileView && setEquals(other.broke, broke) && setEquals(other.filled, filled);

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(broke), Object.hashAllUnordered(filled));
}

/// A loose ice block as drawn this frame.
class BlockSprite {
  const BlockSprite(this.x, this.y, {this.scale = 1, this.opacity = 1});
  final double x;
  final double y;
  final double scale;
  final double opacity;
}

/// A parcel hopping from a sled into an igloo.
class HopFx {
  const HopFx(this.fromX, this.fromY, this.toX, this.toY, this.igloo, this.t);
  final double fromX, fromY, toX, toY;
  final int igloo;

  /// 0..1 progress of the hop.
  final double t;
}

enum CellFxKind { crack, snowPuff, splash }

class CellFx {
  const CellFx(this.kind, this.cell, this.t, {this.t2 = 0});
  final CellFxKind kind;
  final int cell;

  /// Main progress 0..1 (crack lines, puff, ring).
  final double t;

  /// Crack only: water fade-in progress 0..1.
  final double t2;
}

/// Everything that moves, as drawn this frame (positions in cell units).
class PieceFrame {
  PieceFrame({
    required this.sleds,
    required this.squash,
    required this.jiggle,
    required this.parcels,
    required this.carried,
    required this.blocks,
    this.hops = const [],
    this.fx = const [],
    this.flags = const {},
    this.movingSled = -1,
    this.moveDir,
  });

  final List<Offset> sleds;

  /// Per sled: bump squash progress 0..1 (0 = none).
  final List<double> squash;

  /// Per sled: side jiggle offset −1..1 (refused swipe).
  final List<double> jiggle;
  final Map<int, int> parcels;

  /// Per sled: igloo index of each carried parcel, bottom of the stack first.
  final List<List<int>> carried;
  final List<BlockSprite> blocks;
  final List<HopFx> hops;
  final List<CellFx> fx;

  /// Igloo cell → flag wave progress 0..1.
  final Map<int, double> flags;
  final int movingSled;
  final Dir? moveDir;
}

class _Plan {
  _Plan(SlideResult r, this.reduce) {
    final n = r.steps;
    final snow = r.events.any((e) => e.kind == SlideEventKind.snowStop);
    times = List<double>.filled(n + 1, 0);
    curves = List<Curve>.filled(math.max(n, 1), Curves.linear);
    if (reduce) {
      for (var k = 1; k <= n; k++) {
        times[k] = 80.0 * k / n;
      }
    } else {
      for (var k = 1; k <= n; k++) {
        double d = tileMs;
        Curve c = Curves.linear;
        final first = k == 1;
        final last = k == n;
        if (first && last) {
          d = snow ? 60 + 140 : tileMs + 60;
          c = snow ? Curves.easeInOutCubic : Curves.easeIn;
        } else if (first) {
          d = tileMs + 60;
          c = const Cubic(0.42, 0, 1, 1); // ease in, leave at full speed
        } else if (last && snow) {
          d = 140;
          c = Curves.easeOutCubic;
        }
        times[k] = times[k - 1] + d;
        curves[k - 1] = c;
      }
    }
    arrival = times[n];

    var block = arrival;
    for (final e in r.events) {
      if (e.kind == SlideEventKind.push || e.kind == SlideEventKind.sink) {
        final w = r.state.level.w;
        final to = e.toCell!;
        final tiles = (to % w - e.cell % w).abs() + (to ~/ w - e.cell ~/ w).abs();
        blockFrom = e.cell;
        blockTo = to;
        blockSinks = e.kind == SlideEventKind.sink;
        if (reduce) {
          blockStart = 0;
          blockEnd = 80;
          sinkEnd = 80;
        } else {
          blockStart = arrival;
          blockEnd = arrival + tiles * 125.0;
          sinkEnd = blockSinks ? blockEnd + 260 : blockEnd;
        }
        block = sinkEnd;
      }
    }

    var mail = arrival;
    for (final e in r.events) {
      if (e.kind == SlideEventKind.deliver && !reduce) {
        deliverCount = e.count;
        deliverIgloo = e.cell;
        mail = arrival + (e.count - 1) * 70.0 + 220;
      }
    }
    final bumped = !snow && r.events.any((e) => e.kind == SlideEventKind.bump);
    squash = bumped && !reduce;
    blocking = [arrival + (squash ? 120 : 0), block, mail].reduce(math.max);

    var tail = blocking;
    if (!reduce) {
      if (deliverIgloo >= 0) tail = math.max(tail, arrival + 600);
      if (snow) tail = math.max(tail, arrival + 320);
      if (blockSinks) tail = math.max(tail, blockEnd + 420);
      for (final e in r.events) {
        if (e.kind == SlideEventKind.crack) tail = math.max(tail, timeOf(e.step) + crackMs + waterMs);
      }
    }
    total = tail;
  }

  static const double tileMs = 1000 / 9;
  static const double crackMs = 220;
  static const double waterMs = 160;

  final bool reduce;
  late final List<double> times;
  late final List<Curve> curves;
  late final double arrival;
  late final double blocking;
  late final double total;
  late final bool squash;
  int blockFrom = -1;
  int blockTo = -1;
  bool blockSinks = false;
  double blockStart = 0, blockEnd = 0, sinkEnd = 0;
  int deliverCount = 0;
  int deliverIgloo = -1;

  double timeOf(int step) => times[step.clamp(0, times.length - 1)];

  /// When an event's effect happens.
  double eventTime(SlideEvent e) {
    if (e.kind == SlideEventKind.sink) return reduce ? 80 : blockEnd;
    return timeOf(e.step);
  }

  /// Fractional index along the path at time t.
  double pathPos(double t) {
    final n = times.length - 1;
    if (n == 0 || t <= 0) return 0;
    if (t >= arrival) return n.toDouble();
    var k = 0;
    while (k < n - 1 && t >= times[k + 1]) {
      k++;
    }
    final d = times[k + 1] - times[k];
    final f = d <= 0 ? 1.0 : ((t - times[k]) / d).clamp(0.0, 1.0);
    return k + curves[k].transform(f);
  }
}

class SlideAnimator extends ChangeNotifier {
  SlideAnimator(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;

  /// What the tile layer should draw; changes only when a crack or bridge
  /// completes, so the tile layer repaints rarely.
  final ValueNotifier<TileView> tiles = ValueNotifier(TileView.empty);

  SlideResult? _r;
  _Plan? _plan;
  double _now = 0;
  double _start = 0;
  Completer<void>? _done;
  final Set<int> _fired = {};

  int _jiggleSled = -1;
  double _jiggleStart = 0;

  bool get active => _r != null;
  SlideResult? get result => _r;
  double get _t => _now - _start;

  /// Keeps the tile layer in step with the controller while idle.
  void syncIdle(FloeState s) {
    if (_r == null) tiles.value = TileView(s.broke, s.filled);
  }

  Future<void> play(SlideResult r, {required bool reduce}) {
    _completeDone();
    _r = r;
    _plan = _Plan(r, reduce);
    _fired.clear();
    _ensureTicker();
    _start = _now;
    tiles.value = TileView(r.before.broke, r.before.filled);
    final done = _done = Completer<void>();
    notifyListeners();
    return done.future;
  }

  /// Completes the current slide at once (pause, background, undo).
  void finishNow() {
    final r = _r;
    if (r == null) return;
    _r = null;
    _plan = null;
    tiles.value = TileView(r.state.broke, r.state.filled);
    _completeDone();
    notifyListeners();
    _maybeStop();
  }

  void jiggle(int sled) {
    _jiggleSled = sled;
    _ensureTicker();
    _jiggleStart = _now;
    notifyListeners();
  }

  void _ensureTicker() {
    if (!_ticker.isActive) {
      _now = 0;
      _ticker.start();
    }
  }

  void _completeDone() {
    final d = _done;
    _done = null;
    if (d != null && !d.isCompleted) d.complete();
  }

  void _maybeStop() {
    if (_r == null && _jiggleSled < 0 && _ticker.isActive) _ticker.stop();
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1000.0;
    final r = _r;
    final p = _plan;
    if (r != null && p != null) {
      final t = _t;
      _fireEvents(r, p, t);
      tiles.value = _tilesAt(r, p, t);
      if (t >= p.blocking) _completeDone();
      if (t >= p.total) {
        _r = null;
        _plan = null;
        tiles.value = TileView(r.state.broke, r.state.filled);
      }
    }
    if (_jiggleSled >= 0 && _now - _jiggleStart > 140) _jiggleSled = -1;
    notifyListeners();
    _maybeStop();
  }

  void _fireEvents(SlideResult r, _Plan p, double t) {
    for (var i = 0; i < r.events.length; i++) {
      if (_fired.contains(i)) continue;
      final e = r.events[i];
      if (p.eventTime(e) > t) continue;
      _fired.add(i);
      switch (e.kind) {
        case SlideEventKind.pickup:
          Sfx.play(SfxId.pickup);
        case SlideEventKind.crack:
          Sfx.play(SfxId.crack);
        case SlideEventKind.snowStop:
          Sfx.play(SfxId.snow);
        case SlideEventKind.bump:
          Sfx.play(SfxId.bump);
        case SlideEventKind.deliver:
          Sfx.play(SfxId.deliver);
          Sfx.haptic(Haptic.medium);
        case SlideEventKind.push:
          Sfx.play(SfxId.push);
        case SlideEventKind.sink:
          Sfx.play(SfxId.sink);
      }
    }
  }

  TileView _tilesAt(SlideResult r, _Plan p, double t) {
    final broke = Set<int>.of(r.before.broke);
    final filled = Set<int>.of(r.before.filled);
    for (final e in r.events) {
      if (e.kind == SlideEventKind.crack) {
        final done = p.reduce ? p.timeOf(e.step) : p.timeOf(e.step) + _Plan.crackMs + _Plan.waterMs;
        if (t >= done) broke.add(e.cell);
      } else if (e.kind == SlideEventKind.sink && t >= p.sinkEnd) {
        filled.add(e.toCell!);
        broke.remove(e.toCell!);
      }
    }
    return TileView(broke, filled);
  }

  /// The moving parts as they should be drawn now. [idle] is the
  /// controller's committed state, used when nothing is animating.
  PieceFrame frame(FloeState idle) {
    final r = _r;
    final p = _plan;
    final w = idle.level.w;
    final sledCount = idle.sleds.length;
    final jig = List<double>.filled(sledCount, 0);
    if (_jiggleSled >= 0 && _jiggleSled < sledCount) {
      final f = ((_now - _jiggleStart) / 140).clamp(0.0, 1.0);
      jig[_jiggleSled] = math.sin(f * math.pi * 3) * (1 - f);
    }
    Offset at(int cell) => Offset((cell % w).toDouble(), (cell ~/ w).toDouble());
    List<int> stack(FloeState s, int sled, [List<int> extra = const [], int removeIgloo = -1]) {
      final out = <int>[];
      for (var ig = 0; ig < 3; ig++) {
        if (ig == removeIgloo) continue;
        for (var i = 0; i < s.carriedBy(sled, ig); i++) {
          out.add(ig);
        }
      }
      return out..addAll(extra);
    }

    if (r == null || p == null) {
      return PieceFrame(
        sleds: [for (final c in idle.sleds) at(c)],
        squash: List.filled(sledCount, 0),
        jiggle: jig,
        parcels: idle.parcels,
        carried: [for (var i = 0; i < sledCount; i++) stack(idle, i)],
        blocks: [for (final b in idle.blocks) BlockSprite((b % w).toDouble(), (b ~/ w).toDouble())],
      );
    }

    final t = _t;
    final before = r.before;
    // Sled along its path.
    final pos = p.pathPos(t);
    final k = pos.floor().clamp(0, r.path.length - 1);
    final k2 = math.min(k + 1, r.path.length - 1);
    final f = pos - k;
    final a = at(r.path[k]);
    final b = at(r.path[k2]);
    final sleds = [for (final c in before.sleds) at(c)];
    sleds[r.sled] = Offset.lerp(a, b, f)!;

    final squash = List<double>.filled(sledCount, 0);
    if (p.squash && t >= p.arrival && t < p.arrival + 120) {
      squash[r.sled] = (t - p.arrival) / 120;
    }

    // Parcels: picked up when the sled reaches them.
    final parcels = Map<int, int>.of(before.parcels);
    final picked = <int>[];
    for (final e in r.events) {
      if (e.kind == SlideEventKind.pickup && p.eventTime(e) <= t) {
        parcels.remove(e.cell);
        picked.add(e.igloo);
      }
    }
    final carried = [for (var i = 0; i < sledCount; i++) stack(before, i)];
    var delivered = -1;
    final hops = <HopFx>[];
    final flags = <int, double>{};
    for (final e in r.events) {
      if (e.kind == SlideEventKind.deliver && t >= p.arrival) {
        delivered = e.igloo;
        if (!p.reduce) {
          final to = at(e.cell);
          final from = sleds[r.sled];
          for (var i = 0; i < e.count; i++) {
            final ht = (t - p.arrival - i * 70) / 220;
            if (ht >= 0 && ht < 1) hops.add(HopFx(from.dx, from.dy, to.dx, to.dy, e.igloo, ht));
          }
          final ft = (t - p.arrival) / 600;
          if (ft < 1) flags[e.cell] = ft;
        }
      }
    }
    carried[r.sled] = stack(before, r.sled, picked, delivered);
    if (delivered >= 0) carried[r.sled].removeWhere((ig) => ig == delivered);

    // Blocks.
    final blocks = <BlockSprite>[];
    for (final c in before.blocks) {
      if (c != p.blockFrom) {
        blocks.add(BlockSprite((c % w).toDouble(), (c ~/ w).toDouble()));
        continue;
      }
      final from = at(p.blockFrom);
      final to = at(p.blockTo);
      if (t < p.blockStart) {
        blocks.add(BlockSprite(from.dx, from.dy));
      } else if (t < p.blockEnd) {
        final bt = Curves.easeOut.transform(((t - p.blockStart) / (p.blockEnd - p.blockStart)).clamp(0.0, 1.0));
        final o = Offset.lerp(from, to, bt)!;
        blocks.add(BlockSprite(o.dx, o.dy));
      } else if (!p.blockSinks) {
        blocks.add(BlockSprite(to.dx, to.dy));
      } else if (t < p.sinkEnd) {
        final st = ((t - p.blockEnd) / 260).clamp(0.0, 1.0);
        blocks.add(BlockSprite(to.dx, to.dy, scale: 1 - 0.4 * st, opacity: 1 - Curves.easeIn.transform(st)));
      }
    }

    // Cell effects.
    final fx = <CellFx>[];
    if (!p.reduce) {
      for (final e in r.events) {
        switch (e.kind) {
          case SlideEventKind.crack:
            final ct = t - p.timeOf(e.step);
            if (ct >= 0 && ct < _Plan.crackMs + _Plan.waterMs) {
              fx.add(CellFx(CellFxKind.crack, e.cell, (ct / _Plan.crackMs).clamp(0.0, 1.0),
                  t2: ((ct - _Plan.crackMs) / _Plan.waterMs).clamp(0.0, 1.0)));
            }
          case SlideEventKind.snowStop:
            final st = (t - p.arrival) / 320;
            if (st >= 0 && st < 1) fx.add(CellFx(CellFxKind.snowPuff, e.cell, st));
          case SlideEventKind.sink:
            final st = (t - p.blockEnd) / 420;
            if (st >= 0 && st < 1) fx.add(CellFx(CellFxKind.splash, e.toCell!, st));
          default:
            break;
        }
      }
    }

    return PieceFrame(
      sleds: sleds,
      squash: squash,
      jiggle: jig,
      parcels: parcels,
      carried: carried,
      blocks: blocks,
      hops: hops,
      fx: fx,
      flags: flags,
      movingSled: t < p.arrival ? r.sled : -1,
      moveDir: r.dir,
    );
  }

  @override
  void dispose() {
    _completeDone();
    _ticker.dispose();
    tiles.dispose();
    super.dispose();
  }
}
