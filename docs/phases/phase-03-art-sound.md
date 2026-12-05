# Phase 03 — Art, sound and icon

- **Status:** done. Notes:
  - Re-run: `npm init -y && npm install three playwright` in a scratch folder
    (never the project), then from the project folder
    `node tool/render3d/render.mjs --deps <scratch> --out <raw>`,
    `python tool/make_art.py --raw <raw>`, `python tool/make_store_art.py --raw <raw>`,
    `python tool/make_sfx.py`, `python tool/make_contact_sheet.py`,
    `dart run flutter_launcher_icons`. Python needs Pillow, numpy, scipy.
  - Sprite scale for painters: **128 px per tile** in every board sprite, tile
    centre at 50% across / 72% down (256 sprites = 2 tiles wide, parcels 1 tile,
    snow mound 2 tiles wide). Sprites carry their own soft contact shadow.
  - Masks are white; alpha = coverage × 0.55–0.95 of the base lighting, so a
    `srcIn` tint drawn over the sprite keeps soft shading. Base sprites show the
    Kennel defaults (harness Survey Orange, runners/handlebar Birch, bag Canvas);
    the sled bed itself is fixed survey orange (not tinted) so a sled always
    reads orange on the sea.
  - Turntable uses a 40° camera (not 58°) so Pip's face shows; angle 0 faces
    lower right, each next angle turns the team 45° to its left.
  - Juno is cream (Birch coat, Canvas saddle); Pip is basalt grey with a
    darker saddle and white face/legs.
- **Depends on:** 01
- **Can run in parallel with:** 02

## What
Every image and sound from scripts in `tool/`, original and licence-free.

## Scope
1. `tool/render3d/` (three.js scene + Playwright render script; npm install
   in the scratchpad, never fetched at runtime; the committed source must
   say how to re-run it) and `tool/make_art.py` (Pillow) producing every
   asset in DESIGN_LANGUAGE §7 at the stated sizes, names and palette.
   Objects (sleds with huskies Pip and Juno, igloos with flags carrying
   circle/triangle/square + numeral, rocks, block, parcels with shape tags,
   snow mound, Pip turntable) are three.js renders with the camera of §7;
   masks are rendered from the same scene with only that part white.
   Backgrounds (`sea.png`, `aurora.png`), route art (`route_1..5.png`, a
   2.5D diorama of each route's ice: harbour quay, snowdrifts, cracked bay,
   ice blocks and water, aurora night) and `logo.png` via Pillow or three.js.
   Huskies must look friendly, warm and clearly dogs at 40 px.
2. `tool/make_sfx.py` (start from the skill template
   `the game-make templates folder: tool\make_sfx.py`)
   → `assets/audio/<id>.wav` for every `SfxId` in `lib/audio/sfx.dart` plus
   the 30 s seamless `wind_bed.wav`. Soft, wintry, never harsh.
3. `tool/make_store_art.py` → `assets/icon/app_icon.png` (1024) and
   `assets/icon/app_icon_foreground.png` (adaptive foreground, logo only on
   transparency with a soft radial glow, no padding). Add the
   `flutter_launcher_icons` block to `pubspec.yaml` (background `#14304A`,
   `min_sdk_android: 21`, ios false), delete
   `android/app/src/main/res/values/ic_launcher_background.xml` and
   `mipmap-anydpi-v26/*.xml` if present, run `dart run flutter_launcher_icons`.
4. Render `docs/art_contact_sheet.png` showing every asset on paper and on
   sea backgrounds; LOOK at it and fix anything off-palette, clipped,
   misaligned between sprite and mask, or unreadable at small size.
5. Remove the `.keep` files from asset folders that now have real files.

## Out of scope
All Dart code; pubspec only for the icon block.

## Verify
Every file in DESIGN_LANGUAGE §7 and every `SfxId` exists at the right size;
contact sheet looks right; `flutter analyze` clean.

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

