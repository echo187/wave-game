# Wave Game — Session State
Last updated: 2026-12-14 (evening session: #36 done, #15 miner+bearer+zigzagger done).
Read this first after a context reset. Everything older lives in `docs/HISTORY.md` + git log.

## RESUME HERE
- **#15 archetypes: miner + bearer + zigzagger DONE (committed).**
  - Miner `e610881`: hold-station rust hex, seeds 3 Merkaba mines (cap 3, 420f window),
    L5 pool row w2.0. Bonus fix: blackhole wobble retuned 11→26 rad/s so the ≤5px
    tangential check is phase-independent (was instance-id luck).
  - Bearer + zigzagger (this commit): `shield_bearer.gd` (frontal ±70° arc → 3-hit
    shield, flank or break first), `zigzagger.gd` (wall-bouncing V trajectory, distinct
    from dart sine + skitter dodge). Wiring: main.gd spawn branches + `update(target)`
    dispatch, world3d meshes/palette/cages, spawn_director pool rows. `tests/_test_b15.gd`
    extended to 47 checks — ALL PASS. Full sweep effectively 45/45 green.
  - Test-side lessons: GDScript `yes()` → `check()`; parse-time `Game.` refs poison -s
    compile (get node at runtime); GDScript has no `%g`; bare Node2D in `enemies` breaks
    `step_game`; `cos(260.0)` is radians; const can't call `cos()` (use literal).
- **PLANNING DONE (v18): user brainstorm captured as ROADMAP §3b backlog N1–N10**
  (Phase A quick: N5 death FX, N10 shield polish, N8a sigil bloom shrink · Phase B
  content: N1 full musical score (MIDI/Musopen spike via tools/gen_music.py pipeline),
  N2 boss↔enemy promotion cycle, N3 living skies, N4 arena motion+themes, N8b per-boss
  sigils, N9 ship choice · Phase C after content: N6 weapon balance, N7 enemy AI).
- **Next:** #8 perfect-deflect parry (first §3 quick-win), then Phase A. Optional:
  visual capture of the 3 new B15 kinds side-by-side (needs windowed Godot) + in-game
  eyeball.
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

## HYGIENE (queued small chores)
- `_test_nebulae.gd:40` `save_png` SCRIPT ERRORs under `--headless` (viewport texture is
  null headless) — benign, all 26 checks pass. Fix: skip the capture block when
  `DisplayServer.get_name() == "headless"` so the sweep stays marker-clean.
- Sweep runner: `tests/_test_driver.gd` must run via scene runner
  (`res://tests/_driver_run.tscn`), NOT `-s` (see GOTCHAS). Sweep judge = pass-markers
  OR (exit 0 ∧ no `**FAIL`/SCRIPT ERROR/Parse Error). Warm sweep ≈ 2 min.
- `.uid` discipline: every new `.gd` ships with its `.gd.uid` — include both in the same
  commit (this commit closes the `_cap_fx`/`_test_blackhole` uid gap).
- Visual capture of miner/bearer/zigzagger never done (headless can't capture) — do it
  windowed next session if eyeballing desired.

## HOW TO RUN
- Full sweep: `run_test.bat` (or `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/_test_X.gd`)
- 43 suites, <1 min total; verify docs: ROADMAP §4.

## DOCS MAP
- `ROADMAP.md` — census (1–37) + evaluation matrix + quick-win shortlist + verify how-to
- `SESSION.md` — this file (current state only)
- `docs/HISTORY.md` — archive: ROADMAP v16, pre-slim SESSION, roadmap-old, ROADMAP_v1, dec7sess
