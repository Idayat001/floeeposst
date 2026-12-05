# Phase 01 — Setup and shell

- **Status:** done
- **Depends on:** none
- **Can run in parallel with:** none

## What (done)
Project (`com.floepost.posstore`, Dart package `floe_post`), Android matched to
the template, Asap Condensed bundled, theme and tokens, routing with arg
classes, Settings, Sfx, Sprites, complete engine + solver + level loader,
API stubs for Progress/Dispatch/pennants/Kennel, placeholder screens, bake
copied to `assets/levels/floes.json`. See docs/API.md.

## Verify
`flutter analyze` clean; `flutter test test/smoke_test.dart` passes.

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

