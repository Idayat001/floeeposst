// Unit tests for the Floe Post rules (GDD §2), one per rule.
import 'package:floe_post/engine/floe.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:flutter_test/flutter_test.dart';

FloeLevel lv(List<String> rows) =>
    FloeLevel.parse(id: 0, title: 't', route: 0, rows: rows, par: 0);

FloeState start(List<String> rows) => FloeState.start(lv(rows));

/// Slides and expects the swipe to be accepted.
SlideResult go(FloeState s, Dir d, {int who = 0}) {
  final r = slide(s, who, d);
  expect(r, isNotNull, reason: 'swipe ${d.letter} by sled $who was refused');
  return r!;
}

/// Event list as comparable tuples (kind, step, cell, toCell, igloo, count).
List<(SlideEventKind, int, int, int?, int, int)> ev(SlideResult r) => [
      for (final e in r.events) (e.kind, e.step, e.cell, e.toCell, e.igloo, e.count)
    ];

const up = Dir.up, down = Dir.down, left = Dir.left, right = Dir.right;
const bump = SlideEventKind.bump,
    pickup = SlideEventKind.pickup,
    crack = SlideEventKind.crack,
    snowStop = SlideEventKind.snowStop,
    deliver = SlideEventKind.deliver,
    push = SlideEventKind.push,
    sink = SlideEventKind.sink;

