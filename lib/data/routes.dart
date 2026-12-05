// Route (chapter) text, lesson tips and Musher's Primer cards. Final copy
// from docs/GDD.md §3, §4.6 and the copy sheet.

class RouteInfo {
  const RouteInfo({required this.name, required this.idea, required this.finaleTitle});

  final String name;

  /// One line naming what this route adds.
  final String idea;
  final String finaleTitle;
}

const List<RouteInfo> routeInfos = [
  RouteInfo(
    name: 'Harbour Floe',
    idea: 'Slide, pick up, bump to deliver.',
    finaleTitle: 'The Long Quay',
  ),
  RouteInfo(
    name: 'Drift Shore',
    idea: 'Snowdrifts stop the sled on top of them.',
    finaleTitle: 'Blizzard Post',
  ),
  RouteInfo(
    name: 'Crackle Bay',
    idea: 'Thin ice turns to open water behind you.',
    finaleTitle: 'The Crackling Mile',
  ),
  RouteInfo(
    name: 'Bergwater Sound',
    idea: 'Push ice blocks. A block that sinks makes an ice bridge.',
    finaleTitle: 'Bergwater Crossing',
  ),
  RouteInfo(
    name: 'Aurora Run',
    idea: 'Juno joins Pip. Each sled can stop the other.',
    finaleTitle: 'The Aurora Run',
  ),
];

/// One-line tips shown on the hand-made lesson floes, keyed by floe title.
const Map<String, String> lessonTips = {
  'First Delivery': 'Swipe right. The sled slides until something stops it.',
  'Round the Corner': 'Pick up the parcel, then bump its igloo to deliver.',
  'Rocks Make Stops': 'No rock, no stop. Use rocks to turn where you need to.',
  'Soft Snow': 'Snowdrifts stop the sled right on top of them.',
  'Thin Ice': 'Thin ice cracks into water once you leave it. Water stops you too.',
  'Ice Bridge': 'Push the block into the water to make a bridge.',
  'Two Teams': 'Tap Juno to drive her sled. One sled can be the other\'s stop.',
};

/// A Musher's Primer card with a live mini-floe (4×4).
class PrimerCard {
  const PrimerCard({
    required this.id,
    required this.title,
    required this.body,
    required this.rows,
    this.route,
  });

  /// Saved in `fp.primerSeen` once shown.
  final String id;
  final String title;
  final String body;

  /// Mini-floe layout (same codes as the floes). Must be solvable; checked by
  /// test/widget_side_test.dart.
  final List<String> rows;

  /// null for core cards; the route index for a route card (shown once that
  /// route is reached).
  final int? route;
}

const List<PrimerCard> primerCards = [
  PrimerCard(
    id: 'slide',
    title: 'Swipe to slide',
    body: 'The sled only stops when something stops it: a rock, an igloo, the edge of the floe.',
    rows: ['S...', '....', '..#.', 'a..1'],
  ),
  PrimerCard(
    id: 'deliver',
    title: 'Pick up and deliver',
    body: 'Slide over a parcel to pick it up. Bump the igloo with the same flag to deliver it.',
    rows: ['....', 'S.a1', '....', '....'],
  ),
  PrimerCard(
    id: 'paws',
    title: 'Fewest slides',
    body: 'Deliver in the fewest slides for three pawprints. Undo and Start Again are free.',
    rows: ['S..#', '....', '.a..', '#..1'],
  ),
  PrimerCard(
    id: 'compass',
    title: 'Compass',
    body: 'Stuck? A compass charge shows the next best slide. Earn charges by finishing routes and on the Daily Dispatch.',
    rows: ['.#..', 'S..a', '....', '1...'],
  ),
  PrimerCard(
    id: 'snow',
    title: 'Snowdrifts',
    body: 'A snowdrift stops the sled on top of it.',
    rows: ['S.*.', '..a.', '....', '..1.'],
    route: 1,
  ),
  PrimerCard(
    id: 'thin',
    title: 'Thin ice',
    body: 'Thin ice cracks into water once the sled leaves it. Water stops you like a rock.',
    rows: ['S-..', '....', '..a.', '..1.'],
    route: 2,
  ),
  PrimerCard(
    id: 'block',
    title: 'Ice blocks',
    body: 'Bump a block to push it. Pushed into water, it sinks and leaves an ice bridge.',
    rows: ['So~a', '....', '....', '...1'],
    route: 3,
  ),
  PrimerCard(
    id: 'juno',
    title: 'Two sleds',
    body: 'Tap a sled to drive it. Each sled is a stop for the other.',
    rows: ['...T', 'S...', '.a..', '.1..'],
    route: 4,
  ),
];
