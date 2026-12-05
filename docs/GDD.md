# Floe Post — Game Design Document

## 1. Concept and loop

You run the mail sled for a little post station on the sea ice. Pip, a
husky, pulls a sled that **slides until something stops it**: a rock, an
igloo, a snowdrift, the edge of the floe, open water, an ice block, or (on the
last route) Juno's sled. Swipe to send the team sliding. Sliding over a
parcel picks it up. Bumping into an igloo delivers every parcel addressed to
it. Deliver all the mail in as few slides as you can.

Loop: open the **Route Dial** (hub) → pick a floe on the dial → read the ice,
plan the stops, slide → **All Mail Delivered** label with 1–3 **pawprints**
and **fish** → the floe's notch on the dial is inked → next floe. A new
**Daily Dispatch** floe waits each day.

Unique truth: *on ice you can't stop where you like, so every stop has to be
planned.*

Words: a level is a **floe**, a chapter is a **route**, stars are
**pawprints**, achievements are **pennants** (flown from the sled), the
currency is **fish**, hints are **compass** charges, the daily is the **Daily
Dispatch**, the shop is the **Kennel**, stats are the **Trail Diary**,
settings are **Station Rules**. Never "level", "star", "coin",
"achievement", "play", "settings".

Session: 30 s – 4 min per floe. **60 floes on 5 routes**, a daily floe from a
pool of 366, 18 pennants, a cosmetic Kennel.

## 2. Rules (exact; `lib/engine/floe.dart` must match `docs/prototype/floe_sim.py`)

### 2.1 The floe

A grid, 4×4 (primer only) / 5×5 at smallest, **7 columns × 9 rows** at
largest. Each cell is one of:

| Code | Tile | Behaviour |
|---|---|---|
| `.` | Ice | the sled slides over it |
| `#` | Rock | stops the sled before it |
| `*` | Snowdrift | the sled slides **onto** it and stops there |
| `~` | Open water | stops the sled before it (the team never goes in) |
| `-` | Thin ice | the sled slides over it; the moment the sled **leaves** it, it cracks into open water |
| `o` | Loose ice block | pushed by the sled (2.3) |
| `1` `2` `3` | Igloo | stops the sled; bumping one delivers its parcels |
| `a` `b` `c` | Parcel for igloo 1 / 2 / 3 | lies on ice; picked up when the sled enters its cell |
| `S` `T` | Pip's sled / Juno's sled | start cells (ice underneath) |

The **edge of the floe** stops the sled like a wall. Nothing ever falls in
the water; failure is never shown as danger.

### 2.2 A slide (step order, cell by cell)

Look at the next cell `n` in the swipe direction:

1. Off the floe, open water, rock, or the other sled → **stop**.
2. Igloo → **stop**, and deliver every parcel this sled carries for that
   igloo (parcels for other igloos stay on the sled).
3. Loose ice block → **push** it (2.3), then **stop**.
4. Otherwise **enter** `n`: if the cell just left was thin ice, it becomes
   open water; if `n` holds a parcel, pick it up; if `n` is a snowdrift,
   **stop** on it. Repeat.

Thin ice cracks **only** when the sled moves off it. A sled resting on thin
ice that pushes a block or delivers without moving leaves it whole.

A swipe that moves 0 cells, delivers nothing and pushes nothing is
**refused**: the sled jiggles sideways, sound `refuse`, and it is **not**
counted. Every other swipe counts as one **slide**.

### 2.3 Loose ice blocks (route 4+)

A pushed block slides in the same direction, cell by cell, until the cell
ahead is:
- off the floe, rock, igloo, another block, a sled or a parcel → it stops
  where it is;
- a snowdrift → it moves onto it and stops;
- open water (including cracked thin ice) → it sinks into it and that cell
  becomes **ice** for good (an ice bridge).

Blocks slide over thin ice without cracking it and may stop on it. A block
on snow can be pushed again like any other. If the block cannot move at all
and the sled did not move either, the swipe is **refused** (as above); if the
sled moved first, the slide counts and ends with a `bump`.

