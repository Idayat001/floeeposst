// Saved progress, rewards and unlocks (GDD §2.6, §6, §7).
// Words: pawprints (1-3 per floe), fish, compass charges, pennants, Daily Dispatch.
//
// The public API was fixed by phase 01; phase 05 implemented the bodies
// (persistence with shared_preferences, pennants, daily streak, stats,
// Kennel). Works in memory until [Progress.load] has run.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/levels.dart';
import 'daily.dart';
import 'kennel_catalog.dart';
import 'pennants.dart';

class FloeBest {
  const FloeBest({required this.paws, required this.slides});
  final int paws;
  final int slides;
}

/// What happened on one delivered floe; built by the floe screen.
class DeliveryReport {
  const DeliveryReport({
    required this.levelId,
    required this.slides,
    required this.par,
    this.dailyDate,
    this.usedCompass = false,
    this.usedUndoOrRestart = false,
    this.bridges = 0,
    this.slidesCounted = 0,
  });

  /// Campaign id 1..60, or a daily id (>= LevelRepo.dailyIdBase).
  final int levelId;
  final int slides;
  final int par;

  /// Set for the Daily Dispatch (local date of the round).
  final DateTime? dailyDate;
  final bool usedCompass;
  final bool usedUndoOrRestart;

  /// Blocks sunk into water during the winning run.
  final int bridges;

  /// Every counted slide made on this visit to the floe, including slides
  /// later undone and runs abandoned by Start Again (Long Haul pennant).
  final int slidesCounted;

  bool get isDaily => dailyDate != null;
}

/// What the result card shows.
class DeliveryReward {
  const DeliveryReward({
    required this.paws,
    required this.fish,
    required this.newBest,
    required this.firstTime,
    this.compassGained = 0,
    this.pennants = const [],
    this.routeCompleted,
    this.routeOpened,
  });

  final int paws;

  /// Fish paid for the delivery itself (pennant fish, +10 each, are paid on
  /// top and are not included here).
  final int fish;
  final bool newBest;
  final bool firstTime;
  final int compassGained;

  /// Ids of pennants earned by this delivery (see pennants.dart).
  final List<String> pennants;

  /// Route index completed by this delivery (finale), if any.
  final int? routeCompleted;

  /// Route index opened by this delivery, if any.
  final int? routeOpened;
}

class ProgressStats {
  const ProgressStats({
    this.slides = 0,
    this.parNoCompass = 0,
    this.bridges = 0,
    this.cleanRuns = 0,
    this.fishTotal = 0,
    this.compassUsed = 0,
    this.purchases = 0,
  });

  /// Slides counted (undone and abandoned ones included).
  final int slides;

  /// Distinct campaign floes delivered at par in runs without the compass.
  final int parNoCompass;

  /// Ice blocks sunk on delivered runs.
  final int bridges;

  /// Deliveries with no Undo, no Start Again and no compass.
  final int cleanRuns;

  /// All fish ever earned (deliveries and pennants).
  final int fishTotal;
  final int compassUsed;
  final int purchases;
}

class Progress extends ChangeNotifier {
  Progress._();
  static final Progress instance = Progress._();

  static const int compassStart = 2;
  static const int compassMax = 5;
  static const int campaignCount = 60;

  /// Floes per route when [LevelRepo] is not loaded (GDD §3).
  static const List<int> routeSizes = [8, 12, 13, 13, 14];

  /// Days of Daily Dispatch results kept in `fp.daily`.
  static const int dailyKeepDays = 60;

  // shared_preferences keys (GDD §7).
  static const kBest = 'fp.best';
  static const kFish = 'fp.fish';
  static const kCompass = 'fp.compass';
  static const kDaily = 'fp.daily';
  static const kStreak = 'fp.streak';
  static const kStreakBest = 'fp.streakBest';
  static const kPennants = 'fp.pennants';
  static const kStats = 'fp.stats';
  static const kKennel = 'fp.kennel';
  static const kPrimerSeen = 'fp.primerSeen';
  static const List<String> savedKeys = [
    kBest, kFish, kCompass, kDaily, kStreak, kStreakBest, kPennants, kStats, kKennel, kPrimerSeen,
  ];

