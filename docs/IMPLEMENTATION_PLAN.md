# Floe Post — Implementation Plan

Floe Post is built in plain Flutter (widgets + `CustomPainter` driven by
`Ticker`s); no Flame, because a slide puzzle has one moving object at a time.
Rules live in pure Dart (`lib/engine/`) and must match
`docs/prototype/floe_sim.py`. Floes are baked offline by the prototype into
`assets/levels/floes.json` (60 campaign floes + 366 Daily Dispatch floes), so the
device never generates levels; the Dart BFS solver is used for compass hints
and for the level-validity tests.

**Content:** 60 floes on 5 routes (8/12/13/13/14). Four twists (snow, thin
ice, ice blocks, a second sled) each get a route, and a short route 1 teaches
the basics; 60 floes keeps a 1–2 minute puzzle fresh without padding. The
count and shape differ from every sibling game.

**Shared API:** phase 01 wrote every shared file with its final API; see
[API.md](API.md). The engine, solver and level loader are already complete;
phase 02 proves them. `Progress` works in memory until phase 05 lands, so the
screen phases' widget tests pass against it.

## Phases

| # | Phase | Summary | Depends on |
|---|---|---|---|
| 01 | Setup and shell | project, Android template, font, theme, routing, settings, every shared file with its final API | — |
| 02 | Engine proof | tests that prove the (already written) engine, solver and loader match the prototype on every floe — **done**: 99 tests, no engine bug, `floe_sim.py trace` fixture | 01 |
| 03 | Art, sound and icon | `tool/` scripts → `assets/` sprites, backgrounds, SFX, launcher icon | 01 |
| 04 | The Floe (gameplay) | 2.5D board painter, swipe input, animations, HUD, pause, result, iced-in, compass | 01, 02 |
| 05 | Progress and retention logic | progress store, pawprints, fish, compass charges, Daily Dispatch, streak, pennants, stats, Kennel | 01, 02 |
| 06 | Station Door and Route Dial | splash and hub | 01 (codes against 02/05 APIs) |
| 07 | Side screens | Primer, Station Rules, Privacy, reset, Daily Dispatch, Trail Diary, Pennants, Kennel | 01, 02 (codes against the 05 API) |
| 08 | Integration, polish and tests | seams, motion pass, widget flow tests, web preview pass | all |

Waves: **01** (lead) → **02 + 03** → **04 + 05 + 06 + 07** → **08** (lead).

```mermaid
flowchart LR
  P01[01 Setup] --> P02[02 Engine]
  P01 --> P03[03 Art & sound]
  P02 --> P04[04 Floe screen]
  P02 --> P05[05 Progress]
  P01 --> P06[06 Splash & hub]
  P02 --> P07[07 Side screens]
  P03 --> P08[08 Integration]
  P04 --> P08
  P05 --> P08
  P06 --> P08
  P07 --> P08
```

## Code map (owner phase; others never edit unless listed)

| File | Owner | Notes |
|---|---|---|
| `pubspec.yaml`, `android/`, `web/`, `analysis_options.yaml` | 01 | 03 may add `flutter_launcher_icons` block + asset folders |
| `lib/main.dart`, `lib/app.dart` (routes + route args) | 01 | 08 may edit transitions |
| `lib/ui/tokens.dart`, `lib/ui/theme.dart` | 01 | |
| `lib/ui/widgets/*.dart` (buttons, icons, paper, toggle) | 01 | 04/06/07 may add new files here, never edit existing ones |
| `lib/ui/sprites.dart` (sprite loader) | 01 | |
| `lib/audio/sfx.dart` | 01 | |
| `lib/engine/floe.dart`, `lib/engine/solver.dart` | 01 (complete); 02 may fix bugs it proves |  |
| `lib/data/levels.dart` | 01 (complete); 02 may fix bugs | |
| `lib/data/routes.dart` (route names, tips, primer text) | 01 | |
| `lib/state/settings.dart` | 01 (complete) | |
| `lib/state/progress.dart`, `lib/state/daily.dart`, `lib/state/pennants.dart`, `lib/state/kennel_catalog.dart` | 05 (01 wrote API stubs) | |
| `lib/game/*.dart`, `lib/screens/floe_screen.dart` | 04 | |
| `lib/screens/splash_screen.dart`, `lib/screens/hub_screen.dart`, `lib/hub/*.dart` | 06 | |
| `lib/screens/{primer,settings,privacy,daily,diary,pennants,kennel}_screen.dart`, `lib/side/*.dart` | 07 | |
| `tool/**`, `assets/images/**`, `assets/audio/**`, `assets/icon/**` | 03 | |
| `assets/levels/floes.json`, `docs/prototype/**` | 01 (bake) | 02 may add a trace export to the prototype |
| `test/engine_*`, `test/levels_test.dart`, `test/fixtures/**` | 02 | |
| `test/progress_*` | 05 | |
| `test/widget_*` | 04/06/07 own their own file; 08 adds `test/flow_test.dart` | |

## Status

| Phase | Status | Notes |
|---|---|---|
| 01 | done | engine, solver, loader, settings, Sfx, Sprites, theme, widgets, routes and API stubs written; bake copied |
| 02 | pending | |
| 03 | done | 85 images + 18 WAVs from tool/ scripts (three.js + Pillow + numpy); 128 px/tile sprite convention; launcher icons generated; contact sheet at docs/art_contact_sheet.png |
| 04 | done | `lib/game/*` (FloeController, SlideAnimator, BoardGeometry, board painters + art fallbacks, BoardView, HUD/bar/pad/notes, Hold the Team, ResultCard) + floe_screen; solver via compute / post-frame on web (background check capped 12 000 on web); 11 tests in test/widget_floe_test.dart |
| 05 | done | Progress persisted to every fp.* key of GDD §7; fish/compass/streak/pennants/stats/Kennel; added routeFirstId/LastId, routeIndexOf, dailyLevelId, lastBuyPennants, clock; 20 tests in test/progress_test.dart |
| 06 | done | splash (slab bumps rock, tap skip, web precache, first run → primer) and Route Dial carousel (5 dials, 4 notch states, route trail, turning bezel, art parallax, painted art fallback, Daily Dispatch ribbon, toasts); 11 widget tests |
| 07 | done | primer + mini-floe, Station Rules, privacy, Clear the Rack, Daily Dispatch, Trail Diary, Pennants, Kennel; `lib/side/*`; 31 widget tests |
| 08 | pending | |