### 2.4 Two sleds (route 5)

Juno's sled appears. The next swipe moves the **selected** sled. Select by
tapping a sled (hit area ≥ 48 dp whatever the tile size) or its tag in the
bottom bar (**Pip** / **Juno**). The selected sled has a dashed ink ring
and a small ink chevron above it; each sled always carries a letter tag
(**P** / **J**) so they never rely on colour (Juno's coat is lighter too).
Each sled is a stopper for the other and carries its own parcels. Either
sled may deliver to any igloo.

### 2.5 Win, stuck, undo

- **Delivered:** no parcels left on the ice and none on any sled.
- **No way through:** after each slide the solver runs in the background
  (cap 60 000 states). If it proves the floe can't be finished from here,
  a calm note slides in above the bottom bar: "No way through from here —
  undo a slide or start the floe again." The Undo button gently pulses. If
  no swipe is possible at all, the same note shows. If the solver hits its
  cap, nothing is shown.
- **Undo** (free, unlimited): steps back one slide; the slide count drops by
  one. **Start Again** (free): back to the start, count 0.

### 2.6 Par, pawprints, fish, compass

- **Par** = fewest slides, proven by the BFS solver and baked into the data.
- **Pawprints:** 3 if slides ≤ par · 2 if slides ≤ par + 3 · 1 otherwise.
- **Fish:** first delivery `5 + 3×pawprints`; beating your best pawprints
  `3 per new pawprint`; any other replay `1`. Daily Dispatch
  `15 + 3×pawprints` (first delivery of the day only, then 0). Each pennant
  `+10`.
- **Compass** (hint): start with 2, hold at most 5. Gain +1 for each route
  finale delivered the first time and +1 for each day's first Daily Dispatch.
  Never sold. Using it: tap Compass → the solver runs from the **current**
  state:
  - solved → one charge is used; the sled to move is auto-selected (route 5)
    and glows aurora; a dotted aurora arrow outlined in ink points the way
    until the next swipe; any queued swipe is cleared.
  - unsolvable → no charge used; the "No way through" note shows.
  - too big → no charge used; "The ice is too tangled to read — try a slide
    or two first."
  - 0 charges → "No compass charges. Finish a route or a Daily Dispatch to
    earn one."
  The solver runs in an isolate (`compute`) on Android; on the web it runs
  after one frame with a "Reading the ice…" label.

## 3. Routes and floes — 60 floes

60 floes on 5 routes of **8 / 12 / 13 / 13 / 14** suits a slide puzzle whose
floes take a minute or two: a short opening route teaches the basics, then
four twists each get a full route to combine with what came before. Sibling
games use 40, 42, 44, 48, 50, 52, 54, 56, 64, 70 and 75 levels and none uses
this route shape.

| # | Route | Floes | New idea | Finale |
|---|---|---|---|---|
| 1 | Harbour Floe | 1–8 | slide, pick up, bump to deliver, rocks | 8 · The Long Quay |
| 2 | Drift Shore | 9–20 | snowdrifts stop you on them | 20 · Blizzard Post |
| 3 | Crackle Bay | 21–33 | thin ice turns to water behind you | 33 · The Crackling Mile |
| 4 | Bergwater Sound | 34–46 | push ice blocks; they fill water | 46 · Bergwater Crossing |
| 5 | Aurora Run | 47–60 | a second sled, Juno | 60 · The Aurora Run |

Sizes, par per floe and state counts come from the shipped bake
(`assets/levels/floes.json`) and are listed in §3.1.

- The first floe(s) of each route are **hand-made lessons**: route 1 has
  three (First Delivery par 1, Round the Corner par 2, Rocks Make Stops
  par 3); routes 2–5 one each (Soft Snow 2, Thin Ice 3, Ice Bridge 2,
  Two Teams 3). A lesson shows its one-line tip (`lessonTips` in
  `lib/data/routes.dart`) and a ghost swipe arrow for its first slide.
- The rest are generated by `docs/prototype/floe_sim.py` with a fixed seed
  per route and **baked** (never generated on the device). Every generated
  floe: solvable; par inside the route band and never lower than the floe
  before it; at most 6 optimal solutions (40 for two sleds, where independent
  moves commute); and its optimal solution **uses the route's new idea**.
  The route's par band starts low (4–5) so there is no cliff after a lesson.
- Floe **n** opens when floe n−1 is delivered (floe 1 always open). A route
  is "reached" when its first floe is open.
- Every floe has a hand-written name (`NAMES` in the bake script).
- Bake steps: `python docs/prototype/floe_sim.py bake docs/prototype/levels.json [old.json]`,
  `python docs/prototype/floe_sim.py name docs/prototype/levels.json`, copy to
  `assets/levels/floes.json`.

### 3.1 Measured (shipped bake)

See `docs/prototype/BAKE_REPORT.md` (written after each bake): per floe size,
par, optimal-solution count and searched states. Solve time on the
development PC: < 0.1 s per floe for routes 1–4 and ≈ 1 s for two-sled floes.

## 4. Screens

All portrait. Layouts follow `docs/DESIGN_LANGUAGE.md`. Every layout must
survive 1.3× system text scale at 360×640.

### 4.1 Station Door (splash)
Chart paper ground. The logo lockup ("FLOE POST", condensed caps, ink) on the
upper third; under it a single 2.5D ice slab slides in from the left and
stops against a rock with a soft bump, the sled settling on it. 1.4 s, then
fade to the hub — or, on the very first launch (no `fp.primerSeen`), to the
Musher's Primer with `firstRun`. Tap skips.

### 4.2 The Route Dial (hub)
A **horizontal carousel of five route dials**, one page per route, like
cancellation dials on an ice chart.
- **Top bar (safe area):** fish and compass counters at left (glyph +
  numeral); at right three glyph buttons, 48 dp: Pennants (pennant),
  Trail Diary (book), Kennel (doghouse), and Station Rules (clipboard). Each
  has a Semantics label; long-press shows its name.
- **Centre (≈62% height):** the current route's **dial**: a large ring
  (diameter = min(width − 48, 0.62 × height)). Floe notches sit around the
  ring like clock positions, 8–14 per route, starting at 12 o'clock and going
  clockwise, each a ≥ 48 dp round marker with the floe number in stencil:
  - delivered: filled ink disc, number in paper, 1–3 tiny pawprints
    outside the ring;
  - next floe: survey-orange disc with a slow pulse (scale 1 ↔ 1.06, 1.8 s);
  - open but not delivered (replays): paper disc, ink ring;
  - closed: hatched disc, no number pulse; tap → toast "Deliver floe {n−1}
    first."
  Inside the ring: the route's 2.5D postcard art (`route_{n}.png`) clipped to
  a circle, the route name on an arc label along the inner top edge, and the
  route pawprint tally at the inner bottom ("21 / 36"). A route not reached
  shows the art greyed with hatching and "Opens after {previous finale}".
  Under the ring, the route's one-line idea from `routeInfos` (dropped
  automatically when the dial would get too small for 48 dp notches).
