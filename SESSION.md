# Wave Game — Session State
Last updated: 2026-12-14 (docs consolidation: ROADMAP v17.1 matrix, archive in `docs/HISTORY.md`).
Read this first after a context reset. Everything older lives in `docs/HISTORY.md` + git log.

## RESUME HERE
- **#36 black hole polish: DONE (verified + committed).** Sfx `hole`/`hole_collapse` synths,
  spawn/reap hooks, flee-AI (panic struggle + tangential wobble, net-inward verified).
  Test pins updated 16→18 (`_test_audio`, `_test_sfxvar`); new `_test_blackhole.gd`
  (14 checks: drag, wobble gating, core grind, no-check_hit skip, bullet vaporise,
  collapse+reap); `_cap_fx.gd` hole-shot harness fixed (runtime `load()` for OctaDart —
  static class refs poison -s compile, ROADMAP §4 rule 3). Sweep 43/43 green.
  Capture eyeballed: `CAP_SHOT=hole tests/_cap_fx.gd` — hole + 6 darts render correctly.
- **Next (quick-win shortlist order):** #15 archetypes (miner / shield-bearer / zigzagger,
  S each, proven G4.1 pattern), then #8 perfect-deflect parry, #12 level-up choice card.
- The roadmap is now a **per-system evaluation matrix** (ROADMAP §2) covering systems 1–37
  with complexity ratings and effort/impact-tagged enhancements, plus a **quick-win
  shortlist** (§3). User's plan: walk 1–37 slowly, polish + enhance each system one at
  a time. Suggested first stops: **#36 black hole** (flee-AI + infall audio, S·H),
  **#15 new archetypes**, **#8 perfect-deflect parry**.
- All v16 R/B/M/L backlog items shipped. ROADMAP v17 committed (d38b991); docs-consolidation
  commit follows.

## SHIPPED 2026-12-14 (condensed — full detail in docs/HISTORY.md Part 2)
- Entity hull-detail textures: faceted-mesh box-projection UVs + baked detail map, ENT_SKIN toggle (f12d865)
- Floor texture maps committed (granite_tile, metal_plate) (2f2bc6c)
- POW! burst powerup + thruster jump, SPACE keybind scheme v4 (ad43434)
- Bullet visuals pass; thruster hover + SLAM v2 (09fe38e)
- Shop v2: scrolling list + ARSENAL section (NUKE stock, spawns as drops at run start) (1f6a2b4)
- Tutorial hint cards + singularity black hole powerup + wormhole transitions (f631ae9)
- Tutorial dismiss hardened (keys only, 0.8 s grace, no insta-close from shots) + wormhole
  reworked into 3 acts: hole swallows level → blackout (wave banner on top) → iris reveals (274887e)
- Wave-wall 3-D restyle + brightness pass (brightness knobs NOT eyeballed by agent — user to
  confirm in-game; 4 values are the knobs, see HISTORY Part 2)
- ROADMAP v17: evaluation matrix + census 1–37 + quick-win shortlist (d38b991)

## GOTCHAS (still live)
- `tests/_test_driver.gd` is NOT a SceneTree/MainLoop script — running it with `-s` pops the
  Godot "Can't load the script" alert. Use the real `tests/_test_*.gd` suites (or run_test.bat sweep).
- Capture harnesses `tests/_cap_*.gd` write to `tests/out/` (regenerable, gitignored);
  env var `CAP_SHOT=<name>` picks the shot (e.g. `warp1|warp2|warp3`, `top|bot`).
- Shop draws UNDER the hangar overlay if drawn in the wrong pass; autoload access differs
  inside `-s` scripts; Variant inference bites on `game.*` assignments.
- Known pre-existing test flake: `_test_shield` deflect (see census row 5; autopsy in HISTORY).
- Save discipline: every new Meta field needs junk-tolerant restore (old saves must load).

## HOW TO RUN
- Full sweep: `run_test.bat` (or `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/_test_X.gd`)
- 43 suites, <1 min total; verify docs: ROADMAP §4.

## DOCS MAP
- `ROADMAP.md` — census (1–37) + evaluation matrix + quick-win shortlist + verify how-to
- `SESSION.md` — this file (current state only)
- `docs/HISTORY.md` — archive: ROADMAP v16, pre-slim SESSION, roadmap-old, ROADMAP_v1, dec7sess
