# Floe Post — Design Language

**Visual world: the ice service chart.** Floe Post looks like the charts a
polar ice office pins up each morning: cool chart paper, navy survey ink,
pastel hatched ice zones, small stencilled numerals, and one survey-orange
marker that means "the thing that moves". The floe itself is the one place
that leaves the paper: a solid 2.5D slab of sea ice standing in dark water,
lit from the upper left.

Why: the game is about reading ice and planning stops. A chart is how people
really read ice, and its restraint keeps every screen calm. None of the sibling
games use this world (they use painted hillsides, harbour maps, night skies,
quilts, ledgers).

## 1. Palette (every colour has a job)

| Token | Hex | Job |
|---|---|---|
| `paper` | `#E9EFF0` | ground of hub, sheets, cards |
| `paperShade` | `#D3DEE1` | open-notch fill, pressed state, dividers |
| `ink` | `#1E2E3C` | all text on paper, icon strokes |
| `inkSoft` | `#4C6172` | secondary text on paper (contrast 5.6:1 on paper) |
| `sea` | `#14304A` | gameplay background (deep water) |
| `seaSwell` | `#1C3F5E` | swell bands, water tiles' light ripple |
| `iceTop` | `#F3F8FA` | ice tile top face |
| `iceSide` | `#A9C7D4` | ice slab front/side faces |
| `iceLine` | `#C8DCE4` | 1 px tile seams on the top face |
| `snow` | `#FFFFFF` | snowdrift top (with soft mound shading `#DCE6EC`) |
| `thinIce` | `#8FC1D4` | thin ice top (translucent, crack lines in `ink` 30%) |
| `rock` | `#5A5E66` | basalt rocks (rendered), shadow `#2E3238` |
| `survey` | `#E0662F` | **the one accent**, bright form: sleds and markers on the sea, next-floe notch (graphics only, never text) |
| `surveyDeep` | `#B24516` | the same accent, deep form: primary button fill, orange text on paper (4.8:1) |
| `surveyInk` | `#FFF6EF` | text on `surveyDeep` (5.2:1) |
| `moss` | `#5F7F35` | igloo 1 flag + parcel 1 tag — always with **circle** + "1" |
| `plum` | `#7A4877` | igloo 2 flag + parcel 2 tag — always with **triangle** + "2" |
| `ochre` | `#B98A1F` | igloo 3 flag + parcel 3 tag — always with **square** + "3" |
| `lichen` | `#2F6B4B` | success text ("Delivered today", new best) — 5.4:1 on paper |
| `dusk` | `#665670` | gentle warnings (no way through, reset button; paper text on it 5.8:1). Never red. |
| `aurora` | `#6FD3C1` | compass hint glow and arrow only; the arrow is always outlined 2 dp in `ink` (aurora alone is 1.7:1 on ice) |

Hatching (chart ice-zone style, 45°, 1 px `ink` at 12%) marks closed floe
notches, routes not reached, the locked Daily Dispatch ribbon and thin ice. Gradients appear only where they are real: the
sea's depth falloff, light on the ice, the aurora on route 5's backdrop.

## 2. Typography

**Asap Condensed** (Google Fonts, OFL), bundled under `assets/fonts/`:
Regular 400, Medium 500, SemiBold 600, Bold 700. It reads like chart
lettering: narrow, technical, friendly. No other font. Never fetched at runtime.

| Role | Size / weight | Use |
|---|---|---|
| Display | 44 sp / 700, tracking +4% caps | logo, Route Complete |
| Title | 28 sp / 600 | screen titles |
| Heading | 20 sp / 600 | shelf names, sheet titles |
| Body | 16 sp / 400, line 1.4 | primer, privacy, notes |
| Label | 14 sp / 500, caps +6% | counter labels, tabs |
| HUD numerals | 18 sp / 600, tabular figures | slides, par, fish |
| Button | 18 sp / 700 | all buttons |
| Stencil numerals | 22 sp / 700 | floe notch numbers |

## 3. Spacing and layout

- 4 dp base: 4, 8, 12, 16, 24, 32, 48.
- Screen margin 16 dp (20 dp on ≥ 400 dp width). Tap targets ≥ 48 dp
  (counter objects 56 dp).