- **Under the dial:** page dots (5) with route numbers, ≥ 48 dp hit areas;
  swipe the carousel left/right. Opens on the route of the next floe.
- **Bottom ribbon (fixed):** the **Daily Dispatch** ribbon: date stamp glyph,
  "Daily Dispatch · 4 Dec", streak "Streak 3", and a survey-orange "Today's
  floe" button; after today's delivery it reads "Delivered today" with the
  pawprints. Before floe 3 is delivered the ribbon is hatched and reads
  "Opens after floe 3"; tapping it shows the same toast. The ribbon is two
  rows (title on top; streak and button below) so it survives 1.3× text at
  360 dp.
Why: a dial is how routes are read on a chart and lets each route feel like
its own place; no sibling uses a dial or a carousel.

### 4.3 The Floe (gameplay)
- **Background:** `sea.png` (routes 1–4) or `aurora.png` (route 5) with slow
  parallax swell bands and drifting brash-ice flecks.
- **HUD top (safe area):** back glyph (opens Hold the Team), title
  ("Floe {n} · {name}", or "Daily Dispatch · {date}"), counter
  "Slides {s} · Par {p}", and three small pawprints that grey out as slides
  pass par and par+3.
- **Board (centre):** the floe in **2.5D**: tilted back (rotateX −0.42 rad,
  perspective 0.0012), each tile an extruded slab (front face 18% of tile
  height) drawn back-to-front; rocks, igloos, blocks, sleds and parcels are
  pre-rendered 3D sprites standing on tiles with contact shadows (sprite
  camera elevation matches the board tilt, see DESIGN_LANGUAGE §7). Parcel
  colour + shape tag + numeral match the igloo's flag. Water is a dark
  animated ripple inset below the ice. Thin ice always shows crack lines and
  a fine hatch (never colour alone).
