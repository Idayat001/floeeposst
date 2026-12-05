# Floe Post — shared Dart API (written by phase 01)

Read the files themselves for full doc comments. Never rename anything here;
replace bodies only in the phase that owns the file (see the code map in
IMPLEMENTATION_PLAN.md).

## Engine (`lib/engine/`, pure Dart, complete)
- `enum Dir { up, down, left, right }` with `dx`, `dy`, `letter`, `Dir.fromLetter`.
- `enum Tile { ice, rock, snow, water, thinIce, igloo, offFloe }`.
- `FloeLevel` — `id, title, route (0..4), rows, par, tutorial, finale, solution, w, h, base, parcels, blocks, sleds, sledCount, parcelCount, iglooCount, iglooAt(cell), solutionMoves()`; `FloeLevel.parse(...)`.
- `FloeState` — `FloeState.start(level)`, `sleds, carried, parcels, broke, filled, blocks, carriedBy(sled, igloo), carriedTotal(sled), isWon, tileAt(cell), tileXY(x, y), key`. Cells are `y * w + x`.
- `SlideResult? slide(FloeState s, int sled, Dir d)` — null = refused. `SlideResult`: `before, state, sled, dir, path (cells, start first), events, steps, delivered, pushed, sank`.
- `SlideEvent { kind, step, cell, toCell, igloo, count }`, kinds `pickup, crack, snowStop, bump (cell -1 = floe edge), deliver, push, sink`. `step` = cells moved when it happened (animate events when the sled reaches that step).
- `bool hasAnyMove(FloeState s)`.
- `SolveResult solve(FloeState start, {int stateLimit = 60000})` → `status` (`SolveStatus.solved / unsolvable / tooBig`), `moves`, `par`, `firstMove`, `isSolved`.
- `FloeState? replay(FloeLevel, List<(int, Dir)>)`.

## Data (`lib/data/`)
- `LevelRepo.load()` (async, from assets) / `LevelRepo.fromJson(text)` (tests) / `LevelRepo.instance`.
  `routes` (`RouteData{index, levels, info, name, firstId, lastId}`), `all`, `count`, `byId(id)`, `next(id)`, `routeOf(id)`, `dailyPool` (366, id = `LevelRepo.dailyIdBase + i`, route = i % 4).
- `routes.dart`: `routeInfos` (`RouteInfo{name, idea, finaleTitle}`), `lessonTips` (title → tip), `primerCards` (`PrimerCard{id, title, body, rows, route}`).

## State (`lib/state/`)
- `Settings.instance` (ChangeNotifier): `sound, music, vibrate, reduceMotion, arrowPad` (get/set, persisted), `load()`, `Settings.reduceMotionOf(context)`.
- `Progress.instance` (ChangeNotifier; phase 05 implements): `load()`, `stampsFor`→ **`pawsFor(slides, par)`** (static), `compassStart (2)`, `compassMax (5)`, `fish`, `compass`, `best(id) → FloeBest{paws, slides}?`, `isDelivered(id)`, `isUnlocked(id)`, `nextFloeId`, `reachedRoute`, `routePaws(route)`, `totalPaws`, `deliveredCount`, `dailyOpen`, `dailyResults`, `dailyDoneOn(date)`, `dailyPawsOn(date)`, `streak`, `streakBest`, `pennants`, `stats → ProgressStats`, `useCompass() → bool`, `recordDelivery(DeliveryReport) → DeliveryReward`, `owned`, `worn(slot)`, `owns(id)`, `buy(id) → bool`, `wear(id)`, `primerSeen(id)`, `markPrimerSeen(id)`, `resetAll()`.
- `DeliveryReport{levelId, slides, par, dailyDate, usedCompass, usedUndoOrRestart, bridges, slidesCounted}`; `DeliveryReward{paws, fish, newBest, firstTime, compassGained, pennants, routeCompleted, routeOpened}`.
- `Dispatch` (`daily.dart`): `dateKey(date)`, `dayIndex(date)`, `poolIndex(date, reachedRoute, poolSize)`.
- `pennants.dart`: `Pennant{id, name, condition}`, `pennantList` (18), `pennantFish (10)`, `pennantById(id)`.
- `kennel_catalog.dart`: `enum KennelSlot {harness, paint, bag}` (+ `.label`), `KennelItem{id, slot, name, price, color}`, `kennelItems` (15), `itemById`, `itemsFor(slot)`, `defaultItem(slot)`.

## App (`lib/app.dart`, `lib/main.dart`)
- `Routes`: `splash /, hub, floe (FloeArgs), daily, primer (PrimerArgs?), rules (RulesArgs?), privacy, diary, pennants, kennel`.
- `FloeArgs(levelId)` / `FloeArgs.daily(date)` (`levelId`, `dailyDate`, `isDaily`); `PrimerArgs{firstRun, onlyCard}`; `RulesArgs{fromFloe}`.
- `bootstrap()` loads Settings, Progress, LevelRepo, Sprites, Sfx.

## UI (`lib/ui/`)
- `tokens.dart`: colours `C.*` (incl. `C.igloo[i]`, `C.survey` graphics only, `C.surveyDeep` for fills/text), `IglooShape`/`iglooShapes`, spacing `S.*`, type `T.*`, motion `M.*`.
- `widgets/buttons.dart`: `PrimaryButton(label, onPressed, color, expand)`, `InkButton(label, onPressed, color, icon)`, `ChartToggle(label, value, onChanged)`.
- `widgets/paper.dart`: `PaperScaffold(title, child, trailing)`, `BackGlyphButton`, `PaperSheet(child, perforated)`, `showPaperConfirm(...) → Future<bool>`.
- `widgets/chart_icon.dart`: `ChartIcon(glyph, size, color, fill)`, `ChartGlyph.*`, `IglooTag(igloo)`, `IglooTagPainter.paintTag(canvas, rect, igloo)`.
- `sprites.dart`: `Sprites.enabled` (false in tests), `Sprites.load()`, `Sprites.get(name) → ui.Image?`, `Sprites.names`.
- `audio/sfx.dart`: `Sfx.disabled` (true in tests), `Sfx.play(SfxId.x)`, `Sfx.haptic(Haptic.x)`, `Sfx.startMusic()/stopMusic()`; ids `slide, bump, snow, crack, push, sink, pickup, deliver, refuse, paw, win, unlock, menu, buy, compass, pennant, select`.