- HUD and counters inside `SafeArea`; nothing under the notch or gesture bar.
- Board fits the space between HUD and bottom bar: tile size =
  min(availableWidth / cols, availableHeight×1.25 / rows) after tilt, so a
  7×9 floe fits a 360×640 phone (tile ≥ 44 dp) and grows to 430×930.
- Hierarchy by size, weight and space; no boxes around groups. More space
  above a heading than below.

## 4. Screen ideas chosen, and why

| Screen | Idea | Why |
|---|---|---|
| Hub | a carousel of five route dials (rings of floe notches round the route's art), glyph buttons top right, a Daily Dispatch ribbon at the bottom | routes read like cancellation dials on an ice chart; no sibling uses a dial or carousel |
| Floe | full-bleed dark sea, a single tilted 2.5D ice slab | the floe is the hero; the dark sea makes white ice glow |
| Pause | bottom sheet | keeps the floe visible, one thumb |
| Result | parcel label card with pawprints pressed on | the team signs the delivery with their paws |
| Primer | live mini-floes | swiping teaches faster than reading |
| Trail Diary | ruled diary page, left-aligned rows | a musher's notes |
| Pennants | a string of pennants in three rows | pennants fly from a sled |
| Kennel | 2.5D turntable of Pip above three tabs | shows cosmetics on the dog itself |

## 5. UI elements

- **Primary button:** `survey` fill, `surveyInk` text, 12 dp radius,
  56 dp tall, soft offset shadow (0, 3, blur 8, `ink` 25%). Pressed: shadow
  drops to (0,1,3) and scale 0.97.
- **Secondary button:** no fill, `ink` text, 1.5 dp `ink` underline under the
  label (chart annotation). 48 dp tall.
- **Sheets/cards:** `paper`, 20 dp top radius, a 6 dp torn-perforation edge
  along the top (postal perforations) for the result card only.
- **Toggles:** a chart tick box: 28 dp square, `ink` 2 dp outline; on = filled
  `ink` with a `paper` check. Label to the left.
- **Dialogs:** paper card, title, body, two buttons right-aligned
  (secondary left, primary right). Destructive primary uses `dusk`.
- **HUD:** text directly on the sea in `iceTop`, no panel. Counters use small
  drawn icons (fish, compass, paw), consistent 2 dp stroke.
- **Icons:** `ChartIcon` (`lib/ui/widgets/chart_icon.dart`), 2 dp stroke,
  rounded caps: fish, compass, paw, pennant, book, kennel, clipboard, undo,
  restart, date stamp, back, close, check, arrow. No emoji, no stock icons.

## 6. Motion

Personality: **glide then settle**. Things slide smoothly on ice and settle
with a small squash, like real weight on a slick surface.

| Moment | Duration / curve |
|---|---|
| Sled slide | 9 tiles/s linear, 60 ms ease-in start, bump squash 8% 120 ms `easeOutBack` |
| Snow stop | last tile decelerates (`easeOutCubic`, 140 ms), snow puff |
| Thin-ice crack | 220 ms crack lines grow, then water fades in 160 ms |
| Block push | 8 tiles/s; sink: 260 ms scale 1→0.6 + splash ring |
| Delivery | parcels hop into igloo, 70 ms stagger, flag wave 600 ms |
| Refused swipe | 3 px side jiggle 140 ms |
| Screen change | fade + 2% scale, 280 ms `easeOutCubic` |
| Pawprints on result | press: scale 1.4→1.0, 180 ms apart |
| Hub next notch | pulse scale 1↔1.06, 1.8 s loop |
| Hub carousel | page snap 320 ms `easeOutCubic`, dial art parallax 0.3× |
| Sea | swell bands drift, 12 s loop |

**Reduce Motion** (setting or `MediaQuery.disableAnimations`): slides jump in
80 ms, no squash, no swell/parallax/brash drift, no notch pulse, no
turntable spin, pawprints appear without the press, transitions are 120 ms
fades. The board keeps its 2.5D look (static).

**Haptics** (Vibration setting): light on each slide start, medium on a
bump with delivery, light on refuse, success on All Mail Delivered.

## 7. Art style and asset list

Pre-rendered 3D (three.js, headless, `tool/render3d/`) for objects, so they
have real volume and light; Pillow for flat art. Light from upper-left,
soft contact shadows, palette above only. **Camera:** orthographic, looking
down at 58° from horizontal (matching the board's rotateX −0.42 under
perspective), so a sprite's footprint sits on its tile; each sprite is
centred on its tile footprint, the base at 72% of the image height.
**Scale:** 128 px per tile, so 256 px sprites are drawn 2 tiles wide and
128 px parcels 1 tile wide (`BoardArt.spriteTiles`). Sprites carry their own
soft contact shadow; painters add none. The Kennel turntable uses a 40°
camera so Pip's face shows. The sled bed is always survey orange; the paint
mask covers the runners and handlebar.

`tool/make_art.py` / `tool/render3d/` must produce (PNG, transparent unless
noted):
- `assets/images/sprites/sled_pip_{0..3}.png` — sled + husky facing
  up/right/down/left (256×256), and `sled_juno_{0..3}.png` (Juno: lighter
  grey-cream coat). Harness/paint/bag are tinted at runtime from white masks
  `sled_mask_{pip,juno}_{harness,paint,bag}_{0..3}.png` (same size, aligned).
- `igloo_{1,2,3}.png` — igloo with a flag in moss/plum/ochre bearing
  circle/triangle/square + numeral (256×256).
- `rock_{a,b,c}.png` — three basalt rock variants (256×256).
- `block.png` — loose ice block (256×256).
- `parcel_{1,2,3}.png` — brown paper parcel with string and coloured shape tag (128×128).
- `snow_mound.png` — snowdrift mound overlay (256×128).
- `pip_turntable_{0..7}.png` — Pip harnessed to the sled with mailbag, 8
  angles (512×512) for the Kennel, plus masks
  `pip_turntable_mask_{harness,paint,bag}_{0..7}.png`.
- `assets/images/bg/sea.png` (1080×1920, opaque) — deep sea with depth falloff.
- `assets/images/bg/aurora.png` (1080×1920, opaque) — route 5 night sea with aurora band.
- `assets/images/ui/route_{1..5}.png` — route art (1080×1080, square, the
  middle 80% shown in the dial circle; also used on Route Complete postcards).
- `assets/images/logo.png` — logo lockup (1200×600).

Board tiles (ice, snow, thin ice, water) are drawn at runtime in a
`CustomPainter` as extruded slabs so they scale crisply.

## 8. Sound style

Soft, wintry, wooden and papery; never harsh. All synthesised by
`tool/make_sfx.py` (WAV, 44.1 kHz mono):
`slide` (hushed ice hiss), `bump` (muffled wooden knock), `snow` (soft
crunch), `crack` (thin high tick-crackle), `push` (low scrape), `sink`
(gentle plop), `pickup` (paper rustle + tiny bell), `deliver` (warm two-note
chime), `refuse` (tiny dry click), `paw` (soft padded press), `win`
(rising three-note music-box phrase), `unlock` (a route opening: soft
rising sweep), `menu` (page tick), `buy` (soft woof made from a filtered
pulse), `compass` (glassy shimmer), `pennant` (cloth flap + small bell),
`select` (light click with a short rising tone). A quiet looping ambient bed `wind_bed` (soft wind + distant
chime, 30 s seamless loop), on by default, toggle "Music".

## 9. Launcher icon

Background `#14304A` (sea). Foreground: a single tilted ice slab (iceTop /
iceSide) with the survey-orange sled on it and a small white parcel, inside a
soft radial glow. Reads as "orange sled on ice" at 48 px. Drawn by
`tool/make_store_art.py` from the same sprites.

## 10. Bans (fix on sight)

No decorative gradients, neon or glass; no borders around every group; no
cards inside cards; no emoji or stock icons; no centred stack of identical
pill buttons on the hub; no red anywhere for failure; colour never alone
(igloo/parcel always shape + numeral, sleds always P/J tags, thin ice always
cracks + hatch); no kicker/eyebrow labels above headings; no hard zero-blur
offset shadows. Layouts must survive 1.3× text scale at 360×640.