- **Carried mail:** parcels picked up stack on the sled (max 4 shown, then
  "+n").
- **Bottom bar (≥ 48 dp each):** Undo, Start Again, Compass ({c}); on route 5
  also the Pip / Juno tags. If **Arrow pad** is on in Station Rules, a 4-way
  pad sits between the board and the bar.
- **Input:** swipe anywhere on the board (≥ 24 dp drag, dominant axis);
  a touch that moves < 12 dp is a tap (selects a sled on route 5, hit-tested
  through the board transform). Arrow keys on web. One swipe may be queued
  while an animation plays; a queued swipe is dropped if the slide being
  animated wins the floe or the pause sheet opens.
- **Semantics:** the board has a label summarising the floe ("Pip at column
  2 row 5, carrying 1 parcel for igloo 1; 2 parcels left on the ice") updated
  after each slide.
- **Lesson floes:** a tip line under the HUD and a ghost arrow for the first
  slide. Before each route's lesson floe, the first time, the route's Primer
  card is pushed (`PrimerArgs(onlyCard: …)`); closing it returns to the floe.
- **Motion:** see DESIGN_LANGUAGE §6. Pausing or backgrounding mid-slide
  completes the slide instantly (the state is committed).

### 4.4 Hold the Team (pause)
A bottom sheet over the dimmed floe: title "Hold the Team", then Keep
Sliding (primary), Start Again, Musher's Primer, Station Rules (opened with
`RulesArgs(fromFloe: true)`, which hides Clear the Rack), and Back to the
Dial. Primer and Rules return to this sheet. Android back closes the sheet.
Leaving the app opens the sheet. The floe's move list lives only in memory;
if Android kills the process, the floe restarts (accepted).

### 4.5 All Mail Delivered (result)
A parcel label card with a perforated top slides up over the board (which
stays visible): title "All Mail Delivered", floe name, "Slides {s} · Par {p}",
1–3 pawprints pressed on one by one (180 ms apart, sound `paw`), "+{f} fish"
counted up, "New best!" when improved, then one line per pennant earned
("Pennant: {name}") and per compass charge gained ("+1 compass charge").
Buttons:
- campaign: **Next Floe** (primary), **Try for Fewer**, **Back to the Dial**;
- route finale (floes 8, 20, 33, 46): the card becomes a **Route Complete**
  postcard with the art of the route just finished: "Route Complete · {next route} is open",
  buttons **On to {next route}** (opens its first floe), **Back to the Dial**;
- floe 60: postcard "Every route delivered. Thank you, musher." with
  **Back to the Dial** and **Try for Fewer**;
