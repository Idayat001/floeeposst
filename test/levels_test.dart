// Checks every baked floe in assets/levels/floes.json against the Dart
// solver and the campaign rules (GDD §3, §6.1). Written so a re-bake of the
// generated campaign floes needs no edit here.
import 'dart:io';

import 'package:floe_post/data/levels.dart';
import 'package:floe_post/data/routes.dart';
import 'package:floe_post/engine/floe.dart';
import 'package:floe_post/engine/solver.dart';
import 'package:floe_post/state/daily.dart';
import 'package:flutter_test/flutter_test.dart';

const lessonTitles = [
  ['First Delivery', 'Round the Corner', 'Rocks Make Stops'],
  ['Soft Snow'],
  ['Thin Ice'],
  ['Ice Bridge'],
  ['Two Teams'],
];
const lessonPars = {
  'First Delivery': 1,
  'Round the Corner': 2,
  'Rocks Make Stops': 3,
  'Soft Snow': 2,
  'Thin Ice': 3,
  'Ice Bridge': 2,
  'Two Teams': 3,
};

void main() {
  final repo = LevelRepo.fromJson(File('assets/levels/floes.json').readAsStringSync());

  group('campaign', () {
    test('60 floes on 5 routes of 8/12/13/13/14, ids 1..60 in order', () {
      expect(repo.routes.length, 5);
      expect([for (final r in repo.routes) r.levels.length], [8, 12, 13, 13, 14]);
      expect(repo.count, 60);
      expect([for (final l in repo.all) l.id], List.generate(60, (i) => i + 1));
      for (final r in repo.routes) {
        expect(r.name, routeInfos[r.index].name);
        for (final l in r.levels) {
          expect(l.route, r.index);
          expect(repo.byId(l.id), same(l));
          expect(repo.routeOf(l.id), same(r));
        }
      }
      expect(repo.next(60), isNull);
      expect(repo.next(8)!.id, 9);
    });

    test('lessons are the first floes of their routes, with tips and pars', () {
      for (var ri = 0; ri < 5; ri++) {
        final levels = repo.routes[ri].levels;
        final want = lessonTitles[ri];
        for (var i = 0; i < levels.length; i++) {
          final l = levels[i];
          if (i < want.length) {
            expect(l.tutorial, isTrue, reason: 'floe ${l.id}');
            expect(l.title, want[i]);
            expect(l.par, lessonPars[l.title]);
            expect(lessonTips[l.title], isNotNull);
          } else {
            expect(l.tutorial, isFalse, reason: 'floe ${l.id}');
          }
        }
      }
    });

    test('finales are the last floe of each route', () {
      for (final r in repo.routes) {
        for (final l in r.levels) {
          expect(l.finale, l == r.levels.last, reason: 'floe ${l.id}');
        }
        expect(r.levels.last.title, r.info.finaleTitle);
      }
    });

    test('titles are unique and non-empty', () {
      final titles = [for (final l in repo.all) l.title];
      expect(titles.every((t) => t.trim().isNotEmpty), isTrue);
      expect(titles.toSet().length, titles.length);
    });

    test('par never drops inside a route', () {
      for (final r in repo.routes) {
        for (var i = 1; i < r.levels.length; i++) {
          expect(r.levels[i].par, greaterThanOrEqualTo(r.levels[i - 1].par),
              reason: 'floe ${r.levels[i].id} after ${r.levels[i - 1].id}');
        }
      }
    });

    test('every floe fits 5×5 to 7×9; Juno only on Aurora Run', () {
      for (final l in repo.all) {
        expect(l.w, inInclusiveRange(5, 7), reason: 'floe ${l.id} width');
        expect(l.h, inInclusiveRange(5, 9), reason: 'floe ${l.id} height');
        expect(l.sledCount, l.route == 4 ? 2 : 1, reason: 'floe ${l.id} sleds');
        expect(l.parcelCount, greaterThan(0));
        expect(FloeState.start(l).isWon, isFalse);
      }
    });

    test('baked solution replays to a win in exactly par slides', () {
      for (final l in repo.all) {
        final moves = l.solutionMoves();
        expect(moves.length, l.par, reason: 'floe ${l.id} solution length');
        final end = replay(l, moves);
        expect(end, isNotNull, reason: 'floe ${l.id}: a solution slide was refused');
        expect(end!.isWon, isTrue, reason: 'floe ${l.id} not delivered');
      }
    });

    test('solver par equals baked par on every floe', () {
      for (final l in repo.all) {
        final r = solve(FloeState.start(l));
        expect(r.status, SolveStatus.solved, reason: 'floe ${l.id}');
        expect(r.par, l.par, reason: 'floe ${l.id}');
        expect(replay(l, r.moves)!.isWon, isTrue, reason: 'floe ${l.id}');
      }
    });
  });

  group('daily pool', () {
    test('366 floes, ids from 10000, pool entry i from route i % 4', () {
      expect(repo.dailyPool.length, 366);
      for (var i = 0; i < repo.dailyPool.length; i++) {
        final l = repo.dailyPool[i];
        expect(l.id, LevelRepo.dailyIdBase + i);
        expect(l.route, i % 4);
        expect(repo.byId(l.id), same(l));
        expect(l.sledCount, 1);
        expect(l.w, lessThanOrEqualTo(7));
        expect(l.h, lessThanOrEqualTo(9));
      }
    });

    test('every daily floe replays its baked solution to a win at par', () {
      for (final l in repo.dailyPool) {
        final moves = l.solutionMoves();
        expect(moves.length, l.par, reason: 'daily ${l.id}');
        final end = replay(l, moves);
        expect(end?.isWon, isTrue, reason: 'daily ${l.id}');
      }
    });

    test('solver equals par on 30 daily floes', () {
      for (var k = 0; k < 30; k++) {
        final l = repo.dailyPool[k * 12 + k % 4];
        expect(solve(FloeState.start(l)).par, l.par, reason: 'daily ${l.id}');
      }
    });
  });

  group('Dispatch', () {
    test('dayIndex counts local days from 2026-01-01', () {
      expect(Dispatch.dayIndex(DateTime(2026, 1, 1)), 0);
      expect(Dispatch.dayIndex(DateTime(2026, 1, 1, 23, 59)), 0);
      expect(Dispatch.dayIndex(DateTime(2026, 3, 30, 1)), 88);
      expect(Dispatch.dayIndex(DateTime(2027, 1, 1)), 365);
      expect(Dispatch.dayIndex(DateTime(2025, 12, 31)), -1);
      expect(Dispatch.dateKey(DateTime(2026, 2, 3)), '2026-02-03');
    });

    test('poolIndex never returns a route above reachedRoute and is deterministic', () {
      const pool = 366;
      var day = DateTime(2025, 6, 1);
      for (var n = 0; n < 1200; n++, day = DateTime(day.year, day.month, day.day + 1)) {
        final slot = Dispatch.dayIndex(day) % pool;
        for (var reached = -1; reached <= 6; reached++) {
          final i = Dispatch.poolIndex(day, reached, pool);
          expect(i, inInclusiveRange(0, pool - 1));
          final cap = reached.clamp(0, 3);
          expect(i % 4, lessThanOrEqualTo(cap), reason: '$day reached $reached');
          if (slot % 4 <= cap) {
            expect(i, slot);
          } else {
            expect(i, slot - slot % 4 + cap);
          }
          // Same date (any time of day) and progress -> same floe.
          expect(Dispatch.poolIndex(DateTime(day.year, day.month, day.day, 23, 30), reached, pool), i);
          expect(Dispatch.poolIndex(day, reached, pool), i);
        }
      }
      // Entries match their routes in the real pool.
      final i = Dispatch.poolIndex(DateTime(2026, 12, 4), 1, repo.dailyPool.length);
      expect(repo.dailyPool[i].route, lessThanOrEqualTo(1));
    });
  });
}
