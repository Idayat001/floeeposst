# Floe Post

A husky mail sled slides across the sea ice until something stops it: plan
every stop, pick up the parcels and bump each igloo to deliver its mail.

- Package: `com.floepost.posstore` · Dart package: `floe_post`
- Flutter 3.47.9 (stable)
- 60 floes on 5 routes (8/12/13/13/14), a Daily Dispatch, 18 pennants, a Kennel.
- Name check: no game or app called "Floe Post" found on Google Play or the web (Dec 2026).

## Design pillars
1. **Every stop is planned.** Ice decides where you stop; reading it is the game.
2. **One new idea per route**, taught by a hand-made lesson floe.
3. **Proven floes.** Every floe is solved exactly; par is the true minimum.
4. **Calm and kind.** No timers, free undo, no fail screens, nothing scary.

## Docs
- [GDD.md](GDD.md) — rules, routes, screens, retention, saved data, copy sheet
- [API.md](API.md) — the shared Dart API every phase codes against
- [DESIGN_LANGUAGE.md](DESIGN_LANGUAGE.md) — the ice-chart visual world
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) and [phases/](phases/) — build plan and status
- [COMPLIANCE.md](COMPLIANCE.md) — the 14 Play questions, with audit evidence
- [BUG_HUNT_REPORT.md](BUG_HUNT_REPORT.md) — launch bug hunt and fixes
- [PRIVACY_POLICY.md](PRIVACY_POLICY.md) and [TERMS_OF_SERVICE.md](TERMS_OF_SERVICE.md) — website texts
- [CI.md](CI.md) — keystore, GitHub Secrets and the signed build workflow
- [art_contact_sheet.png](art_contact_sheet.png) — every generated image at a glance
- [prototype/floe_sim.py](prototype/floe_sim.py) — rules, solver and level bake (source of truth)
- [../PRODUCT.md](../PRODUCT.md) — product brief

## Code map
- `lib/engine/` — pure Dart rules and solver
- `lib/data/` — level loader, route text
- `lib/state/` — settings, progress, daily, pennants, Kennel catalogue
- `lib/game/`, `lib/screens/floe_screen.dart` — gameplay
- `lib/screens/`, `lib/hub/`, `lib/side/` — other screens
- `tool/` — art, sound, icon and store-art generators; `assets/` — their output
- `test/` — 174 tests: engine, trace replay, every floe, progress, screens, flow
- `.github/workflows/android-release.yml`, `scripts/` — signed CI build
