// The 18 pennants (GDD §6.2), flown from the sled. Each pays +10 fish once.
// PHASE 01: final ids, names and conditions. Phase 05 adds evaluation.
// Daily Dispatch pawprints never count toward route pawprint totals.

class Pennant {
  const Pennant(this.id, this.name, this.condition);
  final String id;
  final String name;

  /// Shown under an unearned pennant.
  final String condition;
}

const int pennantFish = 10;

const List<Pennant> pennantList = [
  Pennant('first_delivery', 'First Delivery', 'Deliver floe 1.'),
  Pennant('route_1', 'Harbour Hand', 'Finish Harbour Floe.'),
  Pennant('route_2', 'Snowshoe', 'Finish Drift Shore.'),
  Pennant('route_3', 'Crackle Proof', 'Finish Crackle Bay.'),
  Pennant('route_4', 'Bridge Builder', 'Finish Bergwater Sound.'),
  Pennant('route_5', 'Aurora Musher', 'Finish Aurora Run.'),
  Pennant('par_first', 'Par Excellence', 'Earn three pawprints on a floe.'),
  Pennant('paws_60', 'Paw Collector', 'Collect 60 pawprints on the routes.'),
  Pennant('two_paw_all', 'Steady Sled', 'Earn two or more pawprints on all 60 floes.'),
  Pennant('paws_180', 'Postmaster', 'Collect all 180 pawprints.'),
  Pennant('daily_first', 'First Dispatch', 'Deliver your first Daily Dispatch.'),
  Pennant('streak_7', 'Week of Mail', 'Deliver the Daily Dispatch 7 days in a row.'),
  Pennant('streak_30', 'Month of Mail', 'Deliver the Daily Dispatch 30 days in a row.'),
  Pennant('steady_paws', 'Steady Paws', 'Deliver a floe of par 8 or more at par without Undo or Start Again.'),
  Pennant('reader_of_ice', 'Reader of Ice', 'Deliver 10 different floes at par without using the compass on them.'),
  Pennant('bridgewright', 'Bridgewright', 'Sink 10 ice blocks into water on delivered floes.'),
  Pennant('long_haul', 'Long Haul', 'Make 1,000 slides (undone slides count too).'),
  Pennant('kennel_proud', 'Kennel Proud', 'Buy 5 Kennel items.'),
];

Pennant pennantById(String id) => pennantList.firstWhere((p) => p.id == id);

/// Everything pennant conditions look at (GDD §6.2). Built by [Progress]
/// after each delivery and each Kennel purchase.
class PennantFacts {
  const PennantFacts({
    required this.bestPaws,
    required this.finaleIds,
    this.dailyDelivered = false,
    this.streakBest = 0,
    this.steadyRun = false,
    this.parNoCompassFloes = 0,
    this.sunk = 0,
    this.slides = 0,
    this.purchases = 0,
  });

  /// Best pawprints per delivered campaign floe (Daily Dispatch never counts).
  final Map<int, int> bestPaws;

  /// The last floe id of each route, route 1 first.
  final List<int> finaleIds;
  final bool dailyDelivered;
  final int streakBest;

  /// True when the delivery just made was a par >= 8 floe at par with no
  /// Undo and no Start Again.
  final bool steadyRun;

  /// Distinct floes delivered at par in runs that used no compass.
  final int parNoCompassFloes;

  /// Blocks sunk on delivered runs.
  final int sunk;

  /// Slides counted, undone ones included.
  final int slides;

  /// Kennel items bought.
  final int purchases;
}

/// Number of campaign floes the route pawprint pennants count over.
const int pennantCampaignFloes = 60;

/// Whether the condition of pennant [id] holds for [f].
bool pennantMet(String id, PennantFacts f) {
  final paws = f.bestPaws.values.fold(0, (a, b) => a + b);
  switch (id) {
    case 'first_delivery':
      return f.bestPaws.containsKey(1);
    case 'route_1':
    case 'route_2':
    case 'route_3':
    case 'route_4':
    case 'route_5':
      final r = int.parse(id.substring(6)) - 1;
      return r < f.finaleIds.length && f.bestPaws.containsKey(f.finaleIds[r]);
    case 'par_first':
      return f.bestPaws.values.any((p) => p >= 3);
    case 'paws_60':
      return paws >= 60;
    case 'two_paw_all':
      for (var i = 1; i <= pennantCampaignFloes; i++) {
        if ((f.bestPaws[i] ?? 0) < 2) return false;
      }
      return true;
    case 'paws_180':
      return paws >= pennantCampaignFloes * 3;
    case 'daily_first':
      return f.dailyDelivered;
    case 'streak_7':
      return f.streakBest >= 7;
    case 'streak_30':
      return f.streakBest >= 30;
    case 'steady_paws':
      return f.steadyRun;
    case 'reader_of_ice':
      return f.parNoCompassFloes >= 10;
    case 'bridgewright':
      return f.sunk >= 10;
    case 'long_haul':
      return f.slides >= 1000;
    case 'kennel_proud':
      return f.purchases >= 5;
  }
  return false;
}

/// Ids of pennants whose condition holds and that are not in [earned],
/// in [pennantList] order.
List<String> newPennants(PennantFacts f, Set<String> earned) => [
      for (final p in pennantList)
        if (!earned.contains(p.id) && pennantMet(p.id, f)) p.id,
    ];
