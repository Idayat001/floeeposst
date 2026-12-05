# Phase 02 — Engine proof

- **Status:** done. No engine, solver, loader or Dispatch bug found: the Dart
  engine matches the prototype on all 3 323 traced swipes; no lib/ file changed.
  - `floe_sim.py trace OUT.json [FLOES.json]` (appended) writes
    `test/fixtures/traces.json` (seed 20260204): 46 floes = the 7 lessons, the
    8 Primer cards (rows read from `lib/data/routes.dart`) and 31 daily floes
    (day `12k + k mod 4`, all four dial sets); per floe a 30-swipe random
    run, half the optimal line + random swipes, the optimal line, and 4 more
    random runs on two-sled floes. Generated campaign floes are deliberately
    not traced (they change on a re-bake). Each step also records
    steps/delivered/pushed/path/won.
  - Tests: `engine_test.dart` 39, `trace_test.dart` 47, `levels_test.dart` 13
    (written for any re-bake: checks 60 floes on 8/12/13/13/14, lesson titles
    and pars, finale titles from `routeInfos`, non-dropping par, 5×5..7×9,
    two sleds only on route 5, unique titles).
  - `levels_test.dart` takes ~11 s of test time (~35 s with compile).
  - Note: the prototype's `solve()` returns "no answer" if the state cap is
    passed on the same step a win is found; Dart returns the win. Irrelevant
    to baked floes (all solve well under both caps).
- **Depends on:** 01
- **Can run in parallel with:** 03

## What
Prove the already-written engine (`lib/engine/floe.dart`), solver
(`lib/engine/solver.dart`) and loader (`lib/data/levels.dart`) match the
prototype exactly, and fix any bug found (in those files).

## Scope
1. Add a `trace` command to `docs/prototype/floe_sim.py` that writes
   `test/fixtures/traces.json`: for ~40 floes (all lessons, every route, 10
   daily) a seeded random sequence of 30 swipes (both sleds where present),
   recording after each swipe: refused or not, and the state as
   `{sleds, carried, parcels(sorted cells), broke, filled, blocks}`.
   Use a fixed seed; commit the fixture.
2. `test/engine_test.dart`: unit tests per rule in GDD §2 (each tile, the
   refusal rule, pickup on a stop cell, thin ice cracking only on leaving,
   blocks: stop before parcel/sled/igloo, onto snow, sink into water and
   cracked thin ice making ice, a failed push refused when the sled didn't
   move; two sleds stopping each other; delivery only to the matching igloo;
   events and `step` values for one slide of each kind).
3. `test/trace_test.dart`: replay every trace in Dart and compare state by
   state.
4. `test/levels_test.dart`: all 60 floes: `solve()` par == baked par, baked
   solution replays to a win in exactly par slides, lessons are the first
   floes of their routes with the right titles, par never drops inside a
   route, finales are the last floe of each route, every floe ≤ 7×9; all 366
   daily floes replay their baked solution to a win at par; solver on 30
   daily floes equals par; `Dispatch.poolIndex` never returns a route above
   `reachedRoute` and is deterministic.

## Out of scope
Widgets, progress, art. Don't change rules; if Dart and Python disagree, the
prototype is right (report it).

## Verify
`flutter test test/engine_test.dart test/trace_test.dart test/levels_test.dart`
passes; analyze clean. Report run time of levels_test.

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