  /// Pawprints: 3 if slides <= par, 2 if slides <= par + 3, else 1.
  static int pawsFor(int slides, int par) => slides <= par ? 3 : (slides <= par + 3 ? 2 : 1);

  /// Clock used for "today" (streak display). Tests may replace it.
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  SharedPreferences? _prefs;

  final Map<int, FloeBest> _best = {};
  int _fish = 0;
  int _compass = compassStart;
  final Map<String, int> _daily = {};
  int _streak = 0;
  int _streakBest = 0;
  final Set<String> _pennants = {};
  int _slides = 0;
  final Set<int> _parNoCompassIds = {};
  int _sunk = 0;
  int _cleanRuns = 0;
  int _fishTotal = 0;
  int _compassUsed = 0;
  int _purchases = 0;
  final Set<String> _owned = {};
  final Map<KennelSlot, String> _worn = {};
  final Set<String> _primerSeen = {};
  List<String> _lastBuyPennants = const [];

  // ---------------------------------------------------------------- load/save

  void _clearMemory() {
    _best.clear();
    _fish = 0;
    _compass = compassStart;
    _daily.clear();
    _streak = 0;
    _streakBest = 0;
    _pennants.clear();
    _slides = 0;
    _parNoCompassIds.clear();
    _sunk = 0;
    _cleanRuns = 0;
    _fishTotal = 0;
    _compassUsed = 0;
    _purchases = 0;
    _owned.clear();
    _worn.clear();
    _primerSeen.clear();
    _lastBuyPennants = const [];
  }

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    _clearMemory();
    try {
      final best = p.getString(kBest);
      if (best != null) {
        (jsonDecode(best) as Map).forEach((k, v) {
          final id = int.tryParse('$k');
          if (id == null || v is! Map) return;
          _best[id] = FloeBest(paws: (v['paws'] as num).toInt(), slides: (v['slides'] as num).toInt());
        });
      }
    } catch (_) {
      _best.clear();
    }
    _fish = p.getInt(kFish) ?? 0;
    _compass = (p.getInt(kCompass) ?? compassStart).clamp(0, compassMax);
    try {
      final daily = p.getString(kDaily);
      if (daily != null) {
        (jsonDecode(daily) as Map).forEach((k, v) {
          if (v is num) _daily['$k'] = v.toInt();
        });
      }
    } catch (_) {
      _daily.clear();
    }
    _streak = p.getInt(kStreak) ?? 0;
    _streakBest = p.getInt(kStreakBest) ?? 0;
    _pennants.addAll((p.getStringList(kPennants) ?? const []).where(_isPennantId));
    try {
      final stats = p.getString(kStats);
      if (stats != null) {
        final m = jsonDecode(stats) as Map;
        _slides = (m['slides'] as num?)?.toInt() ?? 0;
        _parNoCompassIds.addAll(((m['parNoCompassIds'] as List?) ?? const []).map((e) => (e as num).toInt()));
        _sunk = (m['sunk'] as num?)?.toInt() ?? 0;
        _cleanRuns = (m['cleanRuns'] as num?)?.toInt() ?? 0;
        _fishTotal = (m['fishTotal'] as num?)?.toInt() ?? 0;
        _compassUsed = (m['compassUsed'] as num?)?.toInt() ?? 0;
        _purchases = (m['purchases'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {/* keep zeros */}
    try {
      final kennel = p.getString(kKennel);
      if (kennel != null) {
        final m = jsonDecode(kennel) as Map;
        _owned.addAll(((m['owned'] as List?) ?? const []).map((e) => '$e').where(_isItemId));
        final worn = (m['worn'] as Map?) ?? const {};
        for (final slot in KennelSlot.values) {
          final id = worn[slot.name];
          if (id is String && _isItemId(id) && itemById(id).slot == slot) _worn[slot] = id;
        }
      }
    } catch (_) {/* defaults */}
    _primerSeen.addAll(p.getStringList(kPrimerSeen) ?? const []);
    notifyListeners();
  }

  static bool _isPennantId(String id) => pennantList.any((p) => p.id == id);
  static bool _isItemId(String id) => kennelItems.any((i) => i.id == id);

  void _save() {
    final p = _prefs;
    if (p == null) return;
    p.setString(kBest, jsonEncode({
      for (final e in _best.entries) '${e.key}': {'paws': e.value.paws, 'slides': e.value.slides},
    }));
    p.setInt(kFish, _fish);
    p.setInt(kCompass, _compass);
    p.setString(kDaily, jsonEncode(_daily));
    p.setInt(kStreak, _streak);
    p.setInt(kStreakBest, _streakBest);
    p.setStringList(kPennants, [for (final x in pennantList) if (_pennants.contains(x.id)) x.id]);
    p.setString(kStats, jsonEncode({
      'slides': _slides,
      'parNoCompassIds': (_parNoCompassIds.toList()..sort()),
      'sunk': _sunk,
      'cleanRuns': _cleanRuns,
      'fishTotal': _fishTotal,
      'compassUsed': _compassUsed,
      'purchases': _purchases,
    }));
    p.setString(kKennel, jsonEncode({
      'owned': [for (final i in kennelItems) if (_owned.contains(i.id)) i.id],
      'worn': {for (final e in _worn.entries) e.key.name: e.value},
    }));
    p.setStringList(kPrimerSeen, _primerSeen.toList()..sort());
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  // ------------------------------------------------------------------- routes

  /// Number of routes (5).
  int get routeCount => LevelRepo.isLoaded ? LevelRepo.instance.routes.length : routeSizes.length;

  /// First floe id of route [route] (0-based).
  int routeFirstId(int route) {
    if (LevelRepo.isLoaded) return LevelRepo.instance.routes[route].firstId;
    var id = 1;
    for (var i = 0; i < route; i++) {
      id += routeSizes[i];
    }
    return id;
  }

  /// Last (finale) floe id of route [route] (0-based).
  int routeLastId(int route) {
    if (LevelRepo.isLoaded) return LevelRepo.instance.routes[route].lastId;
    return routeFirstId(route) + routeSizes[route] - 1;
  }

  /// Route index (0..4) of campaign floe [levelId].
  int routeIndexOf(int levelId) {
    for (var r = 0; r < routeCount; r++) {
      if (levelId <= routeLastId(r)) return r;
    }
    return routeCount - 1;
  }

  // ---------------------------------------------------------------- campaign

  int get fish => _fish;
  int get compass => _compass;

  FloeBest? best(int levelId) => _best[levelId];
  bool isDelivered(int levelId) => _best.containsKey(levelId);

  /// Floe n opens when floe n-1 is delivered (floe 1 always open).
  bool isUnlocked(int levelId) => levelId <= 1 || isDelivered(levelId - 1);

  /// The lowest undelivered campaign floe (61 when all are delivered).
  int get nextFloeId {
    for (var i = 1; i <= campaignCount; i++) {
      if (!isDelivered(i)) return i;
    }
    return campaignCount + 1;
  }

  /// Highest route index (0..4) with an unlocked floe (a route is reached
  /// when its first floe is open).
  int get reachedRoute {
    for (var r = routeCount - 1; r > 0; r--) {
      if (isUnlocked(routeFirstId(r))) return r;
    }
    return 0;
  }

  /// Best pawprints on route [route] (Daily Dispatch never counts).
  int routePaws(int route) {
    if (route < 0 || route >= routeCount) return 0;
    var sum = 0;
    for (var id = routeFirstId(route); id <= routeLastId(route); id++) {
      sum += _best[id]?.paws ?? 0;
    }
    return sum;
  }

  int get totalPaws => _best.values.fold(0, (a, b) => a + b.paws);
  int get deliveredCount => _best.length;

  /// Daily Dispatch opens after floe 3 is delivered.
  bool get dailyOpen => isDelivered(3);

  // ------------------------------------------------------------------- daily

  /// date key 'yyyy-mm-dd' -> paws (best of that day, last 60 days).
  Map<String, int> get dailyResults => Map.unmodifiable(_daily);
  bool dailyDoneOn(DateTime date) => _daily.containsKey(Dispatch.dateKey(date));

  /// Pawprints earned on the Daily Dispatch for [date], or null if not delivered.
  int? dailyPawsOn(DateTime date) => _daily[Dispatch.dateKey(date)];

  /// The Daily Dispatch floe id for [date] at the current progress.
  int dailyLevelId(DateTime date) {
    final size = LevelRepo.isLoaded ? LevelRepo.instance.dailyPool.length : 366;
    return LevelRepo.dailyIdBase + Dispatch.poolIndex(date, reachedRoute, size);
  }

  /// Current streak: the saved streak while it is still alive (last delivery
  /// today or yesterday, by [clock]), else 0.
  int get streak {
    if (_streak == 0 || _daily.isEmpty) return 0;
    final today = Dispatch.dateOnly(clock());
    if (dailyDoneOn(today) || dailyDoneOn(Dispatch.previousDay(today))) return _streak;
    return 0;
  }

  int get streakBest => _streakBest;

  String? get _lastDailyKey {
    String? last;
    for (final k in _daily.keys) {
      if (last == null || k.compareTo(last) > 0) last = k;
    }
    return last;
  }

  void _pruneDaily(DateTime newest) {
    final cut = Dispatch.dayIndex(newest) - dailyKeepDays;
    _daily.removeWhere((k, _) {
      final d = Dispatch.parseKey(k);
      return d == null || Dispatch.dayIndex(d) <= cut;
    });
  }

  // --------------------------------------------------------------- pennants

  Set<String> get pennants => Set.unmodifiable(_pennants);

  /// Pennants earned by the last successful [buy] (empty otherwise).
  List<String> get lastBuyPennants => _lastBuyPennants;

  ProgressStats get stats => ProgressStats(
        slides: _slides,
        parNoCompass: _parNoCompassIds.length,
        bridges: _sunk,
        cleanRuns: _cleanRuns,
        fishTotal: _fishTotal,
        compassUsed: _compassUsed,
        purchases: _purchases,
      );

  List<String> _awardPennants({bool steadyRun = false}) {
    final facts = PennantFacts(
      bestPaws: {for (final e in _best.entries) e.key: e.value.paws},
      finaleIds: [for (var r = 0; r < routeCount; r++) routeLastId(r)],
      dailyDelivered: _daily.isNotEmpty,
      streakBest: _streakBest,
      steadyRun: steadyRun,
      parNoCompassFloes: _parNoCompassIds.length,
      sunk: _sunk,
      slides: _slides,
      purchases: _purchases,
    );
    final earned = newPennants(facts, _pennants);
    for (final id in earned) {
      _pennants.add(id);
      _earnFish(pennantFish);
    }
    return earned;
  }

  void _earnFish(int n) {
    _fish += n;
    _fishTotal += n;
  }

  /// Adds up to [n] compass charges (capped at [compassMax]); returns the
  /// number actually added.
  int _gainCompass(int n) {
    final before = _compass;
    _compass = math.min(compassMax, _compass + n);
    return _compass - before;
  }

  // ---------------------------------------------------------------- actions

  /// Uses one compass charge; false when none are left.
  bool useCompass() {
    if (_compass <= 0) return false;
    _compass--;
    _compassUsed++;
    _changed();
    return true;
  }

  DeliveryReward recordDelivery(DeliveryReport r) {
    final paws = pawsFor(r.slides, r.par);
    var fish = 0;
    var compassGained = 0;
    var newBest = false;
    var firstTime = false;
    int? routeCompleted;
    int? routeOpened;

    if (r.isDaily) {
      final date = Dispatch.dateOnly(r.dailyDate!);
      final key = Dispatch.dateKey(date);
      final prev = _daily[key];
      firstTime = prev == null;
      newBest = prev == null || paws > prev;
      if (firstTime) {
        fish = 15 + 3 * paws;
        compassGained = _gainCompass(1);
        final yKey = Dispatch.dateKey(Dispatch.previousDay(date));
        if (_lastDailyKey == yKey) {
          _streak = _streak + 1;
        } else {
          _daily[key] = paws;
          _streak = Dispatch.runEndingOn(date, _daily.keys.toSet());
        }
        _streakBest = math.max(_streakBest, _streak);
      }
      _daily[key] = math.max(prev ?? 0, paws);
      _pruneDaily(date);
    } else {
      final prev = _best[r.levelId];
      firstTime = prev == null;
      newBest = prev == null || paws > prev.paws || r.slides < prev.slides;
      if (prev == null) {
        fish = 5 + 3 * paws;
      } else if (paws > prev.paws) {
        fish = 3 * (paws - prev.paws);
      } else {
        fish = 1;
      }
      if (prev == null || r.slides < prev.slides) {
        _best[r.levelId] = FloeBest(paws: math.max(paws, prev?.paws ?? 0), slides: r.slides);
      }
      if (firstTime && r.levelId >= 1 && r.levelId <= campaignCount) {
        final route = routeIndexOf(r.levelId);
        if (r.levelId == routeLastId(route)) {
          routeCompleted = route;
          compassGained = _gainCompass(1);
          if (route + 1 < routeCount && isUnlocked(routeFirstId(route + 1))) {
            routeOpened = route + 1;
          }
        }
      }
      if (paws == 3 && !r.usedCompass && r.levelId <= campaignCount) {
        _parNoCompassIds.add(r.levelId);
      }
    }

    _earnFish(fish);
    _slides += math.max(r.slidesCounted, r.slides);
    _sunk += r.bridges;
    if (!r.usedCompass && !r.usedUndoOrRestart) _cleanRuns++;
    final steady = r.par >= 8 && r.slides <= r.par && !r.usedUndoOrRestart;
    final pennants = _awardPennants(steadyRun: steady);
    _changed();
    return DeliveryReward(
      paws: paws,
      fish: fish,
      newBest: newBest,
      firstTime: firstTime,
      compassGained: compassGained,
      pennants: pennants,
      routeCompleted: routeCompleted,
      routeOpened: routeOpened,
    );
  }

  // ------------------------------------------------------------------ Kennel

  /// Owned item ids (the three free defaults always included).
  Set<String> get owned => {
        for (final s in KennelSlot.values) defaultItem(s).id,
        ..._owned,
      };

  String worn(KennelSlot slot) => _worn[slot] ?? defaultItem(slot).id;
  bool owns(String itemId) => owned.contains(itemId);

  /// Buys an item for fish; false when not enough fish or already owned.
  /// Pennants earned by the purchase are in [lastBuyPennants]. The item is
  /// not worn automatically.
  bool buy(String itemId) {
    if (!_isItemId(itemId) || owns(itemId)) return false;
    final item = itemById(itemId);
    if (_fish < item.price) return false;
    _fish -= item.price;
    _owned.add(itemId);
    _purchases++;
    _lastBuyPennants = _awardPennants();
    _changed();
    return true;
  }

  /// Wears an owned item in its slot; ignored when not owned.
  void wear(String itemId) {
    if (!_isItemId(itemId) || !owns(itemId)) return;
    final slot = itemById(itemId).slot;
    if (worn(slot) == itemId) return;
    _worn[slot] = itemId;
    _changed();
  }

  // ------------------------------------------------------------------ Primer

  bool primerSeen(String cardId) => _primerSeen.contains(cardId);
  void markPrimerSeen(String cardId) {
    if (!_primerSeen.add(cardId)) return;
    _changed();
  }

  /// Clears everything except settings (Clear the Rack, GDD §7).
  Future<void> resetAll() async {
    _clearMemory();
    final p = _prefs;
    if (p != null) {
      for (final k in savedKeys) {
        await p.remove(k);
      }
    }
    notifyListeners();
  }
}
