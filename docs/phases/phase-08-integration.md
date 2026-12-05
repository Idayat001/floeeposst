# Phase 08 — Integration, polish and tests

- **Status:** pending
- **Depends on:** all
- **Can run in parallel with:** none

## What
Make the phases fit, polish, prove it.

## Scope
1. Read the whole codebase; fix seams (routes, args, Progress calls, names).
2. Motion and reduce-motion pass; transitions in `app.dart`.
3. `test/flow_test.dart`: splash → primer (first run) → hub → floe 1 → win →
   result → next floe, with reduce motion on, `Sfx.disabled`,
   `Sprites.enabled = false`.
4. Web build, play in the browser at 390×844 and 360×640; fix overflows,
   contrast, dead buttons; critique against the craft floor and bans.
5. Write `docs/prototype/BAKE_REPORT.md` from the shipped bake.

## Verify
`flutter analyze` clean, `flutter test` all green, played by hand.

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

