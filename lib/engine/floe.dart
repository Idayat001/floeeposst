// Floe Post rules (pure Dart, no Flutter imports).
//
// Must match docs/prototype/floe_sim.py `move()` exactly. See GDD §2.
//
// Cells are addressed by index `y * w + x`. Layout characters:
//   .  ice        #  rock        *  snowdrift     ~  open water
//   -  thin ice   o  loose block 1 2 3 igloos     a b c parcels
//   S T sleds (Pip, Juno)

enum Dir {
  up(0, -1),
  down(0, 1),
  left(-1, 0),
  right(1, 0);

  const Dir(this.dx, this.dy);
  final int dx;
  final int dy;

  /// Letter used in baked solution strings.
  String get letter => const ['U', 'D', 'L', 'R'][index];

  static Dir fromLetter(String l) => Dir.values[const ['U', 'D', 'L', 'R'].indexOf(l)];
}

/// Effective tile kinds (after thin ice breaks or water is filled).
enum Tile { ice, rock, snow, water, thinIce, igloo, offFloe }

class FloeLevel {
  FloeLevel._({
    required this.id,
    required this.title,
    required this.route,
    required this.rows,
    required this.par,
    required this.tutorial,
    required this.finale,
    required this.solution,
    required this.w,
    required this.h,
    required this.base,
    required this.parcels,
    required this.blocks,
    required this.sleds,
  });

  /// Parses a level from its layout rows (top row first).
  factory FloeLevel.parse({
    required int id,
    required String title,
    required int route,
    required List<String> rows,
    required int par,
    bool tutorial = false,
    bool finale = false,
    String? solution,
  }) {
    final h = rows.length;
    final w = rows.first.length;
    final base = List<String>.filled(w * h, '.');
    final parcels = <int, int>{};
    final blocks = <int>{};
    final sledMap = <String, int>{};
    for (var y = 0; y < h; y++) {
      final row = rows[y];
      if (row.length != w) {
        throw FormatException('Row $y of floe $id has length ${row.length}, expected $w');
      }
      for (var x = 0; x < w; x++) {
        final ch = row[x];
        final i = y * w + x;
        if ('abc'.contains(ch)) {
          parcels[i] = 'abc'.indexOf(ch);
        } else if (ch == 'o') {
          blocks.add(i);
        } else if (ch == 'S' || ch == 'T') {
          sledMap[ch] = i;
        } else if ('.#*~-123'.contains(ch)) {
          base[i] = ch;
        } else {
          throw FormatException('Unknown tile "$ch" in floe $id');
        }
      }
    }
    final keys = sledMap.keys.toList()..sort();
    return FloeLevel._(
      id: id,
      title: title,
      route: route,
      rows: List.unmodifiable(rows),
      par: par,
      tutorial: tutorial,
      finale: finale,
      solution: solution,
      w: w,
      h: h,
      base: List.unmodifiable(base),
      parcels: Map.unmodifiable(parcels),
      blocks: Set.unmodifiable(blocks),
      sleds: List.unmodifiable([for (final k in keys) sledMap[k]!]),
    );
  }

  final int id;
  final String title;

  /// 0-based route index (0 = Harbour Floe … 4 = Aurora Run).
  final int route;
  final List<String> rows;
  final int par;
  final bool tutorial;
  final bool finale;

  /// Baked optimal solution: letters U/D/L/R, each optionally prefixed with
  /// "2" when Juno (sled 1) moves.
  final String? solution;

  final int w;
  final int h;

  /// Base tile character per cell (never a/b/c/o/S/T).
  final List<String> base;
  final Map<int, int> parcels;
  final Set<int> blocks;
  final List<int> sleds;

  int get sledCount => sleds.length;
  int get parcelCount => parcels.length;

  /// Igloo index (0..2) at a cell, or -1.
  int iglooAt(int cell) {
    final c = base[cell];
    return '123'.indexOf(c);
  }

  /// Number of distinct igloos on the floe.
  int get iglooCount => base.where((c) => '123'.contains(c)).length;

  /// Parses the baked solution into (sled, dir) moves.
  List<(int, Dir)> solutionMoves() {
    final s = solution ?? '';
    final out = <(int, Dir)>[];
    var who = 0;
    for (final ch in s.split('')) {
      if (ch == '2') {
        who = 1;
        continue;
      }
      out.add((who, Dir.fromLetter(ch)));
      who = 0;
    }
    return out;
  }
}

/// An immutable position of everything that can change on a floe.
class FloeState {
  FloeState._({
    required this.level,
    required this.sleds,
    required this.carried,
    required this.parcels,
    required this.broke,
    required this.filled,
    required this.blocks,
  });

