# Phase 07 — Side screens

- **Status:** done. Primer (live 4×4 mini-floes in `lib/side/mini_floe.dart`, arrow pad, Juno tags, onlyCard/firstRun), Station Rules (On (system), Clear the Rack hidden fromFloe), Privacy, Daily Dispatch (14-day strip), Trail Diary, Pennants (three strings + list with conditions), Kennel (turntable with sprite masks or painted fallback, tabs, buy sheet, wear). `test/widget_side_test.dart`: 31 tests. Decisions: Daily date shown as a heading under the "Daily Dispatch" title (fits 360 dp); pennant names and conditions are listed under each string (too narrow under the flags); buying an item wears it at once; the primer has no previous-card button (no copy for it), page dots show position.
- **Depends on:** 01, 02
- **Can run in parallel with:** 04, 05, 06

## What
Musher's Primer, Station Rules, Privacy Policy, Clear the Rack, Daily
Dispatch, Trail Diary, Pennants and Kennel (GDD §4.6–4.12).

## Scope
1. `primer_screen.dart` + `lib/side/mini_floe.dart`: cards per GDD §4.6 from
   `primerCards`, live 4×4 mini-floe (engine `slide`, simple tilted painter
   with shape fallbacks, swipe + arrow pad when enabled), "Delivered!" +
   Start Again, Next / Got it, `onlyCard`, `firstRun` (replace with hub),
   marks cards seen.
2. `settings_screen.dart` (Station Rules): toggles bound to `Settings`
   (Reduce Motion shows "On (system)" when the OS forces it), Arrow pad,
   rows to Primer and Privacy, Clear the Rack (hidden when
   `args.fromFloe`) with `showPaperConfirm` → `Progress.resetAll()` →
   `pushNamedAndRemoveUntil(Routes.hub)`.
3. `privacy_screen.dart`: text from
   `the game-make templates folder: IN_APP_PRIVACY.template.md`
   (game name Floe Post; saved data: delivered floes with best slides and
   pawprints, fish, compass charges, Daily Dispatch results and streak,
   pennants, Kennel items, primer cards seen, and settings; reset path
   "Station Rules → Clear the Rack"). No names, emails, URLs.
4. `daily_screen.dart`, `diary_screen.dart`, `pennants_screen.dart`,
   `kennel_screen.dart` per GDD (Kennel: turntable from `pip_turntable_*`
   with tinted masks and a painted fallback, swipe to turn, tabs, buy
   confirm sheet with `PaperSheet`, wear).
5. `test/widget_side_test.dart`: every primer card's mini-floe is solvable
   (engine `solve`); settings toggles persist; reset dialog clears and Clear
   the Rack is hidden with `fromFloe`; each screen renders at 360×640.

## Out of scope
Progress internals (use the API), floe screen, hub.

## Verify
Widget tests pass; analyze clean.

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