void main() {
  group('parsing', () {
    test('cells, parcels, blocks and sleds', () {
      final l = lv(['S.a1', 'o*-T', '~#b2']);
      expect(l.w, 4);
      expect(l.h, 3);
      expect(l.sleds, [0, 7]);
      expect(l.sledCount, 2);
      expect(l.parcels, {2: 0, 10: 1});
      expect(l.parcelCount, 2);
      expect(l.blocks, {4});
      expect(l.iglooCount, 2);
      expect(l.iglooAt(3), 0);
      expect(l.iglooAt(11), 1);
      expect(l.iglooAt(0), -1);
      // Parcels, blocks and sleds sit on ice.
      expect(l.base[2], '.');
      expect(l.base[4], '.');
      expect(l.base[0], '.');
      final s = FloeState.start(l);
      expect(s.tileAt(5), Tile.snow);
      expect(s.tileAt(6), Tile.thinIce);
      expect(s.tileAt(8), Tile.water);
      expect(s.tileAt(9), Tile.rock);
      expect(s.tileAt(10), Tile.ice);
      expect(s.tileXY(1, 2), Tile.rock);
      expect(s.tileXY(3, 0), Tile.igloo);
      expect(s.tileXY(-1, 0), Tile.offFloe);
      expect(s.tileXY(4, 0), Tile.offFloe);
      expect(s.tileXY(0, 3), Tile.offFloe);
    });

    test('Pip is sled 0 and Juno sled 1 whatever their order', () {
      expect(lv(['T..S']).sleds, [3, 0]);
    });

    test('bad rows throw FormatException', () {
      expect(() => lv(['S..', '..']), throwsFormatException);
      expect(() => lv(['S.x']), throwsFormatException);
    });

    test('solution string: "2" prefix moves Juno', () {
      final l = FloeLevel.parse(
          id: 1, title: 't', route: 4, rows: ['S.T'], par: 3, solution: 'R2UL');
      expect(l.solutionMoves(), [(0, right), (1, up), (0, left)]);
      expect(lv(['S']).solutionMoves(), isEmpty);
    });

    test('Dir letters round-trip', () {
      for (final d in Dir.values) {
        expect(Dir.fromLetter(d.letter), d);
      }
      expect((up.dx, up.dy, down.dx, down.dy), (0, -1, 0, 1));
      expect((left.dx, left.dy, right.dx, right.dy), (-1, 0, 1, 0));
    });
  });

  group('ice and stops', () {
    test('ice: slides until the floe edge (bump cell -1)', () {
      final r = go(start(['S....']), right);
      expect(r.path, [0, 1, 2, 3, 4]);
      expect(r.steps, 4);
      expect(r.state.sleds, [4]);
      expect(ev(r), [(bump, 4, -1, null, -1, 0)]);
    });

    test('rock stops the sled before it', () {
      final r = go(start(['S..#.']), right);
      expect(r.state.sleds, [2]);
      expect(ev(r), [(bump, 2, 3, null, -1, 0)]);
    });

    test('open water stops the sled before it', () {
      final r = go(start(['S.~..']), right);
      expect(r.state.sleds, [1]);
      expect(ev(r), [(bump, 1, 2, null, -1, 0)]);
    });

    test('snowdrift: the sled stops on it, and can leave it', () {
      final s0 = start(['S.*..']);
      final r = go(s0, right);
      expect(r.state.sleds, [2]);
      expect(ev(r), [(snowStop, 2, 2, null, -1, 0)]);
      final r2 = go(r.state, right);
      expect(r2.state.sleds, [4]);
      expect(r2.state.tileAt(2), Tile.snow);
    });

    test('vertical slides use rows', () {
      final r = go(start(['S', '.', '#']), down);
      expect(r.state.sleds, [1]);
      expect(ev(r), [(bump, 1, 2, null, -1, 0)]);
    });
  });

  group('refusal', () {
    test('a swipe that moves 0 cells, delivers and pushes nothing is refused', () {
      final s = start(['S#..']);
      expect(slide(s, 0, right), isNull);
      expect(slide(s, 0, left), isNull);
      expect(slide(s, 0, up), isNull);
      expect(slide(s, 0, down), isNull);
      expect(hasAnyMove(s), isFalse);
    });

    test('bumping an igloo with nothing for it, without moving, is refused', () {
      final s = start(['S1', 'a.']);
      expect(slide(s, 0, right), isNull);
      expect(hasAnyMove(s), isTrue);
    });
  });

  group('parcels and delivery', () {
    test('pickup on a passed cell', () {
      final r = go(start(['Sa..', '...1']), right);
      expect(r.state.sleds, [3]);
      expect(r.state.parcels, isEmpty);
      expect(r.state.carriedBy(0, 0), 1);
      expect(ev(r), [(pickup, 1, 1, null, 0, 0), (bump, 3, -1, null, -1, 0)]);
    });

    test('pickup on the stop cell', () {
      final r = go(start(['S.a#', '...1']), right);
      expect(r.state.sleds, [2]);
      expect(r.state.carriedTotal(0), 1);
      expect(ev(r), [(pickup, 2, 2, null, 0, 0), (bump, 2, 3, null, -1, 0)]);
    });

    test('delivery only to the matching igloo', () {
      final s0 = start(['Sab1', '...2']);
      final r = go(s0, right);
      expect(r.state.sleds, [2]);
      expect(r.delivered, 1);
      expect(r.state.carried, [0, 1, 0]);
      expect(r.state.isWon, isFalse);
      expect(ev(r), [
        (pickup, 1, 1, null, 0, 0),
        (pickup, 2, 2, null, 1, 0),
        (bump, 2, 3, null, -1, 0),
        (deliver, 2, 3, null, 0, 1),
      ]);
      // Igloo 2 takes the other parcel: down 1, then right bumps it.
      final r2 = go(go(r.state, down).state, right);
      expect(r2.delivered, 1);
      expect(r2.state.isWon, isTrue);
    });

    test('several parcels for one igloo are delivered together', () {
      final r = go(start(['Saa1']), right);
      expect(r.delivered, 2);
      expect(r.state.isWon, isTrue);
      expect(ev(r).last, (deliver, 2, 3, null, 0, 2));
    });

    test('delivering without moving counts as a slide', () {
      // Bump igloo 2 (no delivery), then deliver down to igloo 1 with 0 steps.
      final r1 = go(start(['Sa-2', '.#1.']), right);
      expect(r1.state.sleds, [2]);
      expect(r1.delivered, 0);
      expect(r1.state.carriedBy(0, 0), 1);
      final r2 = go(r1.state, down);
      expect(r2.steps, 0);
      expect(r2.delivered, 1);
      expect(ev(r2), [(bump, 0, 6, null, -1, 0), (deliver, 0, 6, null, 0, 1)]);
      // Resting on thin ice and delivering leaves it whole.
      expect(r2.state.broke, isEmpty);
      expect(r2.state.isWon, isTrue);
      // Nothing left to deliver: the same swipe is now refused.
      expect(slide(r2.state, 0, down), isNull);
    });

    test('a floe is delivered only when no parcel is on the ice or a sled', () {
      final s0 = start(['Sa.1']);
      expect(s0.isWon, isFalse);
      expect(start(['S..1']).isWon, isTrue);
    });
  });

  group('thin ice', () {
    test('cracks into open water once the sled leaves it', () {
      final r = go(start(['S-...']), right);
      expect(r.state.sleds, [4]);
      expect(r.state.broke, {1});
      expect(r.state.tileAt(1), Tile.water);
      expect(ev(r), [(crack, 2, 1, null, -1, 0), (bump, 4, -1, null, -1, 0)]);
      // The new water stops the sled.
      final r2 = go(r.state, left);
      expect(r2.state.sleds, [2]);
      expect(ev(r2), [(bump, 2, 1, null, -1, 0)]);
    });

    test('a sled stopped on thin ice does not crack it until it leaves', () {
      final r = go(start(['S-#']), right);
      expect(r.state.sleds, [1]);
      expect(r.state.broke, isEmpty);
      final r2 = go(r.state, left);
      expect(r2.state.sleds, [0]);
      expect(r2.state.broke, {1});
      expect(ev(r2), [(crack, 1, 1, null, -1, 0), (bump, 1, -1, null, -1, 0)]);
      // Now the sled cannot get back.
      expect(slide(r2.state, 0, right), isNull);
    });

    test('pushing a block from thin ice without moving leaves it whole', () {
      final r1 = go(start(['S-#', '.o.', '...']), right);
      expect(r1.state.sleds, [1]);
      final r2 = go(r1.state, down);
      expect(r2.steps, 0);
      expect(r2.state.blocks, {7});
      expect(r2.state.broke, isEmpty);
    });
  });

  group('loose ice blocks', () {
    test('a pushed block slides to the floe edge; the sled stays put', () {
      final r = go(start(['So..']), right);
      expect(r.state.sleds, [0]);
      expect(r.steps, 0);
      expect(r.pushed, isTrue);
      expect(r.sank, isFalse);
      expect(r.state.blocks, {3});
      expect(ev(r), [(bump, 0, 1, null, -1, 0), (push, 0, 1, 3, -1, 0)]);
    });

    test('block stops before rock, igloo, block, parcel and sled', () {
      expect(go(start(['So.#']), right).state.blocks, {2});
      expect(go(start(['So.1']), right).state.blocks, {2});
      expect(go(start(['So.o']), right).state.blocks, {2, 3});
      expect(go(start(['So.a']), right).state.blocks, {2});
      expect(go(start(['So.T']), right).state.blocks, {2});
    });

    test('block moves onto snow and stops there; it can be pushed again', () {
      final r = go(start(['So.*.']), right);
      expect(r.state.blocks, {3});
      expect(r.state.tileAt(3), Tile.snow);
      final r2 = go(r.state, right);
      expect(r2.state.sleds, [2]);
      expect(r2.state.blocks, {4});
      expect(ev(r2), [(bump, 2, 3, null, -1, 0), (push, 2, 3, 4, -1, 0)]);
    });

    test('block sinks into open water and leaves ice for good', () {
      final r = go(start(['So.~.']), right);
      expect(r.state.blocks, isEmpty);
      expect(r.state.filled, {3});
      expect(r.state.tileAt(3), Tile.ice);
      expect(r.sank, isTrue);
      expect(r.pushed, isTrue);
      expect(ev(r), [(bump, 0, 1, null, -1, 0), (sink, 0, 1, 3, -1, 0)]);
      final r2 = go(r.state, right);
      expect(r2.state.sleds, [4]);
    });

    test('block slides over thin ice without cracking it and may stop on it', () {
      final r = go(start(['So-#']), right);
      expect(r.state.blocks, {2});
      expect(r.state.broke, isEmpty);
      final r2 = go(start(['So-..']), right);
      expect(r2.state.blocks, {4});
      expect(r2.state.broke, isEmpty);
    });

    test('block sinks into cracked thin ice, which becomes ice', () {
      var s = start(['..S.#', '..-o.', '.....']);
      s = go(s, down).state; // crosses (2,1): cracks it
      expect(s.broke, {7});
      s = go(s, right).state;
      s = go(s, up).state; // stops at (4,1) under the rock
      expect(s.sleds, [9]);
      final r = go(s, left);
      expect(ev(r), [(bump, 0, 8, null, -1, 0), (sink, 0, 8, 7, -1, 0)]);
      expect(r.state.broke, isEmpty);
      expect(r.state.filled, {7});
      expect(r.state.blocks, isEmpty);
      expect(r.state.tileAt(7), Tile.ice);
    });

    test('a failed push is refused when the sled did not move', () {
      expect(slide(start(['So#']), 0, right), isNull);
      expect(slide(start(['So']), 0, right), isNull);
      expect(slide(start(['SoT']), 0, right), isNull);
    });

    test('a failed push after moving counts and ends with a bump', () {
      final r = go(start(['S.o#']), right);
      expect(r.state.sleds, [1]);
      expect(r.pushed, isFalse);
      expect(r.state.blocks, {2});
      expect(ev(r), [(bump, 1, 2, null, -1, 0)]);
    });
  });

  group('two sleds', () {
    test('each sled stops the other', () {
      final s0 = start(['S..T']);
      final r = go(s0, right);
      expect(r.state.sleds, [2, 3]);
      expect(ev(r), [(bump, 2, 3, null, -1, 0)]);
      final r2 = go(s0, left, who: 1);
      expect(r2.state.sleds, [0, 1]);
      expect(r2.sled, 1);
      // Side by side: no move, refused.
      expect(slide(r.state, 0, right), isNull);
      expect(slide(r.state, 1, left), isNull);
    });

    test('each sled carries its own parcels and may deliver', () {
      final s0 = start(['S.aT', '1...']);
      final r1 = go(s0, left, who: 1);
      expect(r1.state.sleds, [0, 1]);
      expect(r1.state.carriedBy(1, 0), 1);
      expect(r1.state.carriedBy(0, 0), 0);
      expect(r1.state.carried, [0, 0, 0, 1, 0, 0]);
      final r2 = go(r1.state, down, who: 1);
      expect(r2.state.sleds, [0, 5]);
      final r3 = go(r2.state, left, who: 1);
      expect(r3.delivered, 1);
      expect(r3.state.isWon, isTrue);
      // Pip bumping the igloo had nothing to deliver.
      expect(slide(r1.state, 0, down), isNull);
    });
  });

  group('slide result', () {
    test('before/state/dir and immutability', () {
      final s0 = start(['S-a.*.1']);
      final r = go(s0, right);
      expect(r.before, same(s0));
      expect(r.dir, right);
      expect(r.state.sleds, [4]);
      expect(ev(r), [
        (crack, 2, 1, null, -1, 0),
        (pickup, 2, 2, null, 0, 0),
        (snowStop, 4, 4, null, -1, 0),
      ]);
      // The old state is unchanged.
      expect(s0.sleds, [0]);
      expect(s0.broke, isEmpty);
      expect(s0.parcels, {2: 0});
      expect(() => r.state.sleds.add(1), throwsUnsupportedError);
    });

    test('state keys differ by position and match for equal states', () {
      final a = go(start(['S..#', '....']), right).state;
      final b = go(go(start(['S..#', '....']), down).state, up).state;
      expect(a.key == FloeState.start(a.level).key, isFalse);
      expect(go(b, right).state.key, a.key);
    });
  });

  group('solver', () {
    test('finds par and an optimal line', () {
      final l = lv(['.....', '.#...', 'S.a.1', '.....', '.....']);
      final r = solve(FloeState.start(l));
      expect(r.status, SolveStatus.solved);
      expect(r.isSolved, isTrue);
      expect(r.par, 1);
      expect(r.firstMove, (0, right));
      expect(replay(l, r.moves)!.isWon, isTrue);
    });

    test('a won state solves at 0', () {
      final r = solve(start(['S..1']));
      expect(r.isSolved, isTrue);
      expect(r.par, 0);
      expect(r.firstMove, isNull);
    });

    test('proves no way through', () {
      final r = solve(start(['S#a1']));
      expect(r.status, SolveStatus.unsolvable);
      expect(r.par, -1);
      // Thin ice can strand the sled: after the pickup no swipe is possible.
      final s0 = start(['a-S1']);
      expect(hasAnyMove(s0), isTrue);
      final stuck = go(s0, left).state;
      expect(stuck.broke, {1});
      expect(hasAnyMove(stuck), isFalse);
      expect(solve(stuck).status, SolveStatus.unsolvable);
    });

    test('reports tooBig at the state cap', () {
      final l = lv(['#...#..', 'S......', '.......', '...a...', '.......', '...1...', '....T..']);
      expect(solve(FloeState.start(l), stateLimit: 3).status, SolveStatus.tooBig);
      expect(solve(FloeState.start(l)).par, 3);
    });

    test('solves from a mid-floe state', () {
      final l = lv(['S.a.#', '.....', '....1']);
      var s = FloeState.start(l);
      final full = solve(s).par;
      s = go(s, right).state;
      final rest = solve(s);
      expect(rest.isSolved, isTrue);
      expect(rest.par, lessThanOrEqualTo(full));
    });

    test('replay returns null when a move is refused', () {
      final l = lv(['S#..']);
      expect(replay(l, [(0, right)]), isNull);
      expect(replay(l, [(0, down)]), isNull);
      expect(replay(l, const []), isNotNull);
    });
  });
}