  factory FloeState.start(FloeLevel level) => FloeState._(
        level: level,
        sleds: List.unmodifiable(level.sleds),
        carried: List.unmodifiable(List.filled(level.sledCount * 3, 0)),
        parcels: level.parcels,
        broke: const {},
        filled: const {},
        blocks: level.blocks,
      );

  final FloeLevel level;

  /// Cell of each sled (0 = Pip, 1 = Juno).
  final List<int> sleds;

  /// Parcels carried: `carried[sled * 3 + igloo]`.
  final List<int> carried;

  /// Parcels still on the ice: cell -> igloo index.
  final Map<int, int> parcels;

  /// Thin-ice cells that have cracked into open water.
  final Set<int> broke;

  /// Water cells filled by a sunk block (now ice).
  final Set<int> filled;

  /// Cells holding a loose ice block.
  final Set<int> blocks;

  int carriedBy(int sled, int igloo) => carried[sled * 3 + igloo];

  int carriedTotal(int sled) =>
      carried[sled * 3] + carried[sled * 3 + 1] + carried[sled * 3 + 2];

  bool get isWon => parcels.isEmpty && carried.every((c) => c == 0);

  /// Effective tile at (x, y).
  Tile tileXY(int x, int y) {
    if (x < 0 || y < 0 || x >= level.w || y >= level.h) return Tile.offFloe;
    return tileAt(y * level.w + x);
  }

  /// Effective tile at a cell index.
  Tile tileAt(int cell) {
    if (filled.contains(cell)) return Tile.ice;
    if (broke.contains(cell)) return Tile.water;
    switch (level.base[cell]) {
      case '#':
        return Tile.rock;
      case '*':
        return Tile.snow;
      case '~':
        return Tile.water;
      case '-':
        return Tile.thinIce;
      case '1':
      case '2':
      case '3':
        return Tile.igloo;
      default:
        return Tile.ice;
    }
  }

  /// Canonical key for hashing in the solver.
  String get key {
    final sb = StringBuffer();
    sb.writeAll(sleds, ',');
    sb.write('|');
    sb.writeAll(carried, ',');
    sb.write('|');
    sb.writeAll(parcels.keys.toList()..sort(), ',');
    sb.write('|');
    sb.writeAll(broke.toList()..sort(), ',');
    sb.write('|');
    sb.writeAll(filled.toList()..sort(), ',');
    sb.write('|');
    sb.writeAll(blocks.toList()..sort(), ',');
    return sb.toString();
  }
}

enum SlideEventKind {
  /// Picked up a parcel at [SlideEvent.cell] (igloo in [SlideEvent.igloo]).
  pickup,

  /// Thin ice at [SlideEvent.cell] cracked into water as the sled left it.
  crack,

  /// The sled stopped on snow at [SlideEvent.cell].
  snowStop,

  /// The sled bumped something at [SlideEvent.cell] (rock, igloo, sled,
  /// block, water or off-floe) and stopped.
  bump,

  /// [SlideEvent.count] parcels delivered to the igloo at [SlideEvent.cell].
  deliver,

  /// A block moved from [SlideEvent.cell] to [SlideEvent.toCell].
  push,

  /// A block moved from [SlideEvent.cell] and sank into water at
  /// [SlideEvent.toCell], which is now ice.
  sink,
}

class SlideEvent {
  const SlideEvent(this.kind, this.step, this.cell, {this.toCell, this.igloo = -1, this.count = 0});

  final SlideEventKind kind;

  /// Number of cells the sled had moved when this happened.
  final int step;
  final int cell;
  final int? toCell;
  final int igloo;
  final int count;
}

class SlideResult {
  const SlideResult({
    required this.before,
    required this.state,
    required this.sled,
    required this.dir,
    required this.path,
    required this.events,
  });

  final FloeState before;
  final FloeState state;
  final int sled;
  final Dir dir;

  /// Cells the sled occupied, start cell first.
  final List<int> path;
  final List<SlideEvent> events;

  int get steps => path.length - 1;
  int get delivered => events
      .where((e) => e.kind == SlideEventKind.deliver)
      .fold(0, (a, e) => a + e.count);
  bool get pushed => events.any((e) => e.kind == SlideEventKind.push || e.kind == SlideEventKind.sink);
  bool get sank => events.any((e) => e.kind == SlideEventKind.sink);
}

