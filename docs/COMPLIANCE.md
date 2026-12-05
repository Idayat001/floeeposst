# Floe Post — Play content compliance

Audited 2026-12-04: all code in `lib/`, `pubspec.yaml`, every image and
sound in `assets/` and the scripts in `tool/` that make them, the 60 + 366
floes in `assets/levels/floes.json`, every UI string, the launcher icon and
the store art. **All 14 answers are NO.**

| # | Question | Answer | Design reason | Audit evidence |
|---|---|---|---|---|
| 1 | Violence, blood or gore? | NO | Mail delivery on ice. Nothing is hurt; sleds stop at water and edges and never fall in. Blocks "sink" with a gentle plop. | Engine (`lib/engine/floe.dart`) has no fail or harm state; effects in `slide_animator.dart` are squash, snow puff, crack lines and splash rings only; contact sheet `docs/art_contact_sheet.png`. |
| 2 | Scary images or sounds? | NO | Calm daylight/aurora palette, soft sounds, no jump scares; "iced in" is a calm note, not a fail screen. | `tool/make_sfx.py` sounds are soft (hiss, knock, chime, music box); `wind_bed` is quiet wind at 0.35 volume; backgrounds `sea.png`, `aurora.png` are calm. |
| 3 | Sexual content or revealing attire? | NO | Characters are two huskies; no people are shown. | Sprites: sleds, huskies, igloos, rocks, parcels only. |
| 4 | Gambling (real, simulated, themed)? | NO | No randomness in rewards; Kennel items have fixed prices in earned fish; no loot boxes, wheels or chance. | `lib/state/kennel_catalog.dart` fixed prices 0/40/80/120/200; `progress.dart` fish come from deliveries and pennants only; `math.Random` used only with fixed seeds for decorative drawing (`board_painter.dart`, `route_art.dart`). |
| 5 | Offensive language? | NO | All copy is in the GDD copy sheet; plain friendly words. | Word scan of `lib/` and floe titles found nothing offensive. |
| 6 | Drugs, alcohol or tobacco? | NO | None referenced; the post station has no tavern, bottles or pipes. | Word scan of strings and floe titles; art has no such objects. |
| 7 | Crude humour? | NO | None. | Strings, sounds and animations reviewed. |
| 8 | Digital purchases, cash-convertible rewards, NFTs? | NO | No in-app purchases; fish is earned only by playing and buys only cosmetics. | `pubspec.yaml` dependencies: `shared_preferences`, `audioplayers` only; no billing library. |
| 9 | User communication? | NO | Single-player, offline, no chat or sharing. | No network, share or URL packages; no `dart:io` networking in `lib/`. |
| 10 | Sharing precise location? | NO | No location access, no network, no permissions. | No location package; release manifest requests no permissions (see `docs/BUG_HUNT_REPORT.md`, Stage 3). |
| 11 | Nazi symbols or propaganda? | NO | None; flags on igloos are plain colour + circle/triangle/square + numeral. | Igloo flags, pennants (`pennant_flag.dart`) and icons (`chart_icon.dart`) checked. |
| 12 | Distortion of Korean history / anti-national acts? | NO | No historical or national content. | No historical text or national symbols anywhere. |
| 13 | Advocacy of terrorism? | NO | None. | Objectives are delivering parcels only. |
| 14 | Realistic crime descriptions? | NO | None; delivering mail is the only activity. | Primer, tips and copy sheet reviewed. |

Design notes: no real cultures are depicted (no people; igloos are simple
snow houses as post boxes, no cultural dress or symbols). No ads, accounts,
analytics or network calls; the release manifest requests no permissions.
The huskies are never shown straining, cold, hurt or in danger: refused
swipes are a cheerful jiggle and a stuck floe is a calm note.

Fixed during audit: nothing needed fixing.
