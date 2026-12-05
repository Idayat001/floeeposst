# Phase 06 — Station Door and Route Dial

- **Status:** done — splash (`lib/screens/splash_screen.dart`, painter
  `lib/hub/station_door.dart`) and Route Dial hub (`lib/screens/hub_screen.dart`,
  `lib/hub/route_dial.dart`, `dial_painters.dart`, `route_art.dart`,
  `hub_bars.dart`, `dispatch_ribbon.dart`; new shared helper
  `lib/ui/widgets/chart_paper.dart`: `paintHatch`, `HatchPainter`,
  `ChartPaperBackground`). 11 widget tests in `test/widget_hub_test.dart`.
  Notes: route reached / route pawprint tally are computed in the hub from
  `isUnlocked` / `best` (same meaning as `reachedRoute` / `routePaws`);
  the route idea line under the dial is dropped when the dial would get too
  small for 48 dp notches; first run = no `primerCards` id seen.
- **Depends on:** 01
- **Can run in parallel with:** 04, 05, 07

## What
Splash (GDD §4.1) and the Route Dial hub (§4.2).

## Scope
1. `lib/screens/splash_screen.dart`: logo (`assets/images/logo.png` with a
   text fallback), 2.5D slab slides in and bumps a rock, 1.4 s, tap to skip;
   on the web precache splash images first (short timeout). First run (no
   primer card seen): `pushReplacementNamed(Routes.primer, PrimerArgs(firstRun: true))`,
   else hub. Starts `Sfx.startMusic()`.
2. `lib/screens/hub_screen.dart` + `lib/hub/*.dart`: top bar (fish, compass
   counters; Pennants, Trail Diary, Kennel, Station Rules glyph buttons),
   horizontal `PageView` of five route dials (ring of notches per GDD §4.2
   with all four notch states, route art clipped to a circle from
   `assets/images/ui/route_{n}.png` with a painted fallback, arc route name,
   pawprint tally, not-reached state), page dots, opens on the next floe's
   route, Daily Dispatch ribbon (locked / open / delivered today). Tapping an
   open notch pushes `/floe` with `FloeArgs(id)`; ribbon pushes `/daily`.
   Rebuilds on `Progress` changes. Reduce motion: no pulse, no parallax.
   Must fit 360×640 with 1.3× text scale.
3. `test/widget_hub_test.dart`: renders; floe 1 open, floe 2 closed with
   toast; after a stubbed delivery floe 2 opens; ribbon locked before floe 3;
   top buttons navigate.

## Out of scope
Gameplay, side screens.

## References
GDD §4.1, §4.2, §5, §8; DESIGN_LANGUAGE §2–6; API.md.

## Verify
Widget test passes; analyze clean.

## Rules for every phase
Read docs/API.md first; never rename shared API; edit only files your phase
owns (code map in docs/IMPLEMENTATION_PLAN.md). Theme-native words only (GDD
§8 copy sheet). Colour never alone; tap targets ≥ 48 dp; Semantics labels.
No network, no new permissions, no new packages unless the phase says so.
`flutter analyze` must stay clean.

## On completion
Set Status to done with short notes, update this phase's row in
docs/IMPLEMENTATION_PLAN.md, and report the public API you added and any
decision that differs from the docs.

