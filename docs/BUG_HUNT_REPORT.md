# Bug Hunt Report — Floe Post — 2026-12-04

## Summary
Healthy. `flutter analyze` is clean and all 174 tests pass (engine rules,
prototype trace replay, every campaign and daily floe solved at par,
progress and saving, hub, floe, side screens and the end-to-end flow).
Two bugs were found and fixed: board sprites drawn at half size, and the wind bed playing in the background.

## Fixed
| Issue | Severity | Location | Fix |
|---|---|---|---|
| Board sprites drawn at half size: the art is rendered at 128 px per tile (256 px sprites span 2 tiles), the painter drew them about 1 tile wide | medium | `lib/game/board_art.dart` | `BoardArt.spriteTiles = 2.0`; rocks, igloos, blocks, snow and sleds drawn at 2 tiles, parcels at 1 |
| The looping wind bed kept playing after the app went to the background | high | `lib/audio/sfx.dart` | `AppLifecycleListener` pauses the bed on hide and resumes it on show |
| Web tab title, manifest name and description were the Flutter defaults (`floe_post`, "A new Flutter project.") | low | `web/index.html`, `web/manifest.json` | "Floe Post", a one-line description, sea colour `#14304A` |

## Open / needs a decision
| Issue | Why not fixed | Suggested fix |
|---|---|---|
| None | — | — |

## Audit
| Area | Result |
|---|---|
| Every asset and font referenced exists and is declared; Asap Condensed renders | pass (75 sprites, 18 sounds, 5 route arts, 2 backgrounds, logo) |
| No unused dependencies, nothing fetched at runtime | pass |
| `debugShowCheckedModeBanner: false` | pass |
| Every GDD screen exists and is reachable; back never traps or stacks duplicates | pass (flow test + browser) |
| Theme-native copy, no generic Play/Settings | pass |
| Every floe winnable, par baked by the solver | pass (`levels_test`) |
| Delivery fires once; no double navigation | pass (`widget_floe_test`) |
| Leaving the app opens Hold the Team and finishes the current animation | pass (`floe_screen.dart` lifecycle) |
| Pawprints, fish, compass, pennants, streak, Daily Dispatch per GDD | pass (`progress_test`) |
| Progress survives a reload; Clear the Rack clears after a confirm | pass (flow test, side test, browser reload) |
| Sound, music, vibration, reduce motion, arrow pad persist | pass (`widget_side_test`) |
| No overflow at 360×640 (1.0× and 1.3× text) and 430×930 | pass |
| Tap targets ≥ 48 dp, Semantics labels, colour never alone | pass |
| Controllers, tickers and listeners disposed; animated layers in RepaintBoundary | pass |
| Plan statuses match reality | pass |
| Name and content | "Floe Post" not found on Google Play or the web; original rules, art and levels |

## Verification
- flutter analyze: no issues
- flutter test: 174 passing
- Manual checks (web release build, browser pane at 390×844, 360×640 and
  430×930): Station Door splash, Musher's Primer (first run, solved a card),
  Route Dial hub on routes 1 and 5, floe 1 delivered with result card,
  floe 47 two-sled board with Primer card and compass hint, today's Daily
  Dispatch floe, Kennel purchase and wear, Pennants, Trail Diary, Station
  Rules, progress after reload.
- No Android device or emulator was connected, so the system back gesture,
  sound, vibration and orientation lock on a phone are still to check.
