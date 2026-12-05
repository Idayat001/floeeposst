# Phase 04 — The Floe (gameplay)

- **Status:** done. FloeController commits each slide at once (state stack,
  undo, queue, compass, stuck check, `recordDelivery`); SlideAnimator replays
  it (DESIGN_LANGUAGE §6 timings, reduce-motion 80 ms path, `finishNow` on
  pause/background/undo). Board = tile plane in one perspective Transform
  (slabs, water, thin ice, bridges; repaints only when a crack/bridge lands)
  + water ripple + guide arrows + standing pieces drawn upright in screen
  space at projected tile points (sprites with 72 % base, Kennel `srcIn`
  tints; drawn shape fallbacks). Decisions: Route Complete postcard uses the
  completed route's art; the web background "no way through" check uses a
  12 000-state cap (compass keeps 60 000) so two-sled slides don't freeze
  the page; `SledTag` P/J letters appear only on two-sled floes; Tab cycles
  sleds and Esc opens Hold the Team on the web; slides made on an abandoned
  visit are never reported (Progress API has only `recordDelivery`).
  11 tests in `test/widget_floe_test.dart`.
- **Depends on:** 01, 02
- **Can run in parallel with:** 05, 06, 07

## What
The gameplay screen of GDD §2.4–2.6 and §4.3–4.5 in 2.5D.

## Scope
1. `lib/game/floe_controller.dart` (ChangeNotifier): level (campaign or daily
   via `Dispatch.poolIndex` + `LevelRepo.dailyPool`), state stack (undo),
   slide count, `slidesCounted`, selected sled, one queued swipe (dropped on
   win/pause), used-compass and used-undo flags, blocks sunk, background
   "no way through" check after each slide (solver; `compute` on Android, a
   post-frame call on web; cap 60 000; only `unsolvable` shows the note, also
   when `!hasAnyMove`), compass flow exactly per GDD §2.6 (auto-select sled,
   aurora arrow until next swipe, no charge on unsolvable/tooBig/0), and on
   win `Progress.instance.recordDelivery(DeliveryReport(...))`.
2. `lib/game/board_painter.dart` + `lib/game/board_view.dart`: tilted board
   (Transform with perspective 0.0012 and rotateX −0.42), extruded slab
   tiles drawn back to front, water ripple, thin ice with crack lines +
   hatch, snow mounds, sprites with contact shadows (`Sprites.get`), Kennel
   tints on masks (`BlendMode.srcIn`) from `Progress.instance.worn(slot)`,
   parcels stacked on the sled, P/J letter tags on sleds, selected-sled
   dashed ink ring + chevron, aurora hint arrow outlined in ink. Shape
   fallbacks when a sprite is null. Board Semantics summary (GDD §4.3).
   Tap hit-testing through the transform (map the touch back to a cell;
   sled hit area ≥ 48 dp).
3. `lib/game/slide_animator.dart`: plays a `SlideResult` with speeds/curves
   of DESIGN_LANGUAGE §6, events at their `step`, sounds and haptics;
   reduce-motion path; completes instantly on pause/background.
4. `lib/screens/floe_screen.dart`: HUD, lesson tip + ghost arrow, bottom bar,
   optional arrow pad (`Settings.arrowPad`), swipe + arrow keys, notes, Hold
   the Team sheet (Android back + app lifecycle), result card variants
   (campaign, finale postcard with `route_{n}.png`, floe 60, daily) with
   pawprint presses and fish count-up, and the first-time route Primer card
   push before a lesson floe (`PrimerArgs(onlyCard: …)`,
   `Progress.markPrimerSeen`). Rules from the pause sheet use
   `RulesArgs(fromFloe: true)`. Background art from
   `assets/images/bg/sea.png` / `aurora.png` (route 5), with a painted
   fallback colour.
5. `test/widget_floe_test.dart` (Sfx.disabled, Sprites.enabled = false,
   reduce motion on): floe 1 swipe right wins and shows the result; undo
   restores; refused swipe doesn't count; arrow pad works; pause sheet opens
   on back.

## Out of scope
Progress internals (call the API), hub, side screens, assets.

## References
GDD §2, §4.3–4.5, §8; DESIGN_LANGUAGE §1, §3, §5, §6, §7; API.md.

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

