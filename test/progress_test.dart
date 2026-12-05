import 'dart:convert';
import 'dart:io';

import 'package:floe_post/data/levels.dart';
import 'package:floe_post/state/daily.dart';
import 'package:floe_post/state/kennel_catalog.dart';
import 'package:floe_post/state/pennants.dart';
import 'package:floe_post/state/progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final p = Progress.instance;

Future<void> fresh([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  await p.load();
  p.clock = () => DateTime(2026, 6, 15, 12);
}

int parOf(int id) => LevelRepo.instance.byId(id).par;

DeliveryReward deliver(int id, {int extra = 0, bool compass = false, bool undo = false, int bridges = 0, int counted = 0}) =>
    p.recordDelivery(DeliveryReport(
      levelId: id,
      slides: parOf(id) + extra,
      par: parOf(id),
      usedCompass: compass,
      usedUndoOrRestart: undo,
      bridges: bridges,
      slidesCounted: counted,
    ));

DeliveryReward daily(DateTime date, {int slides = 5, int par = 5}) => p.recordDelivery(DeliveryReport(
      levelId: LevelRepo.dailyIdBase + 3,
      slides: slides,
      par: par,
      dailyDate: date,
    ));

void deliverUpTo(int last, {int extra = 0}) {
  for (var i = 1; i <= last; i++) {
    if (!p.isDelivered(i)) deliver(i, extra: extra);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Runs before LevelRepo is loaded: route boundaries fall back to 8/12/13/13/14.
  test('route boundaries without LevelRepo', () async {
    expect(LevelRepo.isLoaded, isFalse);
    await fresh();
    expect([for (var r = 0; r < 5; r++) p.routeFirstId(r)], [1, 9, 21, 34, 47]);
    expect([for (var r = 0; r < 5; r++) p.routeLastId(r)], [8, 20, 33, 46, 60]);
    expect(p.reachedRoute, 0);
    final rw = p.recordDelivery(const DeliveryReport(levelId: 1, slides: 1, par: 1));
    expect(rw.paws, 3);
    expect(p.fish, 14 + 20); // 5+3*3, plus First Delivery and Par Excellence pennants
  });

  group('with levels', () {
    setUpAll(() {
      LevelRepo.fromJson(File('assets/levels/floes.json').readAsStringSync());
    });
    setUp(() => fresh());

    test('repo matches the fallback route boundaries', () {
      for (var r = 0; r < 5; r++) {
        expect(LevelRepo.instance.routes[r].lastId, [8, 20, 33, 46, 60][r]);
        expect(LevelRepo.instance.byId(p.routeLastId(r)).finale, isTrue);
      }
    });

    test('pawprint thresholds', () {
      expect(Progress.pawsFor(5, 5), 3);
      expect(Progress.pawsFor(4, 5), 3);
      expect(Progress.pawsFor(6, 5), 2);
      expect(Progress.pawsFor(8, 5), 2);
      expect(Progress.pawsFor(9, 5), 1);
    });

    test('fish: first, improve, replay', () {
      final a = deliver(5, extra: 4); // 1 pawprint
      expect(a.paws, 1);
      expect(a.fish, 8);
      expect(a.firstTime, isTrue);
      expect(a.newBest, isTrue);
      final b = deliver(5, extra: 0); // 3 pawprints: +2 new
      expect(b.fish, 6);
      expect(b.newBest, isTrue);
      expect(b.firstTime, isFalse);
      final c = deliver(5, extra: 0);
      expect(c.fish, 1);
      expect(c.newBest, isFalse);
      final d = deliver(5, extra: 2); // worse
      expect(d.fish, 1);
      expect(p.best(5)!.paws, 3);
      expect(p.best(5)!.slides, parOf(5));
    });

    test('fewer slides at same pawprints is a new best but pays 1', () {
      deliver(12, extra: 3);
      final r = deliver(12, extra: 1);
      expect(r.paws, 2);
      expect(r.newBest, isTrue);
      expect(r.fish, 1);
      expect(p.best(12)!.slides, parOf(12) + 1);
    });

    test('daily fish once per day, never touches best or route paws', () {
      final day = DateTime(2026, 6, 15);
      final a = daily(day);
      expect(a.fish, 15 + 9);
      expect(a.firstTime, isTrue);
      expect(a.compassGained, 1);
      final b = daily(day, slides: 4);
      expect(b.fish, 0);
      expect(b.compassGained, 0);
      expect(p.best(LevelRepo.dailyIdBase + 3), isNull);
      expect(p.deliveredCount, 0);
      expect(p.totalPaws, 0);
      expect(p.dailyPawsOn(day), 3);
      expect(p.dailyDoneOn(day), isTrue);
      expect(p.dailyDoneOn(DateTime(2026, 6, 14)), isFalse);
      final c = daily(DateTime(2026, 6, 16), slides: 9);
      expect(c.fish, 15 + 3);
    });

    test('daily keeps the best pawprints of the day', () {
      final day = DateTime(2026, 6, 15);
      daily(day, slides: 9);
      final r = daily(day, slides: 5);
      expect(r.newBest, isTrue);
      expect(p.dailyPawsOn(day), 3);
      daily(day, slides: 9);
      expect(p.dailyPawsOn(day), 3);
    });

    test('daily results keep the last 60 days', () {
      final start = DateTime(2026, 1, 1);
      for (var i = 0; i < 80; i++) {
        daily(Dispatch.addDays(start, i));
      }
      expect(p.dailyResults.length, 60);
      expect(p.dailyDoneOn(Dispatch.addDays(start, 19)), isFalse);
      expect(p.dailyDoneOn(Dispatch.addDays(start, 20)), isTrue);
    });

    test('unlock order and reached route', () {
      expect(p.isUnlocked(1), isTrue);
      expect(p.isUnlocked(2), isFalse);
      expect(p.dailyOpen, isFalse);
      deliverUpTo(3);
      expect(p.dailyOpen, isTrue);
      expect(p.nextFloeId, 4);
      expect(p.isUnlocked(4), isTrue);
      expect(p.isUnlocked(5), isFalse);
      expect(p.reachedRoute, 0);
      deliverUpTo(7);
      expect(p.reachedRoute, 0);
      final fin = deliver(8);
      expect(fin.routeCompleted, 0);
      expect(fin.routeOpened, 1);
      expect(p.reachedRoute, 1);
      final again = deliver(8);
      expect(again.routeCompleted, isNull);
      expect(again.routeOpened, isNull);
      deliverUpTo(59);
      expect(p.reachedRoute, 4);
      final last = deliver(60);
      expect(last.routeCompleted, 4);
      expect(last.routeOpened, isNull);
      expect(p.nextFloeId, 61);
      expect(p.deliveredCount, 60);
      expect(p.routePaws(0), 24);
      expect(p.routePaws(4), 42);
      expect(p.totalPaws, 180);
    });

    test('compass: start, use, gains and cap', () {
      expect(p.compass, Progress.compassStart);
      expect(p.useCompass(), isTrue);
      expect(p.useCompass(), isTrue);
      expect(p.useCompass(), isFalse);
      expect(p.compass, 0);
      expect(p.stats.compassUsed, 2);
      deliverUpTo(8);
      expect(p.compass, 1);
      for (var i = 0; i < 6; i++) {
        daily(DateTime(2026, 3, 1 + i));
      }
      expect(p.compass, Progress.compassMax);
      final r = deliverUpToReturningLast(20);
      expect(r.compassGained, 0); // at cap, gain lost
      expect(p.compass, Progress.compassMax);
    });

    test('daily index is deterministic and falls back to reached route', () {
      final d = DateTime(2026, 1, 4); // dayIndex 3 -> slot 3, route 3
      expect(Dispatch.dayIndex(d), 3);
      expect(Dispatch.poolIndex(d, 4, 366), 3);
      expect(Dispatch.poolIndex(d, 3, 366), 3);
      expect(Dispatch.poolIndex(d, 1, 366), 1);
      expect(Dispatch.poolIndex(d, 0, 366), 0);
      expect(Dispatch.poolIndex(DateTime(2027, 1, 1, 23), 3, 366), 365 % 366);
      expect(Dispatch.poolIndex(DateTime(2027, 1, 2), 3, 366), 0);
      for (var i = 0; i < 400; i++) {
        final day = Dispatch.addDays(DateTime(2026, 1, 1), i);
        for (var reach = 0; reach < 5; reach++) {
          final a = Dispatch.poolIndex(day, reach, 366);
          expect(a, Dispatch.poolIndex(DateTime(day.year, day.month, day.day, 22, 30), reach, 366));
          expect(a % 4, lessThanOrEqualTo(reach.clamp(0, 3)));
          expect(LevelRepo.instance.dailyPool[a].route, a % 4);
        }
      }
      expect(p.dailyLevelId(d), LevelRepo.dailyIdBase);
    });

    test('streak across days and a gap', () {
      daily(DateTime(2026, 6, 10));
      daily(DateTime(2026, 6, 11));
      daily(DateTime(2026, 6, 11)); // same day again
      daily(DateTime(2026, 6, 12));
      p.clock = () => DateTime(2026, 6, 13, 9);
      expect(p.streak, 3);
      p.clock = () => DateTime(2026, 6, 14, 9);
      expect(p.streak, 0); // missed a day
      daily(DateTime(2026, 6, 14));
      expect(p.streak, 1);
      expect(p.streakBest, 3);
      daily(DateTime(2026, 6, 15));
      p.clock = () => DateTime(2026, 6, 15, 20);
      expect(p.streak, 2);
      expect(Dispatch.runEndingOn(DateTime(2026, 6, 12), p.dailyResults.keys.toSet()), 3);
    });

    test('streak of 7 and 30 pay pennants once', () {
      for (var i = 0; i < 30; i++) {
        daily(Dispatch.addDays(DateTime(2026, 2, 20), i)); // crosses month end
      }
      expect(p.streakBest, 30);
      expect(p.pennants, containsAll(['daily_first', 'streak_7', 'streak_30']));
    });

    test('reset keeps settings', () async {
      await fresh({'fp.sound': false, 'fp.arrowPad': true});
      deliverUpTo(4);
      daily(DateTime(2026, 6, 15));
      p.markPrimerSeen('slide');
      p.buy('harness_lichen');
      await p.resetAll();
      expect(p.fish, 0);
      expect(p.compass, 2);
      expect(p.deliveredCount, 0);
      expect(p.dailyResults, isEmpty);
      expect(p.pennants, isEmpty);
      expect(p.primerSeen('slide'), isFalse);
      expect(p.owns('harness_lichen'), isFalse);
      expect(p.stats.slides, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('fp.sound'), isFalse);
      expect(prefs.getBool('fp.arrowPad'), isTrue);
      for (final k in Progress.savedKeys) {
        expect(prefs.containsKey(k), isFalse, reason: k);
      }
      await p.load();
      expect(p.deliveredCount, 0);
    });

    test('each pennant is awarded exactly once and pays 10 fish', () {
      final seen = <String, int>{};
      void note(List<String> ids) {
        for (final id in ids) {
          seen[id] = (seen[id] ?? 0) + 1;
        }
      }

      // Steady Paws: par >= 8 at par, no undo.
      final steadyId = LevelRepo.instance.all.firstWhere((l) => l.par >= 8).id;

      // A run with undo at par does not earn Steady Paws.
      for (var i = 1; i <= 60; i++) {
        final rw = deliver(i, undo: parOf(i) >= 8, bridges: 1, counted: 20);
        note(rw.pennants);
      }
      expect(seen.containsKey('steady_paws'), isFalse);
      note(deliver(steadyId).pennants);
      note(deliver(steadyId).pennants);
      for (var i = 0; i < 31; i++) {
        note(daily(Dispatch.addDays(DateTime(2026, 4, 1), i)).pennants);
      }
      final fishBefore = p.fish;
      final cheap = [for (final s in KennelSlot.values) ...itemsFor(s).where((i) => i.price == 40)];
      final more = [for (final s in [KennelSlot.harness, KennelSlot.paint]) itemsFor(s).firstWhere((i) => i.price == 80)];
      for (final item in [...cheap, ...more]) {
        expect(p.buy(item.id), isTrue);
        note(p.lastBuyPennants);
      }
      expect(p.lastBuyPennants, ['kennel_proud']);
      expect(p.fish, fishBefore - 120 - 160 + 10);
      expect(p.buy(itemsFor(KennelSlot.paint).last.id), isTrue);
      expect(p.lastBuyPennants, isEmpty);

      for (final pen in pennantList) {
        expect(seen[pen.id], 1, reason: pen.id);
      }
      expect(p.pennants.length, 18);
      expect(p.stats.parNoCompass, 60);
      expect(p.stats.bridges, 60);
      expect(p.stats.slides, greaterThanOrEqualTo(1000));
    });

    test('pennants are not paid for unmet conditions', () {
      deliver(1, extra: 4); // 1 pawprint
      expect(p.pennants, {'first_delivery'});
      expect(p.fish, 8 + 10);
      deliver(2, compass: true); // at par with compass: Par Excellence, not Reader
      expect(p.pennants, {'first_delivery', 'par_first'});
      expect(p.stats.parNoCompass, 0);
      expect(p.stats.cleanRuns, 1);
    });

    test('Kennel buy, wear and insufficient fish', () {
      for (final s in KennelSlot.values) {
        expect(p.owns(defaultItem(s).id), isTrue);
        expect(p.worn(s), defaultItem(s).id);
      }
      expect(p.owned.length, 3);
      expect(p.buy('harness_lichen'), isFalse); // no fish
      p.wear('harness_lichen'); // not owned: ignored
      expect(p.worn(KennelSlot.harness), 'harness_survey');
      deliverUpTo(4); // 4 * 14 + 20 pennant fish
      expect(p.fish, 76);
      expect(p.buy('harness_aurora'), isFalse);
      expect(p.buy('harness_lichen'), isTrue);
      expect(p.fish, 36);
      expect(p.buy('harness_lichen'), isFalse); // already owned
      expect(p.buy('harness_survey'), isFalse); // default owned
      expect(p.stats.purchases, 1);
      expect(p.worn(KennelSlot.harness), 'harness_survey');
      p.wear('harness_lichen');
      expect(p.worn(KennelSlot.harness), 'harness_lichen');
      expect(p.worn(KennelSlot.paint), 'paint_birch');
    });

    test('notifies listeners on every change', () {
      var n = 0;
      void l() => n++;
      p.addListener(l);
      deliver(1);
      p.useCompass();
      p.markPrimerSeen('paws');
      p.markPrimerSeen('paws'); // no change
      p.wear('bag_canvas'); // already worn
      p.removeListener(l);
      expect(n, 3);
    });

    test('persistence round trip', () async {
      deliverUpTo(9, extra: 1);
      deliver(10, bridges: 2, counted: 30);
      daily(DateTime(2026, 6, 14));
      daily(DateTime(2026, 6, 15));
      p.useCompass();
      p.markPrimerSeen('slide');
      expect(p.buy('bag_ochre'), isTrue);
      p.wear('bag_ochre');
      final snapshot = (
        fish: p.fish,
        compass: p.compass,
        paws: p.totalPaws,
        delivered: p.deliveredCount,
        best9: p.best(9)!.slides,
        daily: Map.of(p.dailyResults),
        streak: p.streak,
        streakBest: p.streakBest,
        pennants: Set.of(p.pennants),
        slides: p.stats.slides,
        sunk: p.stats.bridges,
        fishTotal: p.stats.fishTotal,
      );
      final prefs = await SharedPreferences.getInstance();
      final stats = jsonDecode(prefs.getString('fp.stats')!) as Map;
      expect(stats.keys, containsAll(['slides', 'parNoCompassIds', 'sunk', 'fishTotal', 'compassUsed', 'purchases']));
      expect((jsonDecode(prefs.getString('fp.best')!) as Map)['9'], {'paws': 2, 'slides': parOf(9) + 1});

      await p.load(); // reload from the same mock store
      expect(p.fish, snapshot.fish);
      expect(p.compass, snapshot.compass);
      expect(p.totalPaws, snapshot.paws);
      expect(p.deliveredCount, snapshot.delivered);
      expect(p.best(9)!.slides, snapshot.best9);
      expect(p.dailyResults, snapshot.daily);
      expect(p.streak, snapshot.streak);
      expect(p.streakBest, snapshot.streakBest);
      expect(p.pennants, snapshot.pennants);
      expect(p.stats.slides, snapshot.slides);
      expect(p.stats.bridges, snapshot.sunk);
      expect(p.stats.fishTotal, snapshot.fishTotal);
      expect(p.stats.compassUsed, 1);
      expect(p.stats.purchases, 1);
      expect(p.owns('bag_ochre'), isTrue);
      expect(p.worn(KennelSlot.bag), 'bag_ochre');
      expect(p.primerSeen('slide'), isTrue);
    });

    test('load tolerates corrupt saved data', () async {
      await fresh({'fp.best': 'not json', 'fp.stats': '[1]', 'fp.kennel': '{"worn":{"bag":"harness_aurora"}}'});
      expect(p.deliveredCount, 0);
      expect(p.worn(KennelSlot.bag), 'bag_canvas');
      expect(p.compass, 2);
    });
  });
}

DeliveryReward deliverUpToReturningLast(int last) {
  late DeliveryReward r;
  for (var i = 1; i <= last; i++) {
    if (!p.isDelivered(i)) r = deliver(i);
  }
  return r;
}