- Daily Dispatch: "Daily Dispatch delivered", pawprints, fish (or "Already
  delivered today" with no fish on replays), streak line "Streak {n}",
  buttons **Back to the Dial** (primary) and **Try for Fewer**.
Android back = Back to the Dial.

### 4.6 Musher's Primer (how to play)
Pages of cards; each has a title, a body line and a live **4×4 mini-floe**
(layouts in `primerCards`, `lib/data/routes.dart`, all solver-checked). The
player swipes the mini-floe; delivering it shows "Delivered!" and a
Start Again link. **Next** (and **Got it** on the last card) is always
enabled; nobody is forced to solve. Core cards: slide, deliver, paws,
compass. Route cards (snow, thin, block, juno) appear after their route is
reached, and alone before that route's lesson (4.3).
- From Station Rules or the pause sheet: shows the core cards plus reached
  route cards; closing pops back.
- First run (from the splash): core cards only; Got it replaces it with the
  hub. Android back on first run also goes to the hub.

### 4.7 Station Rules (settings)
Toggles: Sound, Music, Vibration, Reduce Motion (also forced on when the OS
asks; the toggle then reads "On (system)"), Arrow pad. Rows: Musher's Primer,
Privacy Policy, and (not when opened from a floe) **Clear the Rack** — a
`dusk` button with the confirm dialog "Clear the rack? Every delivered floe,
pawprint, fish, pennant and Kennel item will be lost." **Keep my mail** /
**Clear everything**. After clearing, go to the hub (route 1).

### 4.8 Privacy Policy
In-app text from the skill's `templates/IN_APP_PRIVACY.template.md`
(game name Floe Post; saved data listed in §7; reset path "Station Rules →
Clear the Rack"), on chart paper.

### 4.9 Daily Dispatch
Opens after floe 3 is delivered (from the hub ribbon). Header "Daily
Dispatch · {weekday, d Month}", streak "Streak {n} · Best {m}", a 14-day
strip of date tiles (pawprints or blank), the floe's size and par, and
**Today's floe** (or "Delivered today" + **Try for Fewer**). One reward per
day.

### 4.10 Trail Diary (stats)
A ruled diary page, left-aligned rows: Floes delivered (n / 60), Pawprints
(n / 180) and per route, Slides made, Floes at par, Daily streak (current /
best), Fish earned, Compass charges used.

### 4.11 Pennants (achievements)
A string of 18 pennants hung in three rows; earned ones are coloured with
their glyph, unearned ones dashed outlines with their condition under them.

### 4.12 The Kennel (shop)
Pip with sled in a 2.5D turntable (8 pre-rendered angles, swipe to turn).
Three tabs: **Harness**, **Sled Paint**, **Mailbag**. 5 items each (names and
colours in `lib/state/kennel_catalog.dart`), **tint only**, fixed prices
0 / 40 / 80 / 120 / 200 fish. Tap an item: it previews on the turntable; if
owned, **Wear**; if not, **Buy for {n} fish** → confirm sheet "Buy {item}
for {n} fish?" **Not now** / **Buy**; if short, the button reads "Not enough
fish yet" (disabled). A bought item is worn at once. Juno wears the same harness, paint and bag. No random
items, no real money.

## 5. Screen flow

```mermaid
flowchart TD
  Splash[Station Door] -->|first run| PrimerFirst[Musher's Primer firstRun]
  PrimerFirst -->|Got it / back| Hub
  Splash --> Hub[Route Dial]
  Hub -->|notch| Floe[The Floe]
  Hub -->|ribbon| Daily[Daily Dispatch]
  Daily -->|Today's floe| Floe
  Hub --> Diary[Trail Diary]
  Hub --> Kennel[Kennel]
  Hub --> Pennants[Pennants]
  Hub --> Rules[Station Rules]
  Rules --> Primer[Musher's Primer]
  Rules --> Privacy[Privacy Policy]
  Rules --> Reset{Clear the Rack?}
  Reset -->|Clear everything| Hub
  Floe -->|first time on a lesson| RouteCard[Primer route card]
  RouteCard -->|close| Floe
  Floe --> Pause[Hold the Team]
  Pause -->|Keep Sliding / back| Floe
  Pause --> Primer
  Pause --> RulesF[Station Rules fromFloe]
  RulesF -->|back| Pause
  Pause -->|Back to the Dial| Hub
  Floe --> Result[All Mail Delivered]
  Result -->|Next Floe / On to route| Floe
  Result -->|Try for Fewer| Floe
  Result -->|Back to the Dial| Hub
  Primer -->|back| Caller[whoever opened it]
  Diary & Kennel & Pennants & Privacy & Daily -->|back| Previous[previous screen]
```
Android back: Floe → Hold the Team; Hold the Team → closes; result → Back to
the Dial; first-run primer → hub; every other screen → previous screen; hub →
exits the app.

## 6. Retention

### 6.1 Daily Dispatch
`dayIndex` = days from 2026-01-01 to today's local date. `slot = dayIndex mod
366`. Pool entry i was generated with route `i mod 4`'s dials. `reachedRoute`
= highest route whose first floe is open, capped at 3 (route 5 floes never
appear). If `slot mod 4 > reachedRoute`, use `slot − (slot mod 4) +
reachedRoute`. So the same date and the same progress give the same floe on
every device. Daily ids are `10000 + slot`; the HUD reads "Daily Dispatch ·
{d Mon}". Streak: +1 if yesterday was delivered, else 1; missed days just
reset it. `fp.daily` keeps the last 60 days.

### 6.2 Pennants (18, +10 fish each)
Route pawprint counts use each floe's best only; Daily Dispatch pawprints
never count.

| id | Name | Condition |
|---|---|---|
| first_delivery | First Delivery | deliver floe 1 |
| route_1 … route_5 | Harbour Hand, Snowshoe, Crackle Proof, Bridge Builder, Aurora Musher | deliver that route's finale |
| par_first | Par Excellence | 3 pawprints on any floe |
| paws_60 | Paw Collector | 60 route pawprints |
| two_paw_all | Steady Sled | best of ≥ 2 pawprints on all 60 floes |
| paws_180 | Postmaster | all 180 pawprints |
| daily_first | First Dispatch | deliver a Daily Dispatch |
| streak_7 / streak_30 | Week of Mail / Month of Mail | daily streak of 7 / 30 |
| steady_paws | Steady Paws | deliver a floe of par ≥ 8 at par with no Undo and no Start Again in that run |
| reader_of_ice | Reader of Ice | 10 different floes delivered at par in runs that used no compass |
| bridgewright | Bridgewright | 10 blocks sunk, counted only on delivered runs |
| long_haul | Long Haul | 1 000 slides counted on delivered visits (undone slides included; a floe left undelivered adds none) |
| kennel_proud | Kennel Proud | buy 5 Kennel items |

### 6.3 Others
The Trail Diary, the Kennel, and a dial that fills visibly. No timers,
energy or lives.

## 7. Saved data (`shared_preferences`, key prefix `fp.`)

| Key | Type | Meaning | Reset by Clear the Rack |
|---|---|---|---|
| `fp.best` | JSON map floeId→{paws, slides} | best result per campaign floe | yes |
| `fp.fish` | int | fish balance | yes |
| `fp.compass` | int | compass charges (start 2, max 5) | yes |
| `fp.daily` | JSON map date→paws (last 60 days) | Daily Dispatch results | yes |
| `fp.streak` / `fp.streakBest` | int | daily streak | yes |
| `fp.pennants` | string list | earned pennant ids | yes |
| `fp.stats` | JSON {slides, parNoCompassIds:[], sunk, fishTotal, compassUsed, purchases} | Trail Diary and pennants | yes |
| `fp.kennel` | JSON {owned:[], worn:{harness, paint, bag}} | cosmetics | yes |
| `fp.primerSeen` | string list | primer card ids seen | yes |
| `fp.sound` `fp.music` `fp.vibrate` `fp.reduceMotion` `fp.arrowPad` | bool | settings | **no** |

In memory only (per visit): the floe's state stack, slide count, selected
sled, compass arrow, used-compass / used-undo flags, blocks sunk this run.
`stats.slides` is added to on every counted slide (even if later undone).

## 8. Copy sheet

| Where | String |
|---|---|
| Splash | FLOE POST |
| Hub top | {fish} · {compass} (with glyphs) · Pennants · Trail Diary · Kennel · Station Rules (Semantics/long-press names) |
| Hub dial | route names: Harbour Floe · Drift Shore · Crackle Bay · Bergwater Sound · Aurora Run |
| Hub dial | {n} / {max} (pawprint tally) · Opens after {previous finale} · Deliver floe {n} first. |
| Hub ribbon | Daily Dispatch · {d Mon} · Streak {n} · Today's floe · Delivered today · Opens after floe 3 |
| Floe HUD | Floe {n} · {name} · Daily Dispatch · {d Mon} · Slides {s} · Par {p} |
| Floe bar | Undo · Start Again · Compass ({c}) · Pip · Juno |
| Floe tips | the 7 `lessonTips` in `lib/data/routes.dart` |
| Floe notes | No way through from here — undo a slide or start the floe again. |
| Compass | Reading the ice… · The ice is too tangled to read — try a slide or two first. · No compass charges. Finish a route or a Daily Dispatch to earn one. |
| Pause | Hold the Team · Keep Sliding · Start Again · Musher's Primer · Station Rules · Back to the Dial |
| Result | All Mail Delivered · Slides {s} · Par {p} · New best! · +{f} fish · Pennant: {name} · +1 compass charge |
| Result | Next Floe · Try for Fewer · Back to the Dial |
| Result finale | Route Complete · {next route} is open · On to {next route} |
| Result floe 60 | Every route delivered. Thank you, musher. |
| Result daily | Daily Dispatch delivered · Already delivered today · Streak {n} |
| Primer | Musher's Primer · the 8 `primerCards` · Delivered! · Start Again · Next · Got it |
| Rules | Station Rules · Sound · Music · Vibration · Reduce Motion · On (system) · Arrow pad · Musher's Primer · Privacy Policy · Clear the Rack |
| Reset | Clear the rack? Every delivered floe, pawprint, fish, pennant and Kennel item will be lost. · Keep my mail · Clear everything |
| Daily | Daily Dispatch · {weekday, d Month} · Streak {n} · Best {m} · Par {p} · Today's floe · Delivered today · Try for Fewer |
| Diary | Trail Diary · Floes delivered · Pawprints · Slides made · Floes at par · Daily streak · Fish earned · Compass charges used |
| Pennants | Pennants · the 18 names and conditions in `lib/state/pennants.dart` |
| Kennel | Kennel · Harness · Sled Paint · Mailbag · the 15 item names in `lib/state/kennel_catalog.dart` · Wear · Wearing · Buy for {n} fish · Not enough fish yet · Buy {item} for {n} fish? · Not now · Buy |

## Build notes (decisions made while building)

- **Daily Dispatch screen:** the title is "Daily Dispatch"; the full date
  ("Friday, 4 December") is a heading under it, so it fits 360 dp.
- **Pennants screen:** names and conditions are listed under each string of
  six, not under each flag (six flags across 360 dp leave no room for text).
- **Musher's Primer:** Next / Got it only; no previous-card button (every
  card can be reopened from Station Rules → Musher's Primer).
- **Floe HUD:** the P·Pip / J·Juno tags appear only on two-sled floes. On a
  keyboard (web), the arrow keys slide, Tab switches sled, Esc holds the team.
- **"No way through" check:** runs after each slide with a 60 000-state cap
  (12 000 on the web so two-sled floes don't stall the page); hitting the cap
  shows nothing (§2.5). The compass always uses the full 60 000.
- **Hub:** works out the reached route and route tallies from the save;
  closed-notch and locked-ribbon notes use a chart-style toast.
- **Splash:** first run = no Primer card seen yet.