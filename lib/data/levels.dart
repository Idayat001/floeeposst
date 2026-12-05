import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../engine/floe.dart';
import 'routes.dart';

/// A route (chapter) of floes.
class RouteData {
  const RouteData({required this.index, required this.levels});

  final int index;
  final List<FloeLevel> levels;

  RouteInfo get info => routeInfos[index];
  String get name => info.name;
  int get firstId => levels.first.id;
  int get lastId => levels.last.id;
}

/// All floes, loaded once from `assets/levels/floes.json` (baked by
/// `docs/prototype/floe_sim.py`).
class LevelRepo {
  LevelRepo._(this.routes, this.dailyPool);

  static LevelRepo? _instance;
  static LevelRepo get instance {
    final i = _instance;
    if (i == null) throw StateError('LevelRepo.load() has not run');
    return i;
  }

  static bool get isLoaded => _instance != null;

  /// Loads the bundled levels (idempotent).
  static Future<LevelRepo> load() async {
    if (_instance != null) return _instance!;
    final text = await rootBundle.loadString('assets/levels/floes.json');
    return _instance = fromJson(text);
  }

  /// Parses the baked JSON (also used directly by tests).
  static LevelRepo fromJson(String text) {
    final data = jsonDecode(text) as Map<String, dynamic>;
    final routes = <RouteData>[];
    final rs = data['routes'] as List;
    for (var ri = 0; ri < rs.length; ri++) {
      final levels = <FloeLevel>[];
      for (final raw in (rs[ri] as Map)['levels'] as List) {
        final m = raw as Map<String, dynamic>;
        levels.add(FloeLevel.parse(
          id: m['id'] as int,
          title: m['title'] as String,
          route: ri,
          rows: (m['rows'] as List).cast<String>(),
          par: m['par'] as int,
          tutorial: m['tutorial'] == true,
          finale: m['finale'] == true,
          solution: m['solution'] as String?,
        ));
      }
      routes.add(RouteData(index: ri, levels: List.unmodifiable(levels)));
    }
    final daily = <FloeLevel>[];
    final ds = data['daily'] as List;
    for (var i = 0; i < ds.length; i++) {
      final m = ds[i] as Map<String, dynamic>;
      daily.add(FloeLevel.parse(
        id: dailyIdBase + i,
        title: 'Daily Dispatch',
        route: i % 4,
        rows: (m['rows'] as List).cast<String>(),
        par: m['par'] as int,
        solution: m['solution'] as String?,
      ));
    }
    return _instance = LevelRepo._(List.unmodifiable(routes), List.unmodifiable(daily));
  }

  /// Daily floes have ids `dailyIdBase + poolIndex`.
  static const int dailyIdBase = 10000;

  final List<RouteData> routes;

  /// 366 Daily Dispatch floes; `dailyPool[i].route == i % 4`.
  final List<FloeLevel> dailyPool;

  late final List<FloeLevel> all = [for (final r in routes) ...r.levels];
  late final Map<int, FloeLevel> _byId = {for (final l in all) l.id: l};

  int get count => all.length;

  /// Campaign floe by id (1..60) or daily floe by id (>= dailyIdBase).
  FloeLevel byId(int id) =>
      id >= dailyIdBase ? dailyPool[id - dailyIdBase] : _byId[id]!;

  /// The floe after [id] in the campaign, or null after the last.
  FloeLevel? next(int id) => _byId[id + 1];

  RouteData routeOf(int id) => routes[byId(id).route];
}
