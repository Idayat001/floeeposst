# Phase 05 — Progress and retention logic

- **Status:** done. `flutter test test/progress_test.dart` 20/20, analyze clean.
  Notes: route bounds come from LevelRepo when loaded, else 8/12/13/13/14.
  Added API: `Progress.routeSizes`, `dailyKeepDays`, `k*` key constants +
  `savedKeys`, `routeCount`, `routeFirstId(r)`, `routeLastId(r)`,
  `routeIndexOf(id)`, `dailyLevelId(date)`, `lastBuyPennants`, `clock`
  (@visibleForTesting); `Dispatch.dateOnly/addDays/previousDay/parseKey/runEndingOn`;
  `PennantFacts`, `pennantMet`, `newPennants`, `pennantCampaignFloes`.
  Decisions: `DeliveryReward.fish` excludes pennant fish (+10 each paid on
  top); `compassGained` is the charge actually added (0 at cap); `streak`
  reads 0 once a day is missed (last delivery not today/yesterday); Long Haul
  adds `max(slidesCounted, slides)`; Reader of Ice / "Floes at par" count
  campaign floes only; `cleanRuns` = deliveries with no Undo/Start Again and
  no compass (saved in `fp.stats`); `buy` does not auto-wear; daily replays
  keep the day's best pawprints.
- **Depends on:** 01, 02
- **Can run in parallel with:** 04, 06, 07

## What
All saved state and rules for pawprints, fish, compass charges, unlocks,
Daily Dispatch, streaks, pennants, stats and the Kennel (GDD §2.6, §6, §7).
No widgets.

## Scope
1. `lib/state/progress.dart`: implement every member of the stubbed API with
   `shared_preferences` keys of GDD §7 (keep names; `load()` must also work
   with `SharedPreferences.setMockInitialValues` in tests). Fish formulas,
   compass (start 2, max 5, +1 first delivery of each route finale, +1 first
   Daily Dispatch of a day), `reachedRoute` (highest route whose first floe
   is open), `routePaws`, daily results (keep last 60 days), streak, stats
   (`slides` += `slidesCounted`, distinct par-no-compass floe ids, sunk,
   fishTotal, compassUsed, purchases), Kennel own/wear/buy (defaults owned and
   worn), primer seen, `resetAll()` (keeps settings). `DeliveryReward` fills
   every field (pennants earned, compass gained, routeCompleted/routeOpened).
2. `lib/state/daily.dart`: keep `poolIndex`; add streak helpers if useful.
3. `lib/state/pennants.dart`: add evaluation of all 18 (conditions in GDD
   §6.2); each pays +10 fish once; evaluated after deliveries and purchases.
4. `lib/state/kennel_catalog.dart`: keep as is unless a bug.
5. `test/progress_test.dart`: pawprint thresholds, fish formulas (first,
   improve, replay, daily once per day), unlock order, compass cap and
   gains, daily index determinism and route fallback, streak across days and
   a gap, reset keeps settings, each pennant awarded exactly once, Kennel
   buy/wear and insufficient fish, persistence round trip.

## Out of scope
Any screen.

## Verify
`flutter test test/progress_test.dart`; analyze clean.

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