/// Applies one slide of [sled] in [dir]. Returns null when the swipe is
/// refused (moved 0 cells, delivered nothing, pushed nothing).
SlideResult? slide(FloeState s, int sled, Dir dir) {
  final lv = s.level;
  final w = lv.w;
  final sleds = List<int>.of(s.sleds);
  final carried = List<int>.of(s.carried);
  final parcels = Map<int, int>.of(s.parcels);
  final broke = Set<int>.of(s.broke);
  final filled = Set<int>.of(s.filled);
  final blocks = Set<int>.of(s.blocks);
  final events = <SlideEvent>[];

  Tile cur(int x, int y) {
    if (x < 0 || y < 0 || x >= w || y >= lv.h) return Tile.offFloe;
    final i = y * w + x;
    if (filled.contains(i)) return Tile.ice;
    if (broke.contains(i)) return Tile.water;
    switch (lv.base[i]) {
      case '#':
        return Tile.rock;
      case '*':
        return Tile.snow;
      case '~':
        return Tile.water;
      case '-':
        return Tile.thinIce;
      case '1':
      case '2':
      case '3':
        return Tile.igloo;
      default:
        return Tile.ice;
    }
  }

  var pos = sleds[sled];
  final path = <int>[pos];
  var steps = 0;
  var delivered = 0;
  var pushed = false;

  while (true) {
    final px = pos % w;
    final py = pos ~/ w;
    final nx = px + dir.dx;
    final ny = py + dir.dy;
    final t = cur(nx, ny);
    final n = ny * w + nx;
    // 1. edge, water, rock, other sled -> stop
    if (t == Tile.offFloe || t == Tile.water || t == Tile.rock) {
      events.add(SlideEvent(SlideEventKind.bump, steps, t == Tile.offFloe ? -1 : n));
      break;
    }
    if (sleds.contains(n)) {
      events.add(SlideEvent(SlideEventKind.bump, steps, n));
      break;
    }
    // 2. igloo -> stop and deliver
    if (t == Tile.igloo) {
      final ig = lv.iglooAt(n);
      final c = carried[sled * 3 + ig];
      events.add(SlideEvent(SlideEventKind.bump, steps, n));
      if (c > 0) {
        delivered += c;
        carried[sled * 3 + ig] = 0;
        events.add(SlideEvent(SlideEventKind.deliver, steps, n, igloo: ig, count: c));
      }
      break;
    }
    // 3. block -> push, then stop
    if (blocks.contains(n)) {
      var b = n;
      var sankAt = -1;
      while (true) {
        final bx = b % w + dir.dx;
        final by = b ~/ w + dir.dy;
        final tb = cur(bx, by);
        final nb = by * w + bx;
        if (tb == Tile.water) {
          sankAt = nb;
          break;
        }
        if (tb == Tile.offFloe ||
            tb == Tile.rock ||
            tb == Tile.igloo ||
            blocks.contains(nb) ||
            sleds.contains(nb) ||
            parcels.containsKey(nb)) {
          break;
        }
        b = nb;
        if (tb == Tile.snow) break;
      }
      events.add(SlideEvent(SlideEventKind.bump, steps, n));
      if (sankAt >= 0) {
        blocks.remove(n);
        filled.add(sankAt);
        broke.remove(sankAt);
        pushed = true;
        events.add(SlideEvent(SlideEventKind.sink, steps, n, toCell: sankAt));
      } else if (b != n) {
        blocks.remove(n);
        blocks.add(b);
        pushed = true;
        events.add(SlideEvent(SlideEventKind.push, steps, n, toCell: b));
      }
      break;
    }
    // 4. enter n
    if (cur(px, py) == Tile.thinIce) {
      broke.add(pos);
      events.add(SlideEvent(SlideEventKind.crack, steps + 1, pos));
    }
    pos = n;
    steps++;
    path.add(pos);
    final p = parcels.remove(n);
    if (p != null) {
      carried[sled * 3 + p]++;
      events.add(SlideEvent(SlideEventKind.pickup, steps, n, igloo: p));
    }
    if (t == Tile.snow) {
      events.add(SlideEvent(SlideEventKind.snowStop, steps, n));
      break;
    }
  }

  if (steps == 0 && delivered == 0 && !pushed) return null;
  sleds[sled] = pos;
  final next = FloeState._(
    level: lv,
    sleds: List.unmodifiable(sleds),
    carried: List.unmodifiable(carried),
    parcels: Map.unmodifiable(parcels),
    broke: Set.unmodifiable(broke),
    filled: Set.unmodifiable(filled),
    blocks: Set.unmodifiable(blocks),
  );
  return SlideResult(before: s, state: next, sled: sled, dir: dir, path: path, events: events);
}

/// True when at least one swipe is accepted.
bool hasAnyMove(FloeState s) {
  for (var who = 0; who < s.sleds.length; who++) {
    for (final d in Dir.values) {
      if (slide(s, who, d) != null) return true;
    }
  }
  return false;
}
