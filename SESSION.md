# Wave Game — Session State
Last updated: 2026-12-19 — HANGAR DIORAMA DONE (`e714d86`; sweep **109/109**): title HANGAR now shows a live 3-D showcase - `hangar_diorama.gd` builds pedestal + emissive ring, key/fill lights and a dark-space env with the hull on a slow-yaw/bob hover point; geometry comes from `world3d._ship_mesh()` via a tree-less world3d instance (junk ids fall back to LATTICE) so the showcase cannot drift from the hull the run flies. `main.gd` lazily mounts a SubViewport + full-screen TextureRect at z -90 (over bg3d_rect, under world + HUD); `_diorama_tick()` gates viewport updates while hidden, rebuilds on hull change, tracks resize. `hud.gd` swaps the bay-art nebula for the diorama only when `hangar_from_title` (mid-run pause keeps the paused game as backdrop) and adds a right-column `// EQUIPPED` card (hull + pilot names/descriptions). New `tests/_test_diorama.gd` (28 checks: rig, mesh for all 3 hulls + junk, spin/bob, wiring pins, compile pins, and a self-pin that the suite quits) + `tests/_cap_diorama.gd` windowed capture - LATTICE and MERKABA shots live-verified including a mid-session hull swap. Bugs caught en route: SubViewport never added to the tree (diorama rendered empty, found via `dio kids=0` probe); `look_at` before `add_child`; `-s` SceneTree root defers `_ready` past checks; and a suite missing `quit()` hangs to the sweep's 180s timeout and reads as FAIL - I had misread my own `timeout`-killed standalone runs as passes. Ring emission dialed down after the first capture (full-strength emission bloomed into a solid pad). Not live-viewed: pause-menu backdrop path, EQUIPPED caption wording at every pilot/hull combo. Next: v19 slice D boss-rush mode (user pick D vs E oaths).
Prior: 2026-12-19 — PILOT SKILLS DONE headless (`PS`; sweep **108/108**): every pilot has a signature move on the new `skill` action (R key / R3 pad - the trigger AXES are already fire+shield and `JOY_BUTTON_RIGHT_TRIGGER` does not exist in Godot; the first cut of this slice broke controls.gd parse until the new suite caught it), one cast per 18s (`Game.PILOT_SKILL_CD_FRAMES` 1080). ACE FOCUS LANCE = piercing charge bolt, dmg (20+2*lvl)*mults, no fuel cost; BASTION AEGIS SURGE = wipes hostile shots within 170px + banks 2 shield pips (spills to overshield when full); WRAITH PHASE DASH = 210px blink along move input (facing when idle), 36 iframes, pops shots in the wake. All instant-effect by design; toast-on-cast only - HUD cooldown pip owed polish. Files: `controls.gd` (PAGE row + R/R3 default), `game_constants.gd` (const), `player.gd` (skill_cd tick + skill_ready()), `main.gd` (input hook + `_use_pilot_skill` dispatcher + 3 skill fns). New `tests/_test_pilotskills.gd` (23 checks: const, PAGE/defaults/R3 + no-axis squat, OLD ver-5 keybinds fallback with rebind survival via the _test_controls hide/restore discipline, gating, main fn inventory). Sweep also repainted `_test_bulletvis` lift-spawn pin 4->5 (focus lance is the 5th player-shot spawn) and drove by `_test_sigils` _init->_initialize (house rule: powerup.gd dep chain reaches player.gd's Controls identifier; latent since `3bac560`, only the full sweep catches it). NOT live-viewed: the three moves, toasts, settings row, pad R3. Next: live-view pass, then v19 slice #3 (hangar diorama / boss rush / oaths - user pick).
Prior: 2026-12-19 — SIGIL DROPS DONE headless (`SIG`; `powerup.gd`, `main.gd`, `tests/_test_sigils.gd` green, `_test_fuel`+`_test_pilots` regression clean): dead bosses drop a physical **sigil relic** at the kill site - new "sigil" powerup type (carries `wid`, weapon-hue color, weapon-initial label, hovers with no drift/expiry, self-magnet 340px). Grant pays +4 fuel cells for that weapon +300 score + toast/ring; warp vacuum + end-sweep bank strays through the same path, and the ceremony `unlock_weapon` stays as the safety net (never a lost forge). Duo partner drops its own relic. NOT live-viewed: relic visual, toast.
Prior: 2026-12-19 — BALANCE2 CLOSEOUT (`7728f17`): sweep **106/106**. Repainted 7 pin-suites to the new hp model ((12+2*lvl)*mult grunts / (14+2*lvl)*8 fallen). Three gameplay fixes fell out: WaveWall `check_hit` takes no dmg arg (bullet loop branches on type — was script-error spam), `_pow_burst` now delivers 9999-dmg vaporise hits (12 single-dmg bites no longer kill 14+ hp), parry bolts scale `(4+lvl)*3` so a perfect parry one-shots grunts again. `_test_pilots.gd` rewritten to the house `-s` pattern: NO `load("res://meta.gd")` from `_init()` (autoload identifiers unregistered → compile fails → silent hang); all work in `_initialize()`, Meta via `root.get_node`. Prior same day — BOSS2 + CHAR1 (`c6be8d8`): enemy damage-model rebalance (grunts chip / spikers dangerous / apexes hurt, boss volley rescaled) + PILOT layer (3 pilots ACE-neutral-default/BASTION/WRAITH, `Game.PILOTS` + helpers, title-hangar PILOTS picker mirroring HULLS, `Meta.ship_pilot` save-validated, player.pilot stacks into dmg/speed/shield, `tests/_test_pilots.gd` green). **OUTSTANDING FIRST TASK**: full sweep 90/105 — 15 suites FAIL on stale pinned numbers (_test_b14, _test_b15, _test_b1b3, _test_behaviors, _test_levelup, _test_mastery, _test_mods, _test_modsyn, _test_n2, _test_n6, _test_n7, _test_parry, _test_powjump, _test_s3b_hulls, _test_shield); repaint each to the new enemy model, re-sweep to 105/105, commit. Prior: 2026-12-19 — FLOORSKIN2 DONE (`FLOORSKIN2`; `tools/bake_floors2.py`, `assets/textures/`, `world3d.gd`): three more Blender-baked 1K PBR floor families (obsidian_gold, desert_crack, verdant_marble-spare); FLOOR_THEMES now all-10-unique (idx7 obsidian_gold, idx9 desert_crack); windowed capture verified live after the `--editor --quit` import pass; pinned suites green, sweep 105/105; pushed a8b0a63. Prior: 2026-12-19 — baked floor skins DONE (`FLOORSKIN`; `world3d.gd`, `assets/textures/`): two Blender-baked 1K PBR floor families (sacred_tile, titan_grid) installed + wired into FLOOR_THEMES (regions 3/5/9), windowed capture verified, sweep 105/105. Prior: 2026-12-17 — ground shadows DONE + live-verified windowed (`SHADOW`; `world3d.gd`, `tests/_test_shadows.gd`): soft-edge polygon shadows = convex hull of each entity's own 3-D mesh under its live rotation (not circles, not blocks), smaller + lighter with hop/hover height. Prior: 3-D world detail pass DONE headless (`WD`; `world3d.gd`, `tests/_test_world_detail.gd`): deck depth shade, air dust motes, floor light pools. Not live-viewed. Prior: daily seed runs + local ghost replay DONE headless (`DAILY`; `daily_run.gd`, `tests/_test_daily.gd`; sweep 103/103): title DAILY RUN row (11-row layout), per-fixed-step daily sim RNG seeding (`YYYYMMDD`), local best ghost in `user://daily.save` (14-day prune, junk/newer-ver safe), translucent 3-D ghost playback + HUD/gameover tags. Not live-viewed: 11-row title layout, world3d ghost ship, gameplay daily tag. Still owed: N1(b/c/d) music listen + real-controller gamepad hardware test. Prior: user playtest SIGN-OFF (`SIGNOFF`): D2 + live looks approved; all work committed and pushed. §3b deferred v2 pass COMPLETE headless (`S3B`; sweep 102/102): N1(c)/(d), N2 v2, N3, N4, N9 all done (5 new suites). Prior: ROADMAP §2 system-enhancement list COMPLETE headless (`S2`; sweep 97/97): #25–#36 all closed (4 new suites). Not live-viewed/ear-checked: §2 visuals + audio tuning. Prior: D2 walk windowed pass 3 (`D2W3`): CHALLENGE RULES screen, F3 boss top bar and F7 wormhole fuel toast checked OK live; user data restored byte-identical. Still owed: real-controller gamepad test + windowed glance at F9–F12 fixes. Prior 2026-12-17 — D2 walk findings F9–F12 FIXED headless (`D2W2`, `tests/_test_d2walk2.gd`, sweep 93/93); title NEW GAME now keeps the current profile (title HANGAR purchases carry into the run), pause NEW GAME still resets; F10 flag reset, F11 HULLS cursor, F12 toast above logo. Prior 2026-12-17 — D2 live walk second pass DONE (`D2W`): rest of the D2 walk walked live; F9–F12 logged; F1/F2/F4/F5/F6/F8 windowed re-checked OK; sweep 92/92. Prior 2026-12-16 — Roadmap §2 Tier 1 walk: #6 CLOSED (`T1`+`T2`), #7 CLOSED (mastery `T3`, alt-fire `T4`, muzzle FX `T5`), #8 CLOSED (shield-break slow-mo beat `T6`), #9 CLOSED (stamina regen-rank meta `T7`), #10 CLOSED (chrono kill-streak refund + time trails `T8`), #11 CLOSED (graze phase meter + PHANTOM AIM `T9`), #13 CLOSED (mod synergy tags + 4th slot `T10`), #14 CLOSED (last-life adrenaline aura `T11`), #15 CLOSED (elite affixes `T12`), #16 CLOSED (boss death cinematic beat + entrance name-card `T13`), #17 CLOSED (soft DDA band + pacing debug overlay `T14`), #19 CLOSED (Hyper density patterns `T15`), #20 CLOSED (LODESTONE shard pickup rank + pickup streak `T16`), #21 CLOSED (orbital drone / static field drops + tier visuals `T17`), #22 CLOSED (shop rotating sale stock + build slot-locker `T18`), #23 CLOSED (end-of-run summary + sparkline + PB toast `T19`), #24 CLOSED (custom challenge rules `T20`), D2 fix list F1–F8 FIXED headless (`D2F`); sweep 92/92 via `py tools/sweep.py`; §2 Tier 3 ALL CLOSED; §2 Tier 2 ALL CLOSED; §2 Tier 1 ALL CLOSED; Tier 0 walk DONE (entry `T0`; 71/71); D2 live playtest first pass, findings F1–F8 fixed headless — windowed re-check owed (SESSION LOG 2026-12-16, entries `D2`/`D2F`); #37 tutorial polish batch v1 (SESSION LOG 2026-12-16, entry 0; sweep 68/68); #2 backup save slot (entry 1; sweep 67/67); #16 NG+ boss affixes (entry 2; sweep 66/66); #3+#6 gamepad pass v1 (entry 3; sweep 65/65); shootable enemy bullets + #18 set pieces (entries 4–5); #24 overclock essence sink (entry 6; sweep 62/62). Prior: 2026-12-15 — #12 level-up choice card v1 shipped (SESSION LOG 2026-12-15, entry 0); visual pass signed off, `_test_controls` isolation fix, root cleanup (entry 1); full test-suite green sweep earlier same day (entry 2); 2026-12-14 SESSION CLOSE / INVENTORY. ~49 commits shipped today:
ROADMAP v18 planning -> Phase A (N5/N10/N8a) -> section-3 walk (#8 parry, #15 archetypes,
#36 hardening) -> Phase B all done (N1a/N1b, N2, N3, N4, N8b, N9) -> N6 weapon
balance v1 -> M1b ceremony+lobby music -> user playtest-fix wave (nuke-key,
loot sweeps x3, wormhole vacuum, warp-leak + harness hardening, ALT+ENTER,
singularity-at-ship + shard scroll, blackout-gated ship reset, tutorial on/off
question card) -> splinter NaN overflow fix. Full inventory with commit hashes:
ROADMAP.md §3b progress footer.
Read this first after a context reset. Everything older lives in `docs/HISTORY.md` + git log.
Harness rules: every `tests/*.gd` is `extends SceneTree` + `-s` runnable (lint-enforced);
scratch Node tools live in `tools/scratch/`; `diff_name()` returns UPPERCASE.


## SESSION LOG — 2026-12-19 (newest first)
FLOORSKIN. **Two baked Blender floor families installed (2026-12-19) — `world3d.gd`, `assets/textures/`**: `sacred_tile` (dark slate slabs 2x2/map, glowing cyan voronoi crack network) and `titan_grid` (weathered grey running-bond brick, 6 courses/map), each diff/rough/nor_gl 1K JPG baked headless in Blender 5.3 (`blender_assets/bake_floors.py` in the studio workspace — EMIT bakes for alb/rgh/hgt + NORMAL from baked height; wrap-diff seam metric in bake.log; original work, CREDITS.txt updated, not Poly Haven).
   - `FLOOR_THEMES` regions 3/5/9 now `sacred_tile`/`titan_grid`/`sacred_tile` (was circuit/granite/ion slots); constraints kept: 10 regions, idx 0..2 CC0 pinned, no back-to-back repeats, all 3 `FLOOR_PROC_THEMES` still present. File-based path (`_apply_floor_theme` load branch) picks them up untouched — no code beyond the table.
   - Imports generated via headless `--editor --quit` pass (gdmcp editor was down). `_test_n4` + `_test_s3b_world` green; full sweep 105/105.
   - Windowed `_cap24_tex` captures (`FLOOR_SKIN=sacred_tile|titan_grid`) show both skins rendering in-game with region tint; only checked in stills, not live gameplay.
   - Also committed the previously uncommitted 2026-12-17 work (WD + SHADOW + DAILY) as its own commit just before this. Not pushed.

## SESSION LOG — 2026-12-17 (newest first)
SHADOW. **Ground shadows on the deck (2026-12-17) — `world3d.gd`, `tests/_test_shadows.gd`**:
   - `_shadows` per-entity dark silhouette quads on the deck (y=0.015, default render priority), created lazily in `_sync_entity_proj` for `SHADOW_BIG_KINDS` (ship + 8 boss kinds) and `SHADOW_ENEMY_KINDS` with proxy px >= 48 (bulwark/dodeca/halo/mine/chaser/spinner/splitter/bearer/nova/stella); pickups, shots and small enemies excluded; floor mode only.
   - pure `shadow_shape(air_h_world)` shrinks (1.0 -> 0.5) and lightens (alpha 0.88 -> 0.15) over 0.9 world units of extra hop/hover height (`vlift + off.y`), live from player `air_h`.
   - shape shadows (user: "just black circles" then "far too big and too blocky ... not oriented properly"): shadow = convex hull of the proxy mesh's unique verts under its LIVE basis (`shadow_mesh_verts` cached per mesh, pure `shadow_hull(verts, xf, origin_y)` monotone chain, capped to `SHADOW_HULL_MAX` 32), drawn as a QuadMesh with an inline soft-edge spatial shader (`SHADOW_SHADER_CODE`: signed distance to the hull edges, `SHADOW_FEATHER_IN` 0.045 / `SHADOW_FEATHER_OUT` 0.06, black ALBEDO, `poly_center` uniform so sliver triangles work). `SHADOW_SIZE` 1.3, `SHADOW_LEAN` 0.35 (vertex height leans toward camera) + `SHADOW_DROP` 0.24 (outline depth share) so it peeks below the hull; hop/hover still shrinks + lightens via `shadow_shape`.
   - `_faceted_mesh` now fan-triangulates polygon faces (old code took only the first 3 corners, so dodeca/hexa proxies were missing triangles). Makes those proxies solid too.
   - live windowed capture (3840x2160): soft triangle chaser shadows matching hull rotation, soft oval halo shadow, ship shadow peeking below the 2-D shield bubble (most of the ship shadow sits under that bubble). Non-convex cut-outs (halo ring hole, star spikes) are filled by the convex outline.
   - shadows hidden in wireframe, cleaned on unregister/stale sync; `_drop_shadow`/`_free_player_rigs` take untyped nodes so freed-node cleanup works.
   - Tests: `tests/_test_shadows.gd` (+`.gd.uid`), adds hull checks (convexity, covers every vertex, follows rotation/scale, lean, dodeca 20 verts / 108 mesh verts, halo smooth outline, shader polygon params, size bounds); `_test_world_detail`, `_test_s3b_world`, `_test_s2_world`, `_test_b14`, `_test_n8b`, `_test_s10` green. Live-viewed: chaser + halo + ship shadows in windowed capture (hop shrink/lighten headless-checked only).
WD. **3-D world detail pass (medium, 2026-12-17) — `world3d.gd`, `tests/_test_world_detail.gd`**:
   - Deck depth shade: `DeckShade` quad over `P1Floor` (unshaded MUL blend, gradient bright near camera / darker cooler far edge, priority -12 so glow/border/dust draw on top); `_deck_shade_tex()` generated in code.
   - Air dust motes: `WorldDust` MultiMesh (72 additive billboard quads drifting above the deck), pure `dust_mote_xf(t, mote)` (deterministic in sim time), region `col_b` tint set in `_apply`; hidden in wireframe.
   - Floor light pools: flash pool gains 6 additive disc quads on the deck (unshaded deck never took the omni light), matching flash colour, peak and decay; sized from the flash range; hidden outside `mode_3d` and in wireframe.
   - Tests: new `tests/_test_world_detail.gd` (+`.gd.uid` via editor rescan); `_test_s3b_world`, `_test_n3`, `_test_s2_world` still green. Not live-viewed: shade strength, dust density, pool glow look.
DAILY. **Daily seed runs + local ghost replay DONE headless (2026-12-17) — `daily_run.gd`, `tests/_test_daily.gd`, sweep 103/103**:
   - New `daily_run.gd` (RefCounted static utility, no autoload): `key_for_date`/`today_key` (local `YYYYMMDD`), `format_key`, pinned `seed_for_key` (FNV-1a + mix32, `20261217` -> 72967292), `step_seed(base, tick)`; `sample_at(frames, tick)` interpolates position/facing at 4 fixed steps per sample (15 Hz) including the final frame.
   - `user://daily.save` (ver 1): one best ghost per day (`score`, `level`, `time`, `hull`, `seed`, `frames`), 15-min cap (`GHOST_MAX_TICKS` 54000), replaces only on higher score or same score with longer time, prunes to 14 newest days, junk-tolerant, malformed rows/entries skipped, refuses to write over a newer-ver file.
   - `main.gd`: title option `daily` (index 1) two-press confirm (`confirm_opt == "daily"`), `start_game(daily := false, key_override := "")` + `start_daily_run(key)`, `_retry_run()` keeps the day from a daily gameover; daily sim reseeds `seed(DailyRun.step_seed(daily_seed, daily_sim_tick))` once per fixed step after tutorial checks in `step_game()` (normal runs untouched); `_daily_after_step()` records `[x, y, facing]` every 4 steps, samples ghost playback and toggles world3d ghost; `_commit_daily_ghost()` on `_game_over()` and when a daily run is abandoned/replaced; `daily_menu_desc()` cached from `user://daily.save`; `daily_date()` display helper; daily start toast.
   - `world3d.gd`: `set_ghost(hull, arena_pos, facing, on)` translucent cyan unshaded `DailyGhost` MeshInstance3D reusing `_ship_mesh(hull)`; hidden when playback ends, run ends, new run starts or normal mode; hull swaps rebuild the mesh.
   - `hud.gd`: title `DAILY RUN` row + dynamic seed/ghost-best desc, title 11-row layout (`y0=190`, `row_h=35`), top-right gameplay daily/ghost tag, gameover mode tag appends `DAILY <key>`.
   - Tests: new `tests/_test_daily.gd` (pure helpers, persistence/junk/newer-ver/prune/sanitise, title two-press, daily recording, gameover commit, second-run ghost load + world3d show/hide/hull swap, daily retry, same-key 180-step digest equality + next-day digest differs, normal run unaffected) + `.gd.uid`; updated `tests/_test_challenges.gd` 11-row layout pin. Editor rescan generated `daily_run.gd.uid` + `tests/_test_daily.gd.uid`; user saves snapshotted/restored; no leftover Godot processes.
   - Not checked: 11-row title row spacing, world3d ghost ship look, gameplay daily/ghost tag and gameover daily tag not viewed live; no audio added (daily toast reuses existing pickup/level_up/buy sounds, not ear-checked).
SIGNOFF. **D2 + live looks SIGNED OFF by user playtest (2026-12-17)**:
   - User playtest reported the game looked good and signed off D2 plus the live looks: F9–F12 fixes, §2 visuals (#25–#36), §3b v2 visuals (N2 tell/crown, N3 crystal/ion skies, N4 procedural floors, N9 hull trait line + F6 swap FX).
   - ROADMAP D2 marked SIGNED OFF; open items now only G4 (parked long-term) and ghost replay (parked).
   - Still owed: N1(b/c/d) music listen (audio was not part of the visual sign-off); real-controller gamepad hardware test.
   - Cleanup/commit: all pending work committed and pushed to origin/master; headless sweep 102/102.
S3B. **ROADMAP §3b deferred v2 pass DONE headless (2026-12-17) — `tests/_test_s3b_world|music|n2|hulls|main.gd`, sweep 102/102**:
   - **N1(c) skill-adaptive heat**: `music_director.gd` `SKILL_DANGER_BONUS` 0.18 / `SKILL_HEAT_FLOOR` 0.35 / `SKILL_DB_BONUS` 1.5 + `skill_factor`/`danger_skill`/`heat_step_skill`/`heat_volume_db`/`current_skill`; `heat_target` uses skill; main `_update_music_heat` calls `heat_step_skill` + `heat_volume_db` (high combo/lives keeps heat lit); existing heat pins untouched.
   - **N1(d) boss themes v2**: `tools/gen_boss_v2.py` renders `assets/music/boss_1_c.wav`..`boss_8_c.wav` (final-phase layers, sample-exact loop length with b); `boss_variant_for_phase` (1 a / 2 b / 3+ c), `boss_track_path`, `boss_track_path_fallback`; main `boss_phase_music` loads c at phase >=3 with b fallback.
   - **N2 v2**: essence feed `FALLEN_FEED_NEED` 60 + `feed_tick`/`feed_consume`/`fallen_forced`; main `fallen_feed` fills from shard pickups while fallen await → next ambient spawn forces the visit and resets; sudden tell phase `FALLEN_TELL_DUR` 1.2 + BossBase `begin_fallen_tell`/`is_tell_phase`/`tell_frac`/`tell_ring_radius` (pauses movement/attacks, edge slide-in, ends into fight), main pulses gold closing rings; 3-D crown rig via `fallen_crown` meta (`world3d._build_fallen_crown`, spin/hover/emission, hidden in wireframe, cleanup); slot policy `FALLEN_REVISIT_CONVERTS_SLOT` false (revisit never consumes/converts boss cadence).
   - **N3**: crystal field + ion storm sky families (`SKY_FAMILY` 10 entries keeps 0 aurora / 1 pulsar, adds crystal 2/6/9 + ion 4/7); `_crystals` / `_ion` nodes built in `_build_sky_extras`, tinted col_b/col_a, deterministic animation, wireframe hide/restore.
   - **N4**: 3 procedural floor families (`FLOOR_PROC_THEMES`: `circuit_plate`, `hex_basalt`, `ion_ice`) generated in code (128×128 albedo cached `_proc_floor_tex`), placed in regions 3..9 (CC0 stays 0..2), 35% col_b tint, `none`/`floor_skin` intact.
   - **N9 v2**: hull traits in `Game.SHIP_HULLS` (LATTICE balanced; MERKABA speed ×1.08 / hover drain ×0.88; THORN speed ×0.96 / dmg ×1.12 / shield -1) + `hull_traits`/`hull_trait`/`hull_trait_summary`; player `hull_speed_mult`/`hull_dmg_mult`/`hull_thrust_drain_mult`/`hull_shield_bonus`/`apply_hull_swap` wired into `speed_mult`/`dmg_mult`/hover drain; `Meta.recompute` adds hull shield trait and `apply_to_player` sets hull first; HUD hull picker trait line; mid-run F6 cycle / `main.swap_ship_hull(id)` rebuilds 3-D proxy, recomputes stats, updates `Meta.ship_hull`, clamps hp, toast + FX.
   - New tests: `tests/_test_s3b_world.gd`, `_test_s3b_music.gd`, `_test_s3b_n2.gd`, `_test_s3b_hulls.gd`, `_test_s3b_main.gd` (+ `.gd.uid` for all 5, `.import` for the 8 new c wavs). Updated `tests/_test_s2_main.gd` heat hook check and `tests/_test_s2_entities.gd` drain wiring check (hull drain multiplier). Editor rescan exited with a segfault after writing all missing uid/import files (files verified present; tests all green).
   - Review pass (2026-12-17): moved `begin_fallen_tell()` after `place_at` so edge spawns slide in during the tell (placed champions hold their post); cut unused procedural roughness maps (`_proc_floor_map` now returns one cached albedo ImageTexture); dropped the dead no-hit input from `skill_factor` (combo 45% / lives 20% / grazes 35%); removed trait summary duplication from hull `desc` (HUD shows `hull_trait_summary` separately); made `Game.hull_trait` allocation-free (no copy per hot-path call); `_apply` now syncs `region_idx` and re-applies wireframe hiding so sky extras stay hidden on region change under wireframe; added slide and wireframe-region checks; full sweep 102/102.
   - Not checked: new N3 crystal/ion skies, N4 procedural floor skins, N2 crown/tell visuals, N9 HUD trait line and mid-run swap FX not viewed live; N1(b/c/d) audio, skill-adaptive heat ramp and phase-3 boss themes not ear-checked; user data restored by test snapshots (new main test snapshots `.save/.bak/.tmp`).
S2. **ROADMAP §2 system list COMPLETE headless (2026-12-17) — `tests/_test_s2_world|audio|entities|main.gd`, sweep 97/97**:
   - #25 cage distance LOD (`CAGE_LOD_DIST` 680 px, bosses/bulwarks keep cages) + wireframe/perf toggle (`F4`, `main.toggle_wireframe`).
   - #26 boss FOV kick (`boss_fov_kick`, called on boss entrance + phase >=2) + idle camera breathing (`idle_breath`, both camera paths).
   - #27 budget-aware particle presets: `particle_budget_for_fps` (1.0/0.7/0.45 at 55/40 fps), smoothed FPS, deterministic `budget_count`/`budget_take` on sparks/trails/particles (no RNG; headless keeps full budget for count-pinned tests).
   - #28 region hazard props (`REGION_PROPS` ×10, 8 slots, 3-D scenery) + wormhole background tint (`warp_bg_tint` + 2-D `warp_tint` fallback).
   - #29 damage vignette pulse (lost life + overshield absorb, red vignette texture) + boss-phase chromatic kick (`bullet_time.gdshader` `chroma` uniform driven by `boss_phase_kick`).
   - #30 shop acts + forge rows split into `shop_ui.gd` (main keeps thin `_handle_shop_acts`/`_forge_rows` delegates; settings already split) + F10 minimal-HUD toggle (`minimal_hud`).
   - #31 positional pan (`Sfx.pan_for_x`/`panned`, `main.play_sound(..., pan)`, `play_sound_at` for world hits/parry) + UI family `ui_hover`/`ui_click` wired in pause/hangar/shop/hull menus; sfx dict now 24 (pins bumped in `_test_audio`, `_test_n5_n10`, `_test_sfxvar`).
   - #32 verified already done (`res://music.wav` full region-0 score as movement 0; old handmade archived).
   - #33 asymmetric heat ramp `HEAT_ATTACK` 1.1 / `HEAT_RELEASE` 2.4 (`heat_step`, hooked in `_update_music_heat`).
   - #34 SFX sidechain duck (`AudioBus.sfx_duck_curve`/`sfx_bus_db`, `main.duck_sfx` + `_update_sfx_duck`, triggered on boss entrance/phase >=2; honours SFX slider).
   - #35 thruster air-control tuning (`air_control_mult`/`air_drag`), region-tinted plume (`plume_tint`/`sync_plume_tint` + hover sparks), fuel-saver mastery rank (per-run xp 0/120/300, drain ×1.0/0.88/0.76).
   - #36 singularity infall audio (`Sfx.hole_infall`, `BlackHole.should_play_infall` every 42 ticks) + entity stretch streaks (`stretch_amount`) + Meta row `graviton` GRAVITON LENS (max 3, base 60, +10% radius/rank; `Meta.hole_pull_mult`; `_test_economy` band still passes). Flee AI already done; #8 stale parry line marked DONE.
   - `.gd.uid` generated for `shop_ui.gd` + 4 new tests. No user saves written by new tests; user data untouched.
   - Not checked: F4 wireframe / F10 minimal HUD / region props / warp tint / damage vignette / chromatic kick / FOV+breathing not viewed live; heat ramp, SFX duck and stereo pan not ear-checked; shop split keeps HUD draw in `hud.gd` (pinned by `_test_shopbuild.gd`).
D2W3. **D2 owed windowed checks DONE (2026-12-17) — F3, F7, CHALLENGE RULES OK live**:
   windowed Godot MCP pass (editor `--editor --path c:/wave-game -- --mcp-server`,
   runtime `res://main.tscn`), closed after. User data backed up first and restored
   after (106 files, recursive diff clean). Screenshots moved to
   `/tmp/wave_mcp_checks/d2` (`d2_challenge.png`, `d2_challenge_on.png`,
   `d2_f3_boss.png`, `d2_f7_warp4.png`).
   - CHALLENGE RULES screen (title -> CHALLENGE RULES) OK: 5 rule rows (ONE LIFE /
     HORDE / VOLATILE / FAMINE / NO CHRONO) with descriptions and OFF state, selected
     row band + cyan diamond, footer `W/S select  SPACE toggle  ESC back`, summary
     `NO RULES ACTIVE`. Toggled HORDE: row turns amber, state ON, summary
     `1 ACTIVE: HORDE  +15% ESSENCE`; toggled back OFF; ESC returns to title. Cleared
     all challenge rules after the check.
   - F3 boss top bar OK: forced boss trigger in a live run -> SOLSTICE spawned; top
     centre shows boss name `SOLSTICE` + magenta bar, wave track pips / `LV 1` sit
     above; the run-track BOSS charge row is hidden (`hud.run_track_show_boss_bar()`
     false) and nothing overlaps the boss name or bar.
   - F7 wormhole fuel toast OK: NOVA BURST unlocked, fuel cell pickup gives toast
     `+1 NOVA BURST CELLS` at (0.865, 0.685, 1.0) (brightened violet); shown over the
     black wormhole blackout screen it is readable (pale violet on black).
   - Not checked: real-controller gamepad test; windowed glance at the F9–F12 fixes
     (headless only, `D2W2`).
D2W2. **D2 walk findings F9–F12 FIXED headless (2026-12-17) — `tests/_test_d2walk2.gd`, sweep 93/93**:
   - F9 (decision: preserve) title HANGAR purchases now carry into the next run:
     `main._select_option("new_game")` no longer calls `Meta.new_game()`; title
     NEW GAME starts a new run with the current profile (essence, ranks, weapons,
     fuel, nuke stock, hull, tutorial seen, overclock tokens armed + spent at
     run start). Fresh launch is still zero (`Meta._ready`); pause menu NEW GAME
     ("abandon this run and start fresh") still calls `Meta.new_game()` and
     wipes to a fresh profile. Title NEW GAME subtitle now reads
     `start a new run  -  keeps essence + upgrades`. `Meta.new_game()` itself is
     unchanged (existing unit tests keep passing).
   - F10 `main.start_game()` resets `hangar_from_title = false`; also cleared
     when H opens the bay mid-run and when BACK/ESC leaves the title hangar.
     Mid-run H after any title-HANGAR visit now opens the live bay (RESUME / SAVE,
     ESC resumes the run).
   - F11 `hud._draw_menu_hull` draws the cursor from `game.hull_menu_index`
     (amber border + left diamond when not the equipped row; never hides the
     cyan ACTIVE frame / green ACTIVE tag on `Meta.ship_hull`).
   - F12 new pure helper `hud.toast_y()`: 34 above the logo in `menu` / `hangar`
     screens (shop purchase toasts no longer cover SACRED GEOMETRY); gameplay
     keeps 66 / 82 / 104 below the run track and boss bars.
   - Docs: meta.gd save-model and tut_seen comments updated to match.
D2W. **D2 live walk — second windowed pass DONE (2026-12-17); new findings F9–F12 OPEN**:
   windowed Godot MCP pass (editor started with `-- --mcp-server`, closed after).
   User saves/settings/keybinds/records backed up first and restored
   byte-identical after (sha256 diff clean, no extra files).
   - Walked live and OK:
     * Title 10-row layout fits; HINT CARDS re-read screen: 6 rows, READ shows
       the card body, unseen rows show NOT MET YET, W/S moves selection, ESC
       returns to title (READ/NOT MET YET checked with 2 seeded seen ids).
     * Title HANGAR -> HULLS picker: 3 frames with live previews; CONFIRM equips
       (ACTIVE + border move LATTICE -> MERKABA -> LATTICE). Finding F11: the
       W/S cursor is not drawn (`hull_menu_index` unused in `_draw_menu_hull`).
     * Title HANGAR -> UPGRADES -> ARSENAL: OVERCLOCK TOKEN row shows
       `harder foes, +25% essence each · stock 0`, 3 stock pips, `BUY 250`.
       Bought live: essence 500 -> 250 (walk seeded 500, starting save had 0),
       stock 0 -> 1, toast `OVERCLOCK TOKEN STOCKED 1/3 - armed on your next
       run`; title OVERCLOCK desc shows `OFF · standard · 1 token next run`.
       Finding F12: that toast overlaps the SACRED GEOMETRY logo.
     * NEW GAME double-confirm -> tutorial ask card (looked right) -> NO; run
       starts. Finding F9: `Meta.new_game()` wiped the title-HANGAR token
       (1 -> 0), essence and hull, so no `OVERCLOCK x1 ARMED` toast and
       `Game.overclock_tokens` stayed 0; the only start path from title
       defeats the title-HANGAR ARSENAL/HULLS purchases (`_test_overclock`
       asserts new_game clears stock, so decide preserve vs warn/disable).
     * F1 windowed OK: 3 AEGIS pips + 2 overshield hexes (5 total), SLAM label
       and recharge bar clear of the last hex.
     * Thruster hop SPACE: air_t 0.15 / air_h 64.95 mid-hop, landed clean
       (mid-hop screenshot shows lift + takeoff ring).
     * Mid-run H (hangar): Finding F10: after a title-HANGAR visit,
       `hangar_from_title` stays true through `start_game()`, so H opened the
       title-style hangar (BACK / HULLS / EQUIPMENT / ..., no RESUME/SAVE, ESC
       left the run for the title, F6 hid the HUD). With the flag cleared:
       RESUME RUN / SAVE GAME / EQUIPMENT / WEAPONS / UPGRADES / REFUND ALL and
       ESC resumes the run.
     * EQUIPMENT loadout screen: 3 empty slots (LV1, no mods unlocked), no
       active synergies, build locker, footer keys - layout clean.
     * WEAPONS screen (seeded NOVA BURST unlock for the walk): DEFAULT BLASTER
       + NOVA BURST rows; W/S select, CONFIRM equips and pushes to the live
       player. Secondary fire E tap: 6 nova bullets, cells 20 -> 19, HUD line
       `WEAPON NOVA BURST [RB / E] x19`; second tap via pad RB: cells 19 -> 18.
     * Pause ESC: footer `ESC / P / START resume   F11 fullscreen` (F4+F5 OK).
       Settings overlay: 13 rows fit, CONTROLS desc not clipped, footer below
       (F2 OK). INPUT PROFILE cycles MOUSE+KB -> KEYBOARD -> GAMEPAD; pad
       footer switches to pad labels; CONTROLS page in GAMEPAD profile shows
       pad-first names (LSTICK/D-PAD moves, RT/LMB fire, RB/E secondary,
       A/SPACE thruster, START/ESC/P pause, B/H/ESC/P/BKSP back, F11
       fullscreen, RESTORE DEFAULTS).
     * Simulated pad buttons: RB fired the secondary volley, START paused, B
       resumed. Pad A hop did NOT register: an injected joypad event is not a
       connected pad, so polled `Controls.just_pressed("thruster")` sees no
       device. Real-controller test still owed for pad move/A hop/RT charge.
     * F6 windowed OK: after forcing game over -> title -> HANGAR -> WEAPONS /
       UPGRADES with a live player, no stale run HUD draws behind the panels.
     * F8 windowed OK: hold LMB -> charging true, charge 1.0 at 1.15 s, wind-up
       shows growing nose orb + clean ring/motes; release fires 1 charged
       bullet with rings/sparks, no stacked rectangle column.
   - Not walked this pass: F3 boss top bar and F7 wormhole fuel toast (no boss
     fight / wormhole hit), CHALLENGE RULES screen in a window.
   - Tests/sweep: no code changed this pass; headless sweep last run 92/92.
## SESSION LOG — 2026-12-16 (newest first)
D2F. **D2 fix list F1–F8 DONE (2026-12-16)**:
   - `hud.gd` F1: `AEGIS_HEX_X0` 90 / `AEGIS_HEX_STEP` 18 / `AEGIS_HEX_R` 6.5 /
     `SLAM_LABEL_W` 34 / `AEGIS_BAR_GAP` 44 + pure `aegis_row_layout(shield_max,
     overshield)`; overshield hexes now stack right after the shield pips
     (`AEGIS_HEX_X0 + (shield_max + i) * STEP`); SLAM label and recharge bar
     draw at `slam_x` (last hex right edge + 9.5) and `bar_x` (slam + 44), so
     3+ pips / overshield never cover "SL" or the bar (old formulas removed).
   - `settings_ui.gd` F2: `ROW_Y0` 220 / `DESC_W` 560 + pure
     `settings_row_layout(n)` (row_h 34 at 13 rows: footer_y 674 < 720, last
     desc bottom 646 < footer 674); draw_settings uses the layout helper, the
     description column widened 340 -> 560 px (CONTROLS blurb no longer clips)
     and the footer baseline comes from the layout.
   - `hud.gd` F3: `run_track_show_boss_bar()` (= boss null and boss2 null);
     the run-track BOSS label + charge bar now draw only when it is true, so a
     boss name at y44 never collides with the y38..46 charge row (the old
     gold-flicker branch is gone since the row is hidden during fights).
   - `hud.gd` F4: pause footer now `"%s  resume      %s  fullscreen" %
     [Controls.binding_names("pause"), Controls.key_label("fullscreen")]` ->
     `ESC / P  resume      F11  fullscreen` (old ESC/ESC ternary removed).
   - `controls.gd` F5: `KEY_NAMES` adds F1–F12 (`F11` instead of `KEY 4194342`
     in pause footer + CONTROLS page).
   - `hud.gd` F6: `hangar_shows_game(has_player, from_title)` helper; both
     `_draw` hangar branch and `_draw_hangar` skip the frozen run HUD when the
     hangar was opened from the title (`hangar_from_title`).
   - `main.gd` F7: `fuel_toast_color(base)` = base.lerp(WHITE, 0.55); fuel
     pickup toast uses it so dark weapon hues (e.g. NOVA BURST) read on the
     black wormhole screen; the pickup ring keeps the true hue.
   - `main.gd` + `player.gd` F8: charge wind-up motes cut from 6 every 4 ticks
     to 3 every 8 ticks at radius 18 + 10*charge, size 2.8 (`spawn_converge`
     gains an optional size param, default 4.0); `fire_charge` launches with
     `_muzzle_fx` blaster 1.8 + 4 cone sparks + 2 clean rings (9 px white +
     15 px gold) instead of a 10-spark flat-quad cone.
   - Tests: NEW `tests/_test_d2fixes.gd` (ALL PASS): F1 layout math vs overlap
     for 1-5 pips x 0-3 overshield + source wiring; F2 13-row layout/footer/
     desc checks + source; F3 helper with/without boss/boss2; F4 ESC/P names +
     footer source; F5 F1–F12 binding names; F6 hangar helper truth table +
     call sites; F7 lifted colour math + wiring; F8 live fire_charge = 8
     sparks + 2 rings + 1 charge bullet, converge size override, cadence source.
     Snapshots + restores user:// saves.
   - Full headless sweep via `py tools/sweep.py`: **92/92 passed** (229.6s).
   - Windowed re-check of F1–F8 still owed (MCP pass); rest of D2 walk open.
T20. **Roadmap §2 Tier 3 walk — #24 custom challenge rules DONE (2026-12-16);
   #24 CLOSED — Tier 3 ALL CLOSED**:
   - `game_constants.gd`: `CHALLENGE_RULES` 5 rows (one_life ONE LIFE "start
     with 1 life and no continues"; horde HORDE spawn_rate 1.35; volatile
     VOLATILE enemy_speed 1.25 + bullet_speed 1.25; famine FAMINE no drops;
     no_chrono NO CHRONO chrono locked; each name/desc/color/mults) +
     `CHALLENGE_ESSENCE_BONUS` 0.15, `challenge_rules` active id array;
     helpers `challenge_valid`, `challenge_active`, `challenge_toggle` (junk
     -> false, returns new state), `challenge_clear`, `challenge_count`,
     `challenge_mult(key)`, `challenge_essence_bonus()` (1 + 0.15 x count),
     `challenge_names`, `challenge_summary` ("none" or comma-joined),
     `challenge_intro` ("CHALLENGE: ... - +N% ESSENCE" or ""); `total_mult`
     now folds `challenge_mult(key)` and multiplies essence by the bonus.
     Default active list is empty, so all existing multipliers stay neutral.
   - `main.gd`: `challenge_index`; `title_options` gains "challenge" before
     "settings"; `_select_option("challenge")` opens `menu_mode "challenge"`
     at row 0; `_handle_challenge_acts` (UP/DOWN wrap, CONFIRM/RIGHT toggles,
     BACK returns to title); list registry `challenge` (index/select/confirm);
     `start_game` forces `lives = 1` + `continues = 0` under one_life, shows
     `Game.challenge_intro()` toast when rules are active; `_end_game` skips
     paid continue under one_life (`_game_over` directly); `_process` locks
     `chrono_on = false` under no_chrono and shows "CHRONO LOCKED - NO CHRONO
     CHALLENGE" on a chrono press; `_spawn_drop` returns null under famine.
   - `hud.gd`: menu dispatch `menu_mode "challenge"` -> `_draw_challenge`
     (title, bonus subtitle, 5 rows with name/desc/ON-OFF/color bar, hot rects
     list `challenge`, summary line `N ACTIVE: ... +N% ESSENCE`, footer keys);
     title row CHALLENGE RULES + desc `no rules active` / `N active: ...`;
     title list re-laid out to 10 rows (`_draw_option_rows` y0 200, row_h 38).
   - Tests: NEW `tests/_test_challenges.gd` (ALL PASS): table shape/ids,
     helpers defaults/toggle/junk/order/clear/summary/intro, rule mults +
     total_mult folding with hard/hyper/overclock/counter/NG+, title screen
     open/nav/mouse/toggle/back/_menu_back, one_life start override with meta
     ranks + `_end_game` gameover vs normal continue offer, famine drop null
     vs normal PowerUp, no_chrono `_process` drops toggle vs normal keeps,
     run-start challenge toast, source wiring; snapshots + restores all
     user:// saves, temp records file.
   - Full headless sweep via `py tools/sweep.py`: **91/91 passed** (227.1s).
   - §2 Tier 3 NOW ALL CLOSED (#20-#24); no open Tier 3 items remain.
T19. **Roadmap §2 Tier 3 walk — #23 end-of-run summary with sparkline + PB
   toast DONE (2026-12-16); #23 CLOSED**:
   - `main.gd`: `RUN_HIST_MAX` 80 / `RUN_HIST_STEP` 60 / `PB_TOAST_DUR` 3.2;
     `score_hist: Array[int]`, `run_seconds`, `last_run_summary`, `last_run_pb`,
     `pb_toast_text`/`_t`/`_dur`, `run_prev_best`, `pb_crossed`;
     `_note_run_sample()` appends clamped score, halves history past MAX so the
     graph still spans the whole run; `_step_play_tick()` (called from
     `step_game` in place of the play_tick block) adds 1 s + sample + playtime
     stat every 60 fixed steps; `_build_run_summary(prev_best, new_pb)` in
     `_game_over` (score, prev_best, new_pb, pb_margin, kills, bosses, shards,
     essence, wave=max(level, peak), time, combo, unlocks, hist copy);
     `_game_over` appends the final score, resets stale `new_record`/PB flags,
     arms the toast + margin when `score > prev_best`, saves `last_run_summary`;
     `_decay_pb_toast(delta)` called from `_process`; `register_kill` fires one
     live golden toast when score passes `run_prev_best`; `start_game` clears
     hist/time/summary/PB and loads `run_prev_best` from `hud.load_high_score()`.
   - `hud.gd`: pure `run_summary_rows(sum)` (8 rows: KILLS, BOSSES, WAVE,
     SHARDS, ESSENCE, TIME m:ss, BEST CHAIN, NEW ACHIEVEMENTS); pure
     `sparkline_points(rect, hist)` (empty/single/flat map to left/mid/centre)
     + `_draw_sparkline` (grid, glow polyline, end diamond, LOW/HIGH label);
     `_draw_gameover` redesigned: title y92, score y166, animated PB toast pill
     under the title (slide in + fade), 940×326 RUN SUMMARY panel (2-column
     stats grid left, TOTAL/BEST SCORE, SCORE OVER TIME graph right with
     LOW/HIGH + 0:00/time labels), controls + mouse buttons y552..648; fallback
     dict when `last_run_summary` is empty.
   - Tests: NEW `tests/_test_runsummary.gd` (ALL PASS): start_game resets;
     59/60-step clock; sample append; compression size/ends/cap; gameover
     summary first run PB fields + rows formatting + sparkline mapping (empty,
     single, flat, rising, summary hist); PB toast timer decay/floor; lower
     run clears record/toast and margin 0; higher run sets prev_best/margin/
     toast text; live crossing toast fires once and does not repeat; source
     wiring checks; snapshots + restores all user:// saves and uses temp
     records file.
   - Full headless sweep via `py tools/sweep.py`: first run 89/90 (`_test_shield`
     known deflect flake, passes standalone), rerun **90/90 passed** (~226s).
   - Next open Tier 3 item: #24 custom challenge rules.
T18. **Roadmap §2 Tier 3 walk — #22 shop rotating stock / sale rows + build
   slot-locker DONE (2026-12-16); #22 CLOSED**:
   - `meta.gd`: #22 rotating stock: `SALE_COUNT` 3, `SALE_DISCOUNT_PCT` 25,
     `SHOP_REROLL_PRICE` 40, `SHOP_ROTATION_MAX` 99999, saved `shop_rotation`;
     pure `rotation_offers(rot := -1)` (deterministic LCG pick of 3 distinct
     valid upgrade ids), `rotation_has(id, rot)`, `sale_price(id)` = `(base *
     75 + 99) / 100` on sale rows else `cost_of(id)`; `can_buy_shop` /
     `buy_shop` (sale-aware, base `buy` untouched); `reroll_shop()` spends 40
     and advances the rotation. Build slot-locker: `BUILD_SLOTS` 3,
     `BUILD_MAX_MODS` 4, saved `builds`; `_ensure_builds()`, `_norm_build()`,
     `build_slot(i)`, `build_slot_filled(i)`, `save_build(i, loadout)` (junk
     dropped, padded to 4, empty refused), `apply_build(i, p)` (fills
     `equip_slots()`, keeps only unlocked mods, 4th slot only with core).
     `new_game` resets both; `_capture`/`_apply` ride saves with junk clamps
     (rotation 0..MAX, builds 3 slots x 4, junk/non-lists dropped);
     `diagnose_save` knows both fields + reports range/malformed findings.
   - `main.gd`: `build_index`; `_select_option("loadout")` resets it 0;
     `_handle_loadout_acts`: confirm -> `apply_build` + `_apply_loadout_stats()`
     + "BUILD n LOADED", delete -> `save_build` + "BUILD n LOCKED", phase ->
     select next build slot; mouse registry `builds` (index/select/confirm).
     Shop: `n` +3 arsenal rows; upgrade rows buy via `Meta.buy_shop(id)`;
     ARSENAL ai 0 NUKE / 1 OVERCLOCK / 2 REROLL (`Meta.reroll_shop()` +
     "SHOP STOCK ROTATED" toast).
   - `hud.gd`: `_draw_menu_shop` header line `ROTATING STOCK · rotation N ·
     3 SALE ROWS -25%`, sale rows show `SALE <price>` + `SALE -25%` tail,
     affordability via `can_buy_shop`; new `REROLL STOCK` row at base+2;
     `arsenal_n` 3. `_draw_menu_loadout`: layout shifted up (slots y 180),
     3 build boxes (`BUILD n`, first-word mod list or EMPTY, selected border,
     hot rect list `builds`), controls line (X lock / SPACE load / Q select).
   - Tests: NEW `tests/_test_shopbuild.gd` (ALL PASS): constants; offers size/
     validity/determinism/variety/default; sale price formula + non-sale pins;
     sale buy path vs base `buy`; maxed/gated refusals; reroll spend/advance/
     broke; live sale row buy + REROLL row routing + nav wrap + broke reroll;
     rotation save/junk clamp/diagnose clean + junk; builds fresh/bad index/
     normalize/overflow/empty refuse/overwrite; apply_build restore, unlock
     filter, 4th-slot gate; live loadout screen lock/load/stats clamp/phase
     wrap/empty deny/mouse registry; builds save round-trip + junk restore +
     truncation; new_game resets; source wiring.
   - Full headless sweep via `py tools/sweep.py`: **89/89 passed** (~223s).
   - Next open Tier 3 item: #23 end-of-run summary / PB toast.
T17. **Roadmap §2 Tier 3 walk — #21 powerup drops (orbital drone / static
   field + tier visual variants) DONE (2026-12-16); #21 CLOSED**:
   - `game_constants.gd`: `ORBITAL_DRONE_DUR` 12 / `ORBITAL_DRONE_MAX` 60 /
     `ORBITAL_DRONE_RADIUS` 52 / `ORBITAL_DRONE_EVERY` 24 /
     `ORBITAL_DRONE_SPIN` 0.055 / `ORBITAL_DRONE_DMG` 1 /
     `ORBITAL_DRONE_COLOR` cyan; `FIELD_DUR` 10 / `FIELD_MAX` 60 /
     `FIELD_RADIUS` 96 / `FIELD_TICK_EVERY` 15 / `FIELD_TICK_DMG` 1 /
     `FIELD_COLOR` lime.
   - `powerup.gd`: new types `drone` (label D, ico, fast tumble) and `field`
     (label F, stellated, slow aura tumble); tier visual variants
     `TIER_RINGS [0,1,2,3]` / `TIER_PIPS [0,1,2,4]` / `TIER_RAYS [0,0,4,8]` /
     `TIER_SCALE [1.0,1.06,1.12,1.2]` + `tier_index()`/`tier_rings()`/
     `tier_pips()`/`tier_rays()`/`tier_scale()`/`tier_visual_spec()`; 2-D
     `_draw` draws stacked rings + orbiting pips + epic rays; `entity_visual`
     passes `scale` to the 3-D proxy.
   - `main.gd`: state `drone_t`/`drone_angle`/`drone_fire_cd`/`drone_fire_total`
     and `field_t`/`field_tick`/`field_zap_total` (reset in `start_game`);
     `drone_active()`, `field_active()`, `orbital_drone_pos()`;
     `_decay_superpowers(delta)` in `_process` (play only, expiry clears
     cooldown/tick); `_step_superpowers()` in `step_game`: drone orbits, fires
     at `_nearest_target` every `ORBITAL_DRONE_EVERY` fixed steps via
     `add_bullet(..., "normal", ORBITAL_DRONE_DMG)` (fixed dmg 1), field ticks
     every `FIELD_TICK_EVERY` steps through `_field_pulse()` (enemies inside
     radius take `check_hit`, kills `register_kill(10, ...)` + ring; bosses in
     reach take `check_hit(pos, dmg)`; hostile shots inside ring vaporised).
     `_grant_powerup` branches: timers add `DUR * mult` seconds (tier scales
     duration), repeat pickups extend, capped at MAX, toast + ring + chime;
     kill drops 2% each (`_spawn_drop("drone"/"field", e.position)`); boss
     bounty `btypes` includes both.
   - `player.gd`: `_draw` draws the static field ring (radius `FIELD_RADIUS`,
     pulse) and the orbiting drone (at `game.orbital_drone_pos() - position`)
     while active.
   - Tests: NEW `tests/_test_superdrops.gd` (ALL PASS): constants, type colours/
     labels/spins, tier tables + helpers + clamp + distinct specs + proxy
     scale, grant timers/tier scaling/extend/cap/toasts, play-only decay +
     expiry resets, live drone cadence (no-target, fire on first step, fixed
     dmg 1, aim at nearest, start at drone pos, orbit angle, 23 steps idle +
     24th fires, timer 0 silent), live field (14 steps no tick, 15th bites
     inside enemy/bullet, outside untouched, kill registers score, timer 0
     frozen), `start_game` reset, source wiring.
   - Full headless sweep via `py tools/sweep.py`: first run **87/88** with only
     the known rare `_test_shield` deflect flake (standalone 2/3 clean);
     rerun **88/88 passed** (~217s).
   - Next open Tier 3 item: #22 shop rotating stock / slot-locker.
T16. **Roadmap §2 Tier 3 walk — #20 essence shards (LODESTONE rank +
   pickup streak) DONE (2026-12-16); #20 CLOSED**:
   - `meta.gd`: new `UPGRADES` row at the end: `{"id": "lodestone", "name":
     "LODESTONE", "desc": "+25% shard pickup radius", "max": 3, "base": 50}`
     (costs 50/200/450 = 700; catalog total ~18.8k). `recompute` sets
     `p.shard_pickup_mult = 1.0 + 0.25 * rank_of("lodestone")`.
   - `player.gd`: `SHARD_PICKUP_RADIUS := 32.0`, `shard_pickup_mult := 1.0`,
     `shard_collect_radius()` = 32 * mult.
   - `essence_shard.gd`: `check_collect(p, radius := 32.0)` (default keeps old
     behaviour). `main.gd` shard loop calls
     `s.check_collect(player.position, player.shard_collect_radius())`.
   - `game_constants.gd`: `SHARD_STREAK_WINDOW` 0.75 s, `SHARD_STREAK_STEP` 5,
     `SHARD_STREAK_BONUS` 0.10, `SHARD_STREAK_MAX_TIER` 3.
   - `main.gd`: `shard_streak` / `shard_streak_t` / `shard_streak_best` (reset in
     `start_game`), `shard_streak_tier()` (streak / 5 capped at 3),
     `shard_streak_bonus_mult()` (1 + 0.10 * tier), `_note_shard_pickup()`
     (extend if timer > 0 else start at 1, reset timer, track best),
     `_decay_shard_streak(delta)` (play only; expiry resets streak to 0, called
     next to boss-card decay). `_collect_shard(s, streak_ok := true)`: touched
     in-play pickups note the streak; bonus uses integer percent ceil math
     `(base_val * pct + 99) / 100` (float ceil jumped due to 1.1-1.0 error) and
     pays only from tier 1; ring/sparks go gold once tier >= 1. `_sweep_pickups`
     and `_absorb_pickups` pass `false` so warp/sweep payouts never touch it.
   - Tests: NEW `tests/_test_shardboost.gd` (ALL PASS): LODESTONE catalog row /
     buy curve / refund, recompute mult + radius per rank 0-3, apply_to_player,
     `check_collect` radius parameter, live shard loop miss at 38px rank 0 /
     grab at rank 1, save round trip + junk rank 99 dropped; streak constants,
     pickups 1-4 plain, 5th tier 1 +10%, 10th tier 2 +20%, 15th tier 3 +30%,
     20th capped, decay/expiry in play only, best keeps, skip flag + `_sweep_pickups`
     6-shard plain + warp_t>0 plain, back in play bonus resumes, `start_game`
     reset, source wiring.
   - Full headless sweep via `py tools/sweep.py`: **87/87 passed** (~213s).
   - Next open Tier 3 item: #21 powerup drops (new types / tier visuals).
T15. **Roadmap §2 Tier 2 walk — #19 Hyper density patterns DONE (2026-12-16);
   #19 CLOSED — Tier 2 ALL CLOSED**:
   - `game_constants.gd`: `HYPER_ECHO_EXTRA` 2, `HYPER_ECHO_SPREAD` 0.16,
     `HYPER_ECHO_SPEED` 0.88, `HYPER_RING_EVERY` 24, `HYPER_RING_COUNT` 8,
     `HYPER_RING_SPEED` 0.80.
   - `main.gd`: `hyper_shot_count` (reset in `start_game`); `spawn_enemy_bullet`
     dispatches on `Game.mode == "hyper"` to `_spawn_hyper_pattern` (base bullet
     + 2 alternating flanking echoes at ±`HYPER_ECHO_SPREAD`, 0.88× speed, same
     homing/life; every 24th shot blooms an 8-way radial ring at 0.80× speed,
     homing 0, life floored at 180; zero-velocity shots stay single) else the
     old body moved to `_add_enemy_bullet` (one bullet, unchanged). Every
     enemy shooter + boss already calls `spawn_enemy_bullet`, so the layer
     covers all their shots.
   - Tests: NEW `tests/_test_hyperdensity.gd` (ALL PASS): constants; standard
     mode single bullet + counter untouched (also under hard); hyper echo fan
     count/speeds/angles/homing/life; stationary shot single; 23 shots = 69
     bullets no ring, 24th adds 11 (3+8) and ring has 8 evenly spaced angles +
     homing 0, 25th back to 3; switch to standard stays single; `start_game`
     resets the counter; source wiring for dispatch/helper/ring/reset and all
     shooters; restores `Game.mode`/`overclock`/`difficulty`.
   - Full headless sweep via `py tools/sweep.py`: **86/86 passed** (~213s).
   - §2 Tier 2 complete (#15–#19). Next walk target: §2 Tier 3 open items
     (#20 essence shards magnet-radius rank / pickup streak, #21 powerup new
     types, #22 shop rotating stock / slot-locker, #23 end-of-run summary /
     PB toast, #24 custom challenge rules).
T14. **Roadmap §2 Tier 2 walk — #17 soft dynamic difficulty band + pacing
   debug overlay DONE (2026-12-16); #17 CLOSED**:
   - `game_constants.gd`: `DDA_MIN` 0.90, `DDA_MAX` 1.10, `DDA_KILL_STEP`
     25, `DDA_RISE` 0.01, `DDA_BOSS_RISE` 0.03, `DDA_LIFE_DROP` 0.06.
   - `main.gd`: `dda_rating` (starts 1.0) + `dda_kill_count`; `dda_hp_mult()`
     and `dda_spawn_mult()` (both clamp to the band), `spawn_interval_steps()`
     (level base × `total_mult("spawn_rate")` ÷ `dda_spawn_mult()`, floored
     to 1), `_dda_reset()`, `_dda_note_kill()` (every 25th kill +0.01),
     `_dda_note_life_lost()` (−0.06), `_dda_note_boss_kill()` (+0.03).
     Hooks: `register_kill` -> `_dda_note_kill`; `_lose_life` -> life drop;
     both boss death blocks -> boss rise; `start_game` -> `_dda_reset`.
     Effects: `_spawn_of` regular-enemy hp × `dda_hp_mult()`; ambient drip and
     escort timers use `spawn_interval_steps()`. Boss hp, drops, score untouched.
   - Pacing debug overlay: `pacing_debug` bool (off by default), F3 toggles it
     in `_unhandled_input` (before tutorial swallow, ignored on echo),
     `toggle_pacing_debug()`, `pacing_debug_lines()` (title; wave/score/next
     boss/bosses; enemies/shots/lives/time; dda/hp/spawn rate/interval;
     director/setpiece/world speed).
   - `hud.gd`: `_draw_pacing_debug()` called at the end of `_draw_game()`: dark
     panel top-left under the run track with the readout lines.
   - Tests: NEW `tests/_test_pacingband.gd` (ALL PASS): constants, fresh state,
     neutral interval + hi/lo band interval math, kill-step / boss-rise /
     life-drop movement + clamps, chaser hp response at ±band (player level 61
     so rounding doesn't hide it), `start_game` reset, `register_kill` and
     `_lose_life` hooks, live boss death hook via `step_game`, overlay toggle +
     lines + F3 press/echo handling, source wiring. `_test_pacing.gd` and
     `_test_bosscine.gd` still green.
   - Full headless sweep via `py tools/sweep.py`: **85/85 passed** (~210s).
   - Next open Tier 2 item: #19 Hyper density patterns.
T13. **Roadmap §2 Tier 2 walk — #16 boss death cinematic beat + entrance
   name-card DONE (2026-12-16); #16 CLOSED**:
   - `game_constants.gd`: `BOSS_DEATH_SLOW_DUR` 0.30, `BOSS_DEATH_SLOW_SCALE`
     0.35, `BOSS_DEATH_SHARDS` 14, `BOSS_DEATH_SHARD_VALUE` 5,
     `BOSS_DEATH_SHARD_SPREAD` 95.0, `BOSS_CARD_DUR` 2.4.
   - `main.gd`: death beat state `boss_cine_t` / `boss_cine_count`;
     `boss_cine_active()` (state "game" only), `_boss_death_beat(pos, weapon)`
     (sets timer to max(now, DUR), count +1, shard burst + 2 rings + sparks +
     3-D flash light in the weapon hue, refuses outside play),
     `_decay_boss_cine(delta)`; `slowmo_target()` priority now break beat ->
     boss beat -> chrono -> adrenaline -> 1.0; bullet-time blend adds
     `if boss_cine_active(): bt_target = 1.0` (the old pinned blend line stays
     intact for `_test_shieldbreak`). Wired on solo, duo-partner and duo-primary
     boss deaths.
   - Name-card: state `boss_card_name` / `_sub` / `_col` / `_t` / `_dur` /
     `_count`; `_boss_weapon_name(wid)` (BOSS_WEAPONS name, unknown upper);
     `_show_boss_card(name, sub, col, dur := Game.BOSS_CARD_DUR)` (play only,
     count +1); `boss_card_active()`, `boss_card_alpha()` (0 at start, fade in
     first 10%, hold, fade out last 20%, 0 at end), `boss_card_slide()` (0 -> 1
     over first 10%), `_decay_boss_card(delta)` (play only). Boss trigger calls
     it after the WARNING banner: solo "SOLSTICE" / "DROPS TWIN FANG"; duo
     "MERKABA WARDEN & LATTICE TITAN" / "DROPS NOVA BURST + LATTICE BEAM".
   - `hud.gd`: `_draw_boss_card()` called at the end of `_draw_game()`: gold
     glass plate under the boss bars (cy 152, 520x76), gold rules + corner
     diamonds, boss name 30px + drop line 13px, slide-in offset from
     `boss_card_slide()`.
   - Tests: NEW `tests/_test_bosscine.gd` (ALL PASS): constants, weapon-name
     helper, card guards + alpha/slide curves + play-only decay, beat guards +
     shard burst count + slowmo priority matrix + re-trigger max + play-only
     decay, live `step_game` boss triggers (solo + duo cards, solo death,
     duo-partner death without warp, duo-primary death with ceremony), source
     wiring. `_test_shieldbreak.gd` needed no change after keeping its pinned
     blend line.
   - Full headless sweep via `py tools/sweep.py`: **84/84 passed** (~208s).
   - Next open Tier 2 item: #17 soft dynamic difficulty band / pacing overlay.
T12. **Roadmap §2 Tier 2 walk — #15 elite affixes DONE (2026-12-16);
   #15 CLOSED**:
   - `game_constants.gd`: `ELITE_AFFIX_CHANCE` 0.5, `ELITE_AFFIXES` 3 rows
     (frenzy: speed 1.18; vital: hp 1.30; lucky: drop 2.0; each name/desc/
     tint); `roll_elite_affix(force, r)` (valid force pins, garbage -> "",
     r >= chance -> "", else random valid id); `elite_tint(base, kind,
     affix := "")` keeps old 2-arg results and blends the affix tint 0.35.
   - `main.gd`: `elite_affix_force` test hook; `_spawn_of` rolls the affix
     when an elite spawns (`elite_force == ""` natural roll, or
     `elite_affix_force` set — a pinned elite_force alone keeps exact B6
     stats), stamps meta `elite_affix` BEFORE `add_world` (tint bakes at
     registration), passes `ea` to `_apply_elite(e, ek, ea)`. `_apply_elite`
     folds affix hp / elite_speed / drop_chance (clamped) on the generic
     fields and the once-per-run toast becomes "ELITE VARIANT - KIND AFFIX".
   - `world3d.gd`: `elite_tint(base, kind, meta affix)` call passes the affix
     so the 3-D proxy material gets the blended tint.
   - Tests: NEW `tests/_test_eliteaffix.gd` (ALL PASS): table rows + distinct
     tints + stats, roll helper (force / garbage / chance boundaries / 20
     valid rolls), 2-arg tint pins + affix blend distinctness, spawn
     integration (plain, armored+vital hp x2 x1.3 + toast, champion+frenzy
     speed 1.25 x 1.18, armored+lucky drop x2 clamp, pinned armored exact old
     stats with no meta, affix force alone does nothing), source wiring.
     `_test_b6.gd` unchanged and still green.
   - Full headless sweep via `py tools/sweep.py`: **83/83 passed** (~204s).
   - Next open Tier 2 item: #16 boss death cinematic beat / name-card.
T11. **Roadmap §2 Tier 1 walk — #14 last-life adrenaline aura DONE
   (2026-12-16); #14 CLOSED — Tier 1 ALL CLOSED**:
   - `game_constants.gd`: `ADRENALINE_SLOW` 0.85, `ADRENALINE_DMG_MULT` 1.20,
     `ADRENALINE_COLOR` (1.0, 0.35, 0.25).
   - `main.gd`: `adrenaline_active()` = state "game" and player != null and
     `lives <= 1`. `slowmo_target()` priority: break beat (while no chrono)
     0.35 -> chrono 0.35 -> adrenaline 0.85 -> 1.0.
   - `player.gd`: `adrenaline_aura_on()` (game has `adrenaline_active` and it
     is true), `adrenaline_mult()` (1.20 vs 1.0), folded into `dmg_mult()` so
     bullets + charge shots deal +20% on the last life (stacks with OVERCHARGE
     1.10 x 1.20); `_draw` draws a pulsing red-orange aura ring (two arcs)
     around the hull while active.
   - `hud.gd`: bottom-right LIVES label + triangles turn hot red when the aura
     is active and a small `ADRENALINE` tag shows under the row.
   - Tests: NEW `tests/_test_adrenaline.gd` (ALL PASS): constants, active rule
     (3/2/1 lives, paused), slowmo_target priority matrix (normal / aura /
     chrono / break / chrono+break / paused), dmg_mult + live shoot() bullet
     dmg 2 -> 3 and overcharge stack, `_lose_life()` 2 -> 1 activates aura,
     start_game resets it, player helpers with null/stub/live main, source
     wiring.
   - Full headless sweep via `py tools/sweep.py`: **82/82 passed** (~203s).
   - §2 Tier 1 complete (#6-#14). Next walk target: §2 Tier 2 open items
     (#15 elite affix variants, #16 death cinematic beat / name-card,
     #17 soft difficulty band / pacing overlay, #19 Hyper density patterns).
T10. **Roadmap §2 Tier 1 walk — #13 mod synergy tags + 4th slot DONE
   (2026-12-16); #13 CLOSED**:
   - `game_constants.gd`: `MOD_TAGS` (all 13 mods, 1-2 tags: OFFENSE /
     DEFENSE / MOBILITY / UTILITY / RISK / TIME / ECONOMY), `MOD_SYNERGIES` 3
     rows (fortress DEFENSE x2 "+1 max shield"; overcharge OFFENSE +
     UTILITY "+10% damage"; resonance ECONOMY x2 "+15% essence"),
     `SYNERGY_DMG_MULT` 1.10, `SYNERGY_ESSENCE_MULT` 1.15,
     `SYNERGY_SHIELD_BONUS` 1; helpers `mod_tags`, `mod_tag_count`,
     `synergy_active`, `active_synergies`, `mod_tooltip` (name/desc/tags/
     contributing synergy names).
   - `player.gd`: `dmg_mult()` x1.10 on overcharge; `essence_mult()` x1.15 on
     resonance (scavenger 1.5 becomes 1.725); `extra_slot`, `equip_slots()`
     (4 with a MOD CORE, else 3), `unlock_extra_slot()` (extends loadout
     with empty 4th slot, false if already active).
   - `meta.gd`: `recompute()` adds FORTRESS +1 shield_max (after glass floor
     / heavy +2). `powerup.gd`: new type `core` (teal, label M).
   - `main.gd`: `_grant_powerup` `core` branch -> unlock + "4TH MOD SLOT
     UNLOCKED" toast/ring/sfx, duplicate pays +500 score ("4TH SLOT ALREADY
     ACTIVE  +N"); kill drops 1.5% chance for a core; `_handle_loadout_acts`
     wraps over `player.equip_slots()` slots.
   - `hud.gd`: equip screen dynamic 3/4 slot layout (206 px wide at 4, title
     notes MOD CORE active), each mod slot shows its tags, below the slots a
     line per active synergy (or "No active synergies" hint); hangar
     EQUIPMENT desc updated.
   - Tests: NEW `tests/_test_modsyn.gd` (ALL PASS): tag/synergy data integrity,
     tag counts, every synergy true/false cases, active_synergies lists,
     tooltip matrix rows, live dmg/essence/shield effects + glass+berserk
     2.25 pin unchanged, 4th-slot API + loadout growth, 4-slot nav wrap + slot
     4 cycling mods, MOD CORE color/label/grant/duplicate payout, start_game
     resets extra slot, source wiring.
   - Full headless sweep via `py tools/sweep.py`: **81/81 passed** (~199s).
   - Next open Tier 1 item: #14 last-life adrenaline aura.
T9. **Roadmap §2 Tier 1 walk — #11 graze phase meter + PHANTOM AIM DONE
   (2026-12-16); #11 CLOSED**:
   - `game_constants.gd`: `GRAZE_RADIUS` 34.0, `GRAZE_NEED` 6,
     `PHANTOM_AIM_DMG_BONUS` 1.0, `PHANTOM_AIM_CD_STEP` 6,
     `PHANTOM_AIM_CD_MIN` 18; `LEVEL_BUFFS` row `phantom_aim` (PHANTOM AIM,
     violet, pool 8 -> 9).
   - `player.gd`: `graze_meter`; `add_graze(amount)` accumulates near-miss
     points, banks one phase charge every `GRAZE_NEED` (remainder kept, capped
     at `phase_max`; at cap the meter holds full and banks nothing, negative or
     zero amounts rejected). PHANTOM AIM API: `phantom_aim_stacks()`,
     `phantom_dmg_bonus()`, `phantom_fire_interval()` (42 - 6/stack, floor 18).
   - `main.gd`: `_register_graze(at)` (play only; sparks; bank toast "GRAZE -
     PHASE CHARGE BANKED" + ring + pickup sfx). Enemy-bullet loop: a live shot
     within `GRAZE_RADIUS` that did not hit counts once (node meta `grazed`);
     a shot that hit `continue`s so it never also grazes. Phantom volley
     extracted to `_phantom_volley()`: 0 stacks = both phantoms aim at the
     player's nearest target (F4 behaviour), stacks = each phantom aims at its
     own nearest target with dmg 1 + stacks. `step_game` cadence now uses
     `player.phantom_fire_interval()`.
   - `hud.gd`: PHASE row draws the graze meter bar (violet) when phase is off.
   - Tests: NEW `tests/_test_graze.gd` (ALL PASS): constants, buff table + pool
     9, player add_graze accumulation/banking/remainder/cap/hold, phantom API
     per stack + interval floor, `_register_graze` paused guard + bank toast,
     live step_game graze (26 px once per shot, 36 px none, 10 px hit none,
     live bank -> charge 1 + toast), `_phantom_volley()` 0 stacks same angle /
     1 stack split up-down / dmg 1/2/3 / no targets, step_game interval 36 at
     1 stack, source wiring. `_test_altfire.gd` + `_test_levelup.gd` pool pins
     updated 8 -> 9 (intentional pool growth).
   - Full headless sweep via `py tools/sweep.py`: **80/80 passed** (~198s).
   - Next open Tier 1 item: #13 mod synergy tags + 4th slot.
T8. **Roadmap §2 Tier 1 walk — #10 chrono kill-streak refund + time trails DONE
   (2026-12-16); #10 CLOSED**:
   - `game_constants.gd`: `CHRONO_KILL_REFUND` 5.0, `CHRONO_KILL_REFUND_TIER`
     2.5, `CHRONO_TRAIL_COLOR` (0.55, 0.85, 1.0), `CHRONO_TRAIL_EVERY` 4,
     `CHRONO_TRAIL_SIZE` 1.3, `CHRONO_TRAIL_LIFE` 16.
   - `main.gd`: `chrono_trail_tick` + `chrono_refund_total`; `chrono_kill_refund()`
     = 0 unless state "game" + player + `chrono_active`, else 5.0 + 2.5 *
     (combo_mult - 1). `_refund_chrono_on_kill()` adds the refund clamped at
     `chrono_max` and counts the actual gain; `register_kill()` calls it right
     after the combo bump. `_step_chrono_trails()` (wired into `step_game`
     before the Particles tick) spawns cyan trail puffs every 4 steps on the
     moving ship, enemies (WaveWall skipped) and hostile shots while chrono is
     active. `start_game()` resets the tick + refund stat.
   - `player.gd`: `ghost_decay()` = 0.05 during chrono (0.10 normal), used by
     the afterimage ghost loop in `_process` (time-trail fade).
   - Tests: NEW `tests/_test_chrono_refund.gd` (ALL PASS): constants, refund
     formula per combo tier (5 / 7.5 / 10 / 12.5 / 15), no refund when chrono
     off or paused, live `register_kill` streak (kills 1-10 -> 167.5), clamp
     at chrono_max + stat counts actual gain, trail cadence (off / 3 empty /
     step 4 one trail / ship+enemy+shot = 3 / stationary / WaveWall skipped),
     start_game resets, player ghost_decay 0.10 vs 0.05 live fade, source
     wiring.
   - Full headless sweep via `py tools/sweep.py`: 78/79 passed, the one fail
     was the known rare `_test_shield` "chaser destroyed by deflect" flake;
     standalone 3/3 clean (exit 0).
   - Next open Tier 1 item: #11 graze phase meter + phantom aim upgrade.
T7. **Roadmap §2 Tier 1 walk — #9 stamina regen-rank meta DONE (2026-12-16);
   #9 CLOSED**:
   - `meta.gd`: new UPGRADES row `stamina_regen` (RECOVERY, "+25% stamina
     regen", max 3, base 60; costs 60/240/540, full catalog ~18.1k stays in
     the 15k-20k band). `recompute()` sets `p.stamina_regen =
     p.STAMINA_REGEN_BASE * (1.0 + 0.25 * rank_of("stamina_regen"))`.
   - `player.gd`: `const STAMINA_REGEN_BASE := 0.6` + `var stamina_regen`
     (default base rate, so a bare player.gd test keeps +0.6/step); the tick
     gate now adds `stamina_regen` instead of the hardcoded 0.6. Breather
     gate (`STAMINA_REGEN_DELAY` 30) unchanged.
   - Tests: NEW `tests/_test_stamina_regen.gd` (ALL PASS): catalog row shape,
     squared cost curve + spend/refund 840, cap at rank 3, recompute per rank
     (0.6/0.75/0.9/1.05), live tick per rank + gate hold + cap clamp,
     apply_to_player full refill + rate, save round-trip, junk rank over max
     dropped (existing save-validation rule), source wiring.
   - Full headless sweep via `py tools/sweep.py`: **78/78 passed**.
   - Next open Tier 1 item: #10 chrono kill-streak refund + time trails.
T6. **Roadmap §2 Tier 1 walk — #8 shield-break slow-mo beat DONE (2026-12-16);
   #8 CLOSED**:
   - `game_constants.gd`: `BREAK_SLOWMO_DUR` 0.45 s, `BREAK_SLOWMO_SCALE`
     0.35 (same world speed as chrono, but free).
   - `player.gd`: `shield_is_broken()` = `shield_hp <= 0 and overshield <= 0`.
   - `main.gd`: `break_slowmo_t` + `break_slowmo_count`; `break_slowmo_active()`
     (only in state "game"), `_shield_break_beat()` (sets timer to max(now,
     DUR), count +1, refuses outside play), `_decay_break_slowmo(delta)`,
     `slowmo_target()` (break scale while active and no chrono; else chrono
     0.35 / 1.0). `_process`: deflector drain now detects burn-out to 0 ->
     beat; decays the beat; `target_ts = slowmo_target()`; bullet-time blend
     also ramps on `break_slowmo_active()`. Both AEGIS hit paths call the beat
     after a successful `shield_absorb()` when `player.shield_is_broken()`.
     Free: chrono meter, chrono_on and chrono_active untouched.
   - Tests: NEW `tests/_test_shieldbreak.gd` (ALL PASS): constants, trigger /
     refill / decay / expiry, chrono 0.35 precedence, paused no-trigger /
     no-decay, live enemy bullet: 1->0 pip fires beat, overshield absorb
     (pips kept) no beat, 3->2 pip no beat, next 1->0 fires again, source
     wiring for deflector burn-out + decay + slowmo_target + blend.
   - Full headless sweep via `py tools/sweep.py`: **77/77 passed** (~190s).
   - **#8 CLOSED** (parry was already DONE; slow-mo beat now done).
   - Next open Tier 1 item: #9 stamina regen-rank meta.
T5. **Roadmap §2 Tier 1 walk — #7 per-weapon muzzle FX pass DONE (2026-12-16);
   #7 CLOSED**:
   - `game_constants.gd`: `MUZZLE_FX` table for "blaster" + all 8 boss weapons
     (color = sigil hue, sparks, forward cone, ring radii, flash, shake; every
     profile distinct) + `MUZZLE_FX_DEFAULT` + `muzzle_fx(id)` fallback.
   - `main.gd`: new `_muzzle_fx(wid, a, fx_scale)` spawns the profile's
     sparks / cone (`spawn_sparks_dir`) / rings at the muzzle, calls
     `world3d.flash_light` and `add_shake`, returns the muzzle point.
     Wired: `shoot()` -> blaster x1 (burst fan ring unchanged);
     `fire_secondary()` -> weapon profile x1; `fire_secondary_charge()` ->
     weapon x1.6 + forward cone + old shake 5; `fire_charge()` -> blaster x1.8
     + forward cone + old shake 6. Shared warm spark line gone from all paths.
   - Tests: NEW `tests/_test_muzzlefx.gd` (ALL PASS): table coverage/shape/
     hue/distinctness/fallback, `_muzzle_fx` exact particle counts + colors +
     shake for all 9 profiles + muzzle position, scale 2 math, live `shoot()`
     blaster profile, live `fire_secondary()` for all 8 weapons, source wiring.
   - Full headless sweep via `py tools/sweep.py`: **76/76 passed** (~188s).
   - **#7 CLOSED** (mastery XP `T3`, alt-fire variants `T4`, muzzle FX `T5`).
   - Next open Tier 1 item: #8 shield-break slow-mo beat.
T4. **Roadmap §2 Tier 1 walk — #7 alt-fire variants DONE (2026-12-16)**:
   burst / charge mods as two new level-up run buffs (pool 6 -> 8).
   - `game_constants.gd`: `LEVEL_BUFFS` gains `burst` (BURST MOD, amber) and
     `charge_mod` (CHARGE MOD, cyan) with name/desc/color -> the level-up card,
     save restore and diagnose pick them up data-driven.
   - `player.gd`: `const BURST_EVERY := 3`, `BURST_SPREAD := 0.14`,
     `burst_tap` counter, `burst_stacks()`, `charge_stacks()`, `burst_bolts()`
     (3 + stacks), `roll_burst_tap()` (counts a tap, true every 3rd; no stacks
     = false and counter reset), `charge_speed_mult()` = 1 + 0.25*stacks.
     Primary charge build in `update()` now uses `charge_speed_mult()`.
   - `main.gd`: `shoot()` checks `roll_burst_tap()` -> burst fires a fan of
     `burst_bolts()` bolts at `BURST_SPREAD` spacing (type `normal`, or `hyper`
     at weapon lvl 3) with ring + charge_ready sfx and returns before
     `_shoot_default`; secondary meter in `step_game` also uses
     `player.charge_speed_mult()`.
   - Tests: NEW `tests/_test_altfire.gd` (ALL PASS): buff table rows + pool
     size 8, BURST cadence 1/2 off + 3rd on + counter reset without stacks,
     fan size by stacks, charge speed mult + primary meter rates (27 steps
     0.5 / 0.625, cap at 1.0), live `shoot()` taps (single, single, fan of 4
     normal centered on facing; lvl 3 fan = hyper; stacks 3 -> fan of 6),
     apply_levelup_buff + recompute survival, save round-trip, source wiring.
     `_test_levelup.gd` pool pin updated 6 -> 8 (intentional pool growth).
   - Full headless sweep via `py tools/sweep.py`: **75/75 passed** (~186s).
   - #7 last open sub-item: per-weapon muzzle FX pass [S·M].
T3. **Roadmap §2 Tier 1 walk — #7 weapon mastery XP per run DONE (2026-12-16)**:
   first #7 sub-item (the other two: alt-fire variants [M·H], muzzle FX pass
   [S·M]).
   - `game_constants.gd`: `MASTERY_BLASTER` "blaster", `MASTERY_XP` [0, 50,
     150, 350] (rank 0..3), `MASTERY_MAX_RANK` 3, `MASTERY_DMG_PER_RANK` 0.08,
     `MASTERY_XP_PER_DMG` 0.5, `MASTERY_XP_CAP` 999999; `mastery_valid(id)`,
     `mastery_weapon_key(type)` (boss weapon -> itself; normal/hyper/spread/
     charge -> "blaster"; parry -> "").
   - `player.gd`: `weapon_mastery` dict (per-run), `mastery_xp`, `mastery_rank`,
     `add_weapon_mastery(wid, xp)` -> true on rank-up (rejects invalid id /
     xp <= 0, caps at MASTERY_XP_CAP), `mastery_mult(wid)` = 1 + 0.08*rank.
   - `main.gd`: mastery mult folds into `add_bullet` taps (boss weapon or
     blaster track only; `dmg_override` still bypasses like other mults),
     `_add_boss_bullet` charge volley and `fire_charge`. New
     `_award_weapon_mastery(b, dmg)` = ceil(dmg * 0.5) xp to the bullet's
     track + "<NAME> MASTERY n" toast + level_up chime; called on boss, boss2
     and enemy hits in the bullet loop (parry bolts untracked).
   - `meta.gd`: `weapon_mastery` captured/restored (known keys only, positive
     ints, clamped) + diagnose_save reports bad entries.
   - Tests: NEW `tests/_test_mastery.gd` (ALL PASS): tables, rank thresholds,
     cap, invalid/zero xp, independent tracks, live damage for blaster tap/
     charge and twin_fang tap/charge volley, no cross-weapon leak, override
     bypass, award -> xp + toast, save round-trip + junk drop + diagnose.
   - Full headless sweep via `py tools/sweep.py`: **74/74 passed** (~186s).
   - #7 next open sub-items: alt-fire variants (burst/charge mods), per-weapon
     muzzle FX pass.
T2. **Roadmap §2 Tier 1 walk — #6 8-way dash aim indicator DONE (2026-12-16)**:
   second Tier 1 item = the visual dash-direction indicator (closes #6).
   - `player.gd`: `var move_dir` records the normalized 8-way move input each
     fixed step (`update()`). New `const OCTANTS := 8`, `static
     octant_index(dir)` (0 = +x, clockwise; diagonals snap to 1/3/5/7; zero
     -> -1), `dash_indicator()` -> `{on, index, dir}` (on only while
     `is_boosting` AND a move direction is held), and `_draw_dash_indicator(off,
     t)` called from `_draw()`: 8 ticks at r 66-74 (dim blue) + the active
     octant lit amber with a thicker tick, arc and arrowhead out to r 98.
     Pure presentation: reading it touches no sim state (vel/position check).
   - `controls.gd`: BOOST row blurb now "hold while moving (SHIFT) - shows
     the 8-way dash arrow".
   - Tests: NEW `tests/_test_dashaim.gd` (ALL PASS): 8 octants + diagonals,
     angle wiggle snapping, zero -> -1, indicator off when not boosting / no
     direction, on + index + unit dir for all 8 octants, no sim side effects,
     wiring source checks (move_dir record, _draw call, helper names) and the
     controls PAGE blurb.
   - Full headless sweep via `py tools/sweep.py`: **73/73 passed** (~198s).
   - Tier 1 next open item: #7 weapons (weapon mastery XP, alt-fire variants,
     per-weapon muzzle FX pass).
T1. **Roadmap §2 Tier 1 walk — #6 movement polish DONE (2026-12-16)**: first open
   Tier 1 item = input buffering + coyote-time polish for the thruster chain.
   - `player.gd`: `BUFFER_FRAMES` 9 (0.15 s), `COYOTE_FRAMES` 6 (0.10 s after
     touchdown), `thrust_buf` + `coyote_t` frame counters. `thrust_press()` now
     wraps `_thrust_route()` and stores a NONE press in `thrust_buf`;
     `take_buffered_thrust()` re-tries it (main calls every fixed step, fires
     the delayed TEV_* once, clears the buffer). Coyote: `coyote_t` arms on a
     hop landing / cut landing, decays on the deck; `_thrust_route` checks the
     coyote window before the cooldown gate so a late SPACE becomes SLAM;
     `try_slam()` now allows `air_h <= 0` only inside the coyote window (still
     refused on a fresh deck). Buffer/coyote decay in `update()` (fixed step,
     so pausing freezes them).
   - `main.gd`: thruster press section routes through new
     `_apply_thruster_event(tev)` (hop/hover/slam FX+sfx shared); `elif
     player.thrust_buf > 0: _apply_thruster_event(player.take_buffered_thrust())`
     so a buffered press plays the same FX.
   - Tests: NEW `tests/_test_movefeel.gd` (ALL PASS): buffer fires hop when
     cooldown ends, expires if cooldown outlasts it, successful press never
     arms, no-buffer NONE, coyote slam lands + invuln grace + slam_landed,
     coyote expires (then cooldown press = NONE, not slam), no coyote while
     airborne / fresh deck, main wiring source checks. `_test_thrust.gd`
     updated: after the hop touchdown it rides out `COYOTE_FRAMES` before the
     "press on cooldown -> NONE" check (intentional behavior change).
   - Full headless sweep via `py tools/sweep.py`: **72/72 passed** (~191s).
   - Left for Tier 1: #6 second item 8-way dash aim indicator [S·L], then
     #7-#14 items (see ROADMAP §2 Tier 1).
T0. **Roadmap §2 Tier 0 walk — all 8 open items DONE (2026-12-16)**:
   - **#1 autoloads**: `main.validate_autoloads()` (callable with stubs) runs at
     boot in `_ready()` -> `autoload_problems` + push_warning per issue; checks
     Game (BOSS_AFFIXES / SHIP_HULLS / LEVEL_BUFFS), Meta (UPGRADES catalog:
     unique ids, max>=1, base>=1), Controls (PAGE <-> DEFAULTS sets, binding
     shape, axis dir -1/1). `Meta._write_atomic()` stages saves in `<path>.tmp`,
     verifies JSON, renames over the target (crash-safe); `Meta.boot_watchdog()`
     at boot removes orphan `.tmp` files and heals a corrupt main save from its
     valid `.bak` (too-new mains stay refused; missing main untouched).
     `Meta.last_watchdog_repairs` + `main.watchdog_repairs` list repaired paths.
   - **#2 corruption diff report**: `Meta.diagnose_save(path)` static structural
     findings (bad JSON, newer version, missing ver tag, unknown top-level
     fields, out-of-range scalars, malformed position, counted bad entries in
     ranks/fuel/fuel_ranks/weapon_up/unlocked_weapons/tut_seen/fallen_bosses/
     run_buffs). `Meta.last_load_report` filled by `_load_parse` (clean load =
     []); main load toast "SAVE LOADED - N ISSUE(S) REPAIRED" for a degraded
     save (backup toast still wins).
   - **#3 input-profile presets**: `Controls.PROFILES` mouse_kb / keyboard /
     pad; `apply_preset(id)` stable-reorders each action's bindings by device
     priority (never drops a binding), `next_profile()`, `profile_name()`;
     `profile` stored in keybinds.json (invalid -> mouse_kb), reset by
     restore_defaults. New SETTINGS row INPUT PROFILE (between MASTER VOLUME
     and CONTROLS) cycles presets; settings overlay rows compact to 34px at
     13 rows (y0 220) so footer stays on screen.
   - **#4 settings**: NEW `settings_ui.gd` (Node) owns the settings model
     (bloom/shake/particles/nebulae/tutorial/fps/fullscreen/palette/volumes),
     JSON load/save, value strings, cycle logic, CONTROLS remap/capture and the
     `_draw_settings`/`_draw_controls` overlay drawing; main creates one
     instance in `_ready()` and forwards the old property/method names
     (`set_*`, `vol_*`, `fullscreen_on`, `settings_index`, `ctrl_*`, wrappers)
     so all call sites and tests are unchanged; hud._draw_settings delegates.
     Per-monitor windowed bounds: `main.monitor_bounds` (monitor index ->
     x/y/w/h) remembered when entering fullscreen, restored when leaving on
     that monitor, persisted as `monitor_bounds` in settings.json (junk-tolerant).
   - **#5 harnesses**: NEW `tools/sweep.py` (run with `py tools/sweep.py`; python
     is NOT on PATH as `python`, use `py`): discovers tests/_test_*.gd (skips
     _test_driver.gd), per-suite timeout (default 180s, `--timeout N`), name
     filter, `--list`; judges exit code + **FAIL** / FAILURES:[1-9] / SCRIPT
     ERROR / Parse Error + TIMEOUT; prints one summary line (exit 1 on fail).
     NEW `docs/CAPTURE_HARNESSES.md` registry of all 53 tests/_cap*.gd scripts.
   - Tests: NEW `_test_bootcheck.gd` (validation healthy/broken stubs, atomic
     write, watchdog heal/too-new/no-backup/orphan tmp, diagnose findings,
     load report), `_test_profile.gd` (preset order/counts/persistence/cycle),
     `_test_windowbounds.gd` (monitor_bounds round-trip/junk/old settings,
     fullscreen-off restore path). All .gd.uid files generated via editor rescan.
     Full headless sweep via `py tools/sweep.py`: **71/71 passed** (~179s).
   - Note: F2 settings-row clipping is improved (13 rows fit at 34px) but the
     description text clip itself is still the D2 F2 item.
D2. **D2 live playtest sign-off — first pass (findings F1–F8 FIXED headless 2026-12-16 in entry `D2F`; windowed re-check owed)**:
   windowed MCP run on `res://main.tscn` (2026-12-16). Walked: title 9 rows +
   nav, NEW GAME double-confirm + tutorial ask YES/NO, move, charge shot,
   enemy hits/lives, continue screen + free continue, chrono F, deflector RMB,
   boost SHIFT+D, pause menu, level-up card (open/select/pick), drops (weapon
   MAX, phase, hole), phase shift Q, pow pickup/toast, set piece banner +
   spawns, boss entrance banner/bar/phase-2 banner, kill + wormhole + wave 3
   + NOVA BURST unlock, game over + ENTER retry, pause save slot, settings,
   controls page, title HANGAR/WEAPONS/UPGRADES (incl. ARSENAL scroll to
   NUKE row), RECORD. User saves/settings/keybinds/records backed up and
   restored byte-identical; test shots moved to `/tmp/wave_mcp_checks/d2`.
   Findings to fix (open):
   - **F1 (high) HUD bottom-left SLAM row overlaps AEGIS hexes**: with 3+ hexes
     the last hex covers "SL" (reads `AEGIS ●●●●AM`); `hud.gd` SLAM x
     `16 + shield_max*18 + 52` vs hexes at `90 + i*18`, r 6.5; recharge bar x
     `54 + shield_max*18 + 6` has the same fate.
   - **F2 (med) Settings overlay does not fit 12 rows**: CONTROLS row (desc
     "...saved automati") is clipped and the footer hint overlaps it (`hud.gd`
     `_draw_settings` row block; same from title and pause).
   - **F3 (med) Boss name/bar collides with top-center BOSS charge bar**: while a
     boss is alive the run-track BOSS bar row stays drawn and the boss bar's
     `MERKABA WARDEN` label is drawn over it / over the wave pips. Hide the
     run-track BOSS charge row when a boss bar is up (or move the boss bar).
   - **F4 (med) Pause footer shows `ESC / ESC resume`**: both format args use
     `Controls.key_label("pause")` when P is actually bound (intended
     `ESC / P`), `hud.gd` ~line 1543.
   - **F5 (med) Raw key code `KEY 4194342` for F11 FULLSCREEN**: `Controls.KEY_NAMES`
     lacks F1–F12 so `binding_name` falls back to `KEY %d`; shows in pause
     footer and CONTROLS page.
   - **F6 (low) Ghost HUD behind title HANGAR sub-screens**: after any run,
     player stays non-null so title HANGAR/WEAPONS/UPGRADES draw the stale
     frozen HUD (SCORE 0 / WAVE 2 / LV 1...) through the translucent panels
     (`hud.gd` draws `_draw_game` whenever `player != null`; should skip when
     `hangar_from_title`).
   - **F7 (low) Warp/fuel toast contrast**: `+1 NOVA BURST CELLS` is dark violet
     on the black warp screen (barely readable).
   - **F8 (low) LMB charge shot FX**: charged shot looked like a tall column of
     stacked pink rectangles in live play — confirm whether intended charge
     trail or make a cleaner shape.
   - Not a bug / verified OK: auto-pause on focus loss, level-up card shows
     TAKEN xN, `(BACKUP)` tag, set-piece banner, continue screen, boss
     entrance + phase banners, wormhole + NOVA BURST unlock, retry reset.
   - Extra artifact seen only from poking `add_xp` while paused: level-up
     `pending` can stack and open a second card; not reachable in normal play
     (pause blocks XP). Worth a cheap guard if touched.
   - **Slow-testing notes (window ended early — ~6 min left):** the MCP
     round-trip is slow (1–2 s per call, so one input batch costs a minute).
     Gotchas hit: `evaluate_runtime_expression` breaks on unescaped quotes
     (`_select_option("hangar")`) — pass escaped JSON or use key events;
     `Meta` is not reachable from the `/root/Main` expression — evaluate on
     `node_path=/root/Meta`; `update_runtime_node_property` on `shop_scroll` did
     not stick (use S key presses); OK/CONFIRM inputs are swallowed while a
     tutorial card is up; focus loss auto-pauses the game mid-batch; screenshots
     go to `res://tests/out/` then move to /tmp; back up and restore
     `$APPDATA/Godot/app_userdata/wave game` after every live run. Next live
     pass: run fewer, longer batches and skip known-good loops.
0. **#37 tutorial polish batch v1** (2026-12-16, shipped):
   - `main.gd`: `TUT_ORDER` (6 hint cards, ask excluded) drives a new
     `tut_counter(id)` -> [n, m]; `tut_anim(now_ms)` -> [alpha, slide_y]
     (180 ms ease-out 22 px rise + fade in, last 350 ms fade out before the
     9 s / 20 s timeout); `hint_rows()` + `_handle_hints_acts()` + title row
     `"hints"` (HINT CARDS re-read screen: UP/DOWN or click selects, seen
     cards show their body, unseen cards say NOT MET YET, BACK/CONFIRM leaves);
     mouse list registry handles `"hints"`.
   - Card bodies now use `{action}` keycap tokens (`{thruster}`, `{nuke}` +
     the appended `DETONATE KEY: {nuke}` line; HUD footer `PRESS {!ANY KEY}`);
     the HINTS screen resolves tokens via `_tut_plain()` to `[KEY]`. NUKE body
     trimmed to 3 lines so the re-read row fits without touching the next row.
   - Card pacing: `_tut_can_pop()` = no `boss` / `boss2` and `warp_t <= 0`,
     checked before popping `tut_queue` in `step_game()` so a queued hint
     waits out a boss fight or wormhole.
   - Re-trigger after 2 wipes on the same wave: `_note_wipe()` called from
     `_game_over(true)` (give-up never counts) counts wipes per wave and at 2
     re-arms the first seen card in `TUT_ORDER` (`tut_retrigger`, erased from
     `Meta.tut_seen`); `_do_continue()` queues it after respawn, and the next
     run's ask card queues it on YES / drops it on NO. `start_game()` resets
     the wipe counters but keeps a pending re-trigger.
   - `hud.gd`: `_draw_tut_card` now slides/fades with `tut_anim`, shows
     `HINT n OF m` top-right, draws keycaps via `_tut_line`; new `_draw_hints`
     screen (title dispatch `menu_mode == "hints"`); title menu rows compacted
     to 214 / 42 so the 9 rows (incl. HINT CARDS) fit above the hint line;
     HINT CARDS desc shows `n of 6 hint cards read`.
   - Tests: NEW `tests/_test_tutorial.gd` (ALL PASS): TUT_ORDER covers every
     hint card, counter values, anim alpha/slide/timeout incl. ask card,
     keycap tokens all bound, warp + boss pacing, wipe counter / new-wave
     reset / give-up / crash wiring / continue queue / ask YES-NO, hints
     screen open/rows/seen flags/nav wrap/mouse select/back-confirm. Backs
     up and restores saves, settings.json and records.save.
   - Live windowed check via MCP (2026-12-16): title 9-row layout fits; NUKE
     card shows `// NUKE //`, `HINT 5 OF 6`, N keycaps, `PRESS [ANY KEY]`;
     HINTS screen shows READ/NOT MET YET rows. User saves restored after.
1. **#2 last-good backup save copy** (2026-12-16, shipped):
   - `meta.gd`: every save write to an existing, readable slot/autosave file
     first copies that file to `<path>.bak` (`_backup_before_write`; corrupt or
     newer-version files are never copied over a good backup). Loading uses
     `_load_parse`: a PRESENT but corrupt main file falls back to its backup
     and sets `last_load_used_backup`; a too-new main is still refused (no
     silent backup load) and a missing main is still an empty slot.
   - `meta.slot_summary` / `autosave_summary` fall back to the backup summary
     with `"backup": true` so a recoverable save does not look empty. Delete
     slot/autosave now removes main AND `.bak`.
   - `main.gd`: load success toast "SAVE WAS CORRUPTED - RESTORED THE
     LAST-GOOD BACKUP" when the backup was used. `hud.gd`: save-tree detail
     line appends `(BACKUP)` when the summary came from the backup.
   - Tests: NEW `tests/_test_savebackup.gd` (ALL PASS): first save has no .bak,
     overwrite keeps previous as .bak, corrupt-main fallback (flag, score,
     essence, summary), corrupt main never clobbers good backup, too-new still
     refused, both corrupt refused with message, autosave lane backup +
     fallback, delete removes both. Save-touching suites (`save_ver`, `tree`,
     `levelup`, `overclock`, `fuel`, `ng`, `n9`, `highscore`, `pacing`) updated
     to back up/wipe `.bak` files too — all green.
   - Sweep flake fixes found during this sweep: `_test_behaviors` skitter dodge
     check now clears leftover striker shots first (an enemy shot on the lane
     could pop the dodging bolt; 8/8 clean); `_test_setpieces` y bounds cover
     the dart/skitter sine weave (6/6 clean).
   - Windowed check DONE via Godot MCP runtime probe (2026-12-16): corrupt
     `save_1.save` + valid `save_1.save.bak` -> LOAD screen slot 1 shows
     `LV 1 SCORE 2400 - ... (BACKUP)`; second confirm loads from backup and
     the amber toast `SAVE WAS CORRUPTED - RESTORED THE LAST-GOOD BACKUP`
     shows at top center. Toast y now steps below the top bars (66 no boss,
     82 one boss, 104 duo) so it clears the run track / boss bars (checked
     live via MCP with boss, no boss, and second bar). User saves were backed
     up before and restored byte-for-byte after.
2. **#16 NG+ boss affixes v1** (2026-12-16, shipped):
   - `game_constants.gd`: `BOSS_AFFIXES` table (FRENZY / ARMORED / VITAL /
     HASTE, each with name + desc), effect constants (`AFFIX_FRENZY_CD` 0.78,
     `AFFIX_ARMORED_TAKEN` 0.7, `AFFIX_VITAL_HP` 1.35, `AFFIX_HASTE_WINDUP`
     0.8), `boss_affix_count(ng)` (NG+0 = 0, NG+1–3 = 1, NG+4–6 = 2,
     NG+7–9 = 3) and `roll_boss_affixes(ng, rng)` (distinct ids, optional
     seeded RNG).
   - `boss_base.gd`: `affixes` list, `has_affix`, `attack_cd()` (folds FRENZY into
     `post_attack_cd()`; used by `_enter_phase`, `_schedule_attack`,
     `_execute_attack`), `affix_names()`, `apply_affixes(ids)` (drops unknown
     ids + repeats; VITAL multiplies the current max hp, so it is called AFTER
     `setup()` and the hp scaling). ARMORED multiplies incoming damage in
     `check_hit`; HASTE scales the telegraph wind-up.
   - `main.gd`: boss trigger rolls affixes for boss + boss2 when
     `Game.ng_plus > 0`; `_boss_title()` adds `[AFFIX · AFFIX]` to the
     entrance banner names. `hud.gd`: boss bar shows the same tag next to the
     boss name (boss2 too).
   - Tests: NEW `tests/_test_bossaffixes.gd` (ALL PASS): table shape, count
     curve, seeded rolls distinct/valid/varied, VITAL/FRENZY/ARMORED/HASTE
     hooks, title tags, and the live boss trigger (NG+2 rolls 1 affix, NG+0
     rolls none). `_test_r8_bosses` / `_test_ceremony` / `_test_playtest3`
     still green.
   - Windowed look DONE via MCP (2026-12-16): banner `SOLSTICE [HASTE]
     APPROACHING` and boss bar `SOLSTICE [HASTE]` both correct on NG+2.
3. **#3+#6 gamepad pass v1** (2026-12-16, shipped):
   - `controls.gd`: binding kinds now include `K_PAD` (joypad button) and
     `K_AXIS` (stick/trigger axis + `dir` -1/1, deadzone `PAD_DEADZONE` 0.4);
     `_held` polls every connected joypad, so `pressed()`/`just_pressed()`/
     `released()` work for movement, shield, chrono, phase, nuke, thruster,
     etc. unchanged. New `actions_for_joy_button` / `actions_for_axis` / pad +
     axis display names.
   - Default pad map (appended as alternates, keys/mouse stay primary): left
     stick + d-pad move, RT fire, LT shield, RB secondary, LB boost, A
     thruster + confirm, B back, START pause, Y chrono, X phase, L3 nuke,
     SELECT options. keybinds.json VER 5; ver-4 files keep their binds and
     get the pad defaults appended once on load.
   - `main.gd`: key handling split into `_dispatch_acts(acts, pressed, released)`;
     `_unhandled_input` now routes `InputEventJoypadButton` and
     `InputEventJoypadMotion` (edge latch `joy_axes`, deadzone) into the same
     dispatch — menus, pause, levelup card, tutorial cards (ask card: pad
     left/back = NO, right/confirm = YES), and CONTROLS capture
     (`_capture_binding` accepts pad buttons + axis directions; ESC still
     cancels, RMB clears a slot). `hud.gd`: controls page + settings copy
     mention gamepad.
   - Tests: NEW `tests/_test_gamepad.gd` (ALL PASS): default map, resolution,
     names/validity, rebind + axis persistence, v4->v5 migration vs v5 trust,
     title/pause dpad + stick navigation with no-repeat latch, capture pad/X +
     axis, live-run RT charge/release fires, pad tutorial answers/dismiss,
     levelup card dpad + A pick. `_test_controls.gd` updated for pad
     alternates (chrono check, v1 migration, single-slot music clear).
   - Owed to user: real-controller test in a window (no physical pad here;
     headless only injects pad events).
4. **Shootable enemy bullets** (2026-12-16, shipped):
   - `main.gd` bullet loop: player bolts swept-test hostile shots (`enemy_bullets`)
     with radius 16; a hit pops the shot (sparks + small ring + hit sfx). Charge
     and piercing bolts keep flying; normal bolts are spent (one shot per bolt).
     No score/combo payout (avoids farming bosses' bullet spam).
   - Tests: NEW `tests/_test_shootbullets.gd` (ALL PASS): normal pop + spent,
     miss leaves both, charge pops + keeps flying, one normal bolt pops only
     the first of two shots, head-on moving shot destroyed. Touches no saves.
   - Owed to user: windowed look at the bullet-pop FX in flight.
5. **#18 set pieces +3** (2026-12-16, shipped):
   - `spawn_director.gd`: `SETPIECES` now 10. New tables + banners:
     - `ambush_warp` (L2+): two warp rings land INSIDE the arena around the core
       (4 skitters frame 0 at ±170/±120, 4 darts frame 24 at ±330/±230), then 3
       chasers close from the core side (frames 48/56/64) and a spinner anchors
       (frame 96). `main._setpiece_spawn` adds a violet ring + sparks at every
       landing point.
     - `mini_rush` (L2+): 19 fast ships in 136 frames — 6 darts, 4 zigzaggers,
       5 chasers, 1 spinner, 3 skitters. Short burst, then the normal 150-step
       tail.
     - `cache_vault` (L4+ gated like clockwork): 2 bulwark doors at mid-field
       (W*0.62, H*0.34/0.66), 1 golem core (W*0.56, H*0.5), 4 chasers, 3 darts,
       1 spinner. `main._setpiece_spawn` sets `drop_chance = 1.0` on bulwark and
       golem spawns ONLY, so the vault guards always drop; escorts keep normal
       odds.
   - Tests: NEW `tests/_test_setpieces.gd` (ALL PASS): 10-archetype table,
     banners, sorted script rows, pool gates (L2 ambush/mini, L4 cache_vault,
     last excluded), ambush interior ring positions + all 12 spawns, mini_rush
     counts + shorter than swarm, cache_vault interior positions, guaranteed
     guard drops vs normal escort odds. `_test_b12.gd` updated for 10
     archetypes; `_test_archetypes.gd` timeout comment updated. Full headless
     sweep **63/63 green** (2026-12-16; now 64/64 with `_test_shootbullets`).
   - Flake fix (2026-12-16): `_test_setpieces` warped dart/skitter y bounds were
     tighter than the landing row ± sine weave, so ~13% of runs lost one unit
     to the bounds check; widened to include the weave (6/6 clean).
   - Owed to user: windowed look at the three new pieces (banners, warp flash,
     vault drops).
6. **#24 overclock essence sink** (2026-12-16, shipped):
   - New essence sink: **Overclock tokens** bought in the hangar ARSENAL row
     (250 essence each, cap 3, `Meta.buy_overclock_token()`), stock rides the
     save (`overclock_tokens`, junk-tolerant clamp 0..3, old saves read 0; no
     schema bump). `main.start_game()` arms every stocked token onto
     `Game.overclock_tokens` for that run and spends the stock (a loaded save
     re-arms them through the same path; saves made mid-run carry stock 0, so
     no dupe).
   - Run effect (`game_constants.gd`): each armed token stacks
     `OVERCLOCK_TOKEN_MULTS` — enemy_hp ×1.15, enemy_speed ×1.08,
     bullet_speed ×1.06, spawn_rate ×0.92, player_speed ×1.05, essence ×1.25 —
     folded into `overclock_mult()` on top of the existing Hyper+OC toggle, in
     any mode. 3 tokens = foes +52% hp / ×1.26 speed, essence ×1.95.
   - UI: ARSENAL now has 2 rows (NUKE, OVERCLOCK TOKEN) in `hud._draw_menu_shop`
     and `main._handle_shop_acts` (+2 rows; NUKE row index unchanged, token row
     = NUKE+1); title OVERCLOCK row desc appends "N token(s) next run"; in-flight
     tag shows `OC×N` next to the mode (gameover line too); start toast
     "OVERCLOCK ×N ARMED".
   - Tests: NEW `tests/_test_overclock.gd` (ALL PASS): token mult table +
     stacking/clamp/guards, total_mult folding in standard + hyper+OC, Meta buy
     spend/cap/guard, shop row routing (NUKE then token), start_game arm+spend+
     clamp, save round-trip + junk restore, new_game reset. Full headless sweep
     **62/62 green** (2026-12-16).
   - Review pass: toast essence % and ARSENAL row text derive from
     `OVERCLOCK_TOKEN_MULTS` (no hardcoded 25%); `start_game` uses a local
     `armed` value.
   - Owed to user: windowed look at the new ARSENAL row, title desc, and the
     in-flight OC×N tag.

## SESSION LOG — 2026-12-15 (newest first)
0. **#12 level-up choice card v1** (2026-12-15, uncommitted):
   - XP level-up now pauses the run into a 3-card run-buff pick (state "levelup";
     `step_game` early-returns, so the sim freezes). The S10 sigil flourish still
     fires first; `on_level_up` adds a pending pick and `_open_levelup()` rolls 3
     distinct buffs from `Game.LEVEL_BUFFS`.
   - Buff pool (6, data-driven in `game_constants.gd`; stacks, per-run): POWER
     (+15% dmg/stack via `player.dmg_mult()`), SWIFT (+10% speed via
     `speed_mult()`), AEGIS +1 (max shield pip), CHRONO +25 (max chrono),
     ENDURANCE +20 (max stamina), VITALITY (+1 life). Caps read `player.run_buffs`
     in `Meta.recompute` (survive later level-ups); the dict rides saves
     (`_capture`/`_apply`, junk-tolerant: known ids only) and resets with the
     new player on `start_game()` / load.
   - Input: LEFT/RIGHT (or UP/DOWN) wraps the selection, CONFIRM picks; mouse
     hover + click use the HUD hot-region registry ("levelup" list); the pause
     key is ignored while the card is up. Extra levels in one `add_xp()` queue
     one card each. HUD `_draw_levelup_card()` shows name/desc/current stacks;
     `dof` focus pull + WM_CLOSE autosave include the levelup state.
   - Fix (user report 2026-12-16, card vanished on a click): a click right after
     level-up picked the card under the hidden cursor. The card now ignores ALL
     input (keys + mouse) for `LEVELUP_GRACE_MS` (450 ms) after opening, and the
     levelup state swallows every mouse button except a LEFT press on a card
     after the grace (no stray fire, no release shot after the pick).
   - Tests: NEW `tests/_test_levelup.gd` (ALL PASS): table shape, 30 unique
     3-buff rolls, card opens + freezes sim (`play_tick`/`warp_t` unchanged),
     real-input navigation via the live Controls binds, every buff effect +
     stacking + recompute survival, invalid picks ignored, multi-level queue,
     autosave round-trip + junk restore, start_game reset, input grace (keys +
     mouse) and mouse corner-click-ignored / card-click-pick. Full sweep
     61/61 clean. OWED: windowed look at the new card.
1. **Visual pass signed off + `_test_controls` isolation fix + root cleanup** (171b668):
   - User signed off the owed windowed visual pass — **marked COMPLETED** (parry window,
     B15 kinds, N10 rings, N5 deaths, N4 deck slide + skins, N2 crowns, N9 hulls in
     flight, N8b sigil cores, nuke white-flash feel, tutorial question-card sizing).
     Still owed: N1(b) region-0 score A/B listen.
   - `tests/_test_controls.gd` read the live `user://keybinds.json`, so the defaults
     checks failed on any machine with remapped keys (e.g. chrono bound to F + CTRL).
     The suite now hides that file before instantiating main and restores it on exit —
     defaults are tested from a clean state; ALL PASS on a remapped machine.
   - Root cleanup: deleted stray ignored captures/logs (`_*.png` + `.import`, `_*.jpg`,
     `_o.txt`, `_r7_audit.txt`, `.tmp_seg.txt`), retired tests/*.tscn leftovers (paired
     with the scratch scripts in `tools/scratch/`), `tests/_cap27_wind.png`, `tools/__pycache__`.
     `.gitignore` now covers `_*.jpg` / `_*.jpg.import` captures.
   - `tests/_test_pacing.gd` was flaky (~4/6 fail standalone): its `set_tutorial = false`
     in `_initialize()` was overwritten by `_ready()` -> `_load_settings()` (settings.json has
     tutorial ON), so a picked-up fuel cell queued the FUEL card and froze `step_game` ->
     "boss2 never spawned". Flag now set in phase 0 right after `start_game()` — 6/6 pass.
   - Docs: stale claims fixed (ROADMAP §4 `grep` note; `_test_driver` scene-runner notes;
     suite count corrected to 60 suites + `_test_driver` probe = 61 files; N7 marked shipped
     in ROADMAP/RESUME; visual pass marked done).
2. **Test-suite green sweep — the whole pre-existing-failure set fixed** (uncommitted):
   triaged every `tests/_test_*.gd` with strict criteria (exit code + `**FAIL**` +
   trailing ` FAIL` + `FAILURES: [1-9]` + `SCRIPT ERROR` — earlier loose greps had
   masked or mislabeled several suites; `_test_archetypes`/`_test_b1b3`/`_test_boss_tune`
   only surfaced under the trailing-` FAIL` pattern). Root causes, by blast radius:
   - **TUT_ASK freeze (15 suites)**: `start_game()` arms the tutorial question card
     unconditionally and `step_game()` early-returns while any card shows
     (main.gd:3897). Every long-sim suite written before 2026-12-14 froze at frame 0:
     slam, shield, p2_combat, p5_drops_sim, fuel, b15, blackhole, ceremony, nukekey,
     playtest3, warpclear, pacing, archetypes, b1b3, boss_tune (timed out at phase 4).
     Ritual now standard in each: `set_tutorial = false` at boot (blocks later
     `_tut()` cards for good) + `tut_show=""; tut_queue.clear()` after every
     `start_game()` (which re-arms the ask card every run).
   - **Stale sfx pins (3 suites)**: `_test_sfxvar`, `_test_audio`, `_test_n5_n10`
     pinned the sfx map at 20; powshot (2026-12-14) makes it 21.
   - **`-s` early-compile chains (3 suites)**: a direct `Fx3d.`/`Meta.` identifier
     ref in a test makes the analyzer compile `fx3d.gd → background.gd → player.gd`
     (or `meta.gd`) before autoloads register → "Identifier not found: Controls"
     spam (n8b: 31 errors; also b14, fuel). Fixes: runtime `load("res://fx3d.gd")`
     in n8b/b14, `mt.` node refs in fuel. NOTE: a passing suite can be *passing
     because* its autoload node is broken (fuel's old ALL PASS ran against a
     tut-frozen world) — fix the spam, then re-check the checks.
   - **Misc**: powjump tab-count expectation (2 tabs, not 4); p5_drops_sim leak
     guard rewritten to count the suite's own drops (whole-field counting was
     nondeterministic vs the wave schedule); b12 left `state="game"` with a Nil
     player after `quit()` (deferred) → 7 nil-deref errors from `_process` →
     reset to `"title"`.
   - **nebulae save_png (the last "documented skip")**: headless runs on the
     dummy rendering driver, where the viewport texture is null →
     "Parameter t is null" + save_png-on-null spam (3 errors). `_snap()` now
     guards on `DisplayServer.get_name() == "headless"` (+ null-texture check);
     snapshots stay windowed-run artifacts, logic checks run either way.
   Final sweep: **all runnable suites clean** (60 suites + the `_test_driver` probe = 61 files). `_test_shield`
   showed one unseeded "chaser destroyed by deflect" flake mid-sweep; 3/3 clean
   after — treat as rare flake, not a regression. Suite logs kept in `sweeplogs/`.
3. **N7 tactics fix wave + harness catch-up** (uncommitted): user playtest spammed
   `SCRIPT ERROR: Trying to assign value of type 'Nil' to a variable of type
   'Dictionary'` at `enemy_tactics.gd:243` (on_hurt). Root cause: `tac.get(id)`
   returns Nil for unregistered enemies and the result was assigned to a TYPED
   `Dictionary` var — hard type error before the `st == null` guard could run.
   Fixed both spots (on_hurt:243, _snap_volleys:196) to untyped `var st = ...`
   (matches `_state()`). Also: `_spawn_of()` changed `-> void` to returning `e`
   (the _test_n7 harness holds the spawned enemy; additive, callers ignore it),
   and `_test_behaviors.gd` got the tut-clear ritual (`tut_show=""`,
   `tut_queue.clear()`) — written pre-TUT_ASK, its world was frozen by the ask
   card (step_game early-returns while a card shows) → 5 phantom FAILs. Status:
   _test_n7 32/32, _test_behaviors ALL PASS, zero SCRIPT ERRORs in combat path.
   **PRE-EXISTING at HEAD (stash-verified, NOT N7's fault):** p2_combat (2),
   p5_drops_sim (3), powjump (1), sfxvar (stale count: sfx dict is 21, test wants
   20), slam (1), shield (known flake), nebulae (headless save_png, known),
   fuel/n8b (autoload identifiers under `-s`, known) — all since fixed, see entry 2.
   Sweep caveat: loose
   `grep FAIL` counts the "FAILS: n" summary line — triage with `**FAIL**`.

## SESSION LOG — 2026-12-14 (newest first; commits in parentheses)
0. **Splinter NaN fix + test-hang lesson** (e5cd166): splinter update multiplied
   the PERSISTENT vel by the speed multiplier EVERY frame — exponential overflow
   to inf/NaN in ~2 s under any multiplier != 1 (hyper, overclock, hard, NG+):
   "Vector2 cannot be normalized" + non-finite renderer transform errors. Fixed:
   multiplier now scales the DESIRED vel (`vel = vel.lerp(want*spd, 0.04)`), plus
   a zero-distance guard and a non-finite self-reap. `tests/_test_splinter.gd`
   7/7 (hard+hyper+OC+NG5 x600 frames, champion, zero-distance). LESSON: a test
   loop comparing against `diff_name()` must use UPPERCASE ("HARD") — the first
   version compared `!= "hard"` and spun forever with no output (the "test runs
   for ages doing nothing" stall); set `g.difficulty = "hard"` directly instead.
1. **Tutorial question card replaces the title row** (user ask: "the first card
   should ask if you want tutorials on or off ... cards a little smaller and not
   block level names"):
   - Title-menu TUTORIAL row REVERTED (gone from `title_options`, `_select_option`,
     hud label/desc). The settings-page toggle remains and stays in sync.
   - `start_game()` now opens with a special **"ask" card** (`TUT_CARDS.ask`,
     `const TUT_ASK`): world frozen until answered. LEFT/back = NO (skip hints),
     RIGHT/confirm = YES; mouse = click a screen half. Answer -> `_tut_ask(yes)`
     persists `set_tutorial` to settings.json. Ask timeout 20 s (silent skip,
     setting unchanged); regular cards keep 9 s.
   - Card restyle: 660x210 centered -> **540x158 at y=0.40h+95** — below the
     wave-banner zone (banner text is at 0.40h), so level names no longer blocked;
     full-screen dim 0.6 -> 0.30 so HUD stays readable behind the card.
   - `_test_controls`: title-row checks replaced with ask-card checks (no row,
     card defined, `_tut_ask` flips + clears, gating checks kept) — ALL PASS.
2. **Tutorial on/off as a title-menu row** (user ask: "tutorial on or off at the
   start of each new game"):
   - The gate existed (`set_tutorial`, settings.json, `_tut()` check) but was
     hidden: you had to press move_left while NEW GAME was armed to flip hints.
   - Now `title_options()` carries a first-class **TUTORIAL** row directly under
     NEW GAME (`hud.gd` label + live "TUTORIAL CARDS: ON/OFF" sub-line);
     confirm flips it, saves immediately. The hidden move_left toggle and the
     NEW GAME "hints:" sub-line override are removed.
   - No seen-list juggling needed: `_tut()` marks a card seen only AFTER it
     displays, so cards skipped while OFF still show once hints are back ON.
     The SETTINGS page toggle still works and stays in sync.
   - Tests: `_test_controls` +5 checks (row placement, flip, OFF suppresses,
     ON queues, persistence path) — ALL PASS. Boot + lint clean.
3. **Ship reset gated behind the blackout** (user playtest: "player position is
   only reset when the screen goes black"):
   - Was: `_start_warp` snapped the ship to spawn at t=0 AND `step_game` pinned
     it every step for the whole warp — the teleport happened in FULL VIEW while
     the iris was still opening (act 1, 0–42%).
   - Now: no snap at warp start (i-frames still span the fade); a one-shot reset
     (`warp_pos_done`) fires exactly once at `warp_t <= WARP_DUR * 0.58` — the
     first step after hud._draw_warp's act-2 full blackout begins at 42%.
     After the reset the ship is free to fly (no more whole-warp pin).
   - Tests: `_test_ceremony` reworked (no-snap-while-iris-opens, reset-lands-in-
     blackout, ship-at-spawn-after) and `_test_sweep` +2 checks — all green.
4. **Singularity + shard scroll fixes** (user playtest: "singularity powerup
   doesnt seem to do anything anymore"):
   - **Singularity anchored at the GRAB point** — the player flies away from it
     and it dies doing nothing. `_grant_powerup("hole")` now spawns the hole at
     **the ship's position** (`player.position`, pu.position as fallback) — the
     drag field (300px) + grind core (64px) mechanics in `blackhole.gd` were
     already fine; it was the anchor. Tutorial card text updated to match.
   - **Essence shards hovered in place** while the floor scrolled. `essence_shard.gd`
     `update()` now applies the same `-2.6 px/step` floor drift powerups use.
   - **TEST GOTCHA (cost a debugging round)**: `step_game()` early-returns while a
     tutorial card is showing (`tut_show != ""`) or queued — the world (and any
     drift check) freezes BY DESIGN. `_test_sweep` must clear `tut_queue` /
     `tut_show` before stepping the world to measure motion. Any future test that
     grants a powerup/shoots a pickup first will hit this.
   - Tests: `_test_sweep` +3 checks (scroll drift, singularity spawns,
     anchors at ship) — 13/13. `_test_blackhole`, `_test_lint` green. Boot clean.
5. **Warp-transition enemy leak + test-harness hardening**:
   - **Enemies persisted into the new level** (user playtest, twice). Root cause:
     the spawn block was gated on `boss == null and boss2 == null` ONLY — and
     both bosses are null the instant `_wave_ceremony` fires, so the ambient
     drip AND the director streamed ships in during the entire 3.4 s blackout
     and they walked into the new level alive. Fix: (a) spawn block now also
     requires `warp_t <= 0.0`; (b) ceremony disarms the director (`setpiece=""`,
     `director_cd=600`, `spawn_timer=0`) so the new level opens on a fresh
     breather; (c) the field sweep moved into `_clear_field()` and runs a
     SECOND time the moment the blackout lifts (boundary insurance).
     `tests/_test_warpclear.gd` 6/6 (primed aggressive spawning through the
     whole warp: zero leaks, spawning resumes after).
   - **"Can't load the script … doesn't inherit from SceneTree or MainLoop"
     alert (user hit it via the driver)** — KNOWN PITFALL, now permanently
     fenced. Any script under `tests/` that does NOT extend SceneTree/MainLoop
     pops a modal alert when launched with `-s` (run_test.bat or a sweep).
     `tests/_test_driver.gd` was converted from the Node + `_driver_run.tscn`
     scene-runner pattern to a plain `extends SceneTree` harness (`root.add_child`,
     `await process_frame`, `quit(0)`); the tscn is retired/deleted and the six
     Node scratch scripts (_dbg/_panel/_ship/_shot2/_t3/_test2) plus
     chk_phase_scene moved to `tools/scratch/`. **RULE: every file under
     `tests/` must be a SceneTree harness; scratch tools live in
     `tools/scratch/`.** New `tests/_test_lint.gd` (1/1) enforces it headless —
     include it in any sweep.
6. **Nuke-key rework** (user playtest: "no nuke… is there a button? nothing is
   happening") — the nuke stopped being a pickup and became a KEY:
   - `controls.gd`: new `"nuke"` action, default **N**, row on the remap PAGE
     (DEFAULTS-merged, no VER bump — existing keybinds.json picks it up).
   - `main.gd`: `_nuke_activate()` (guarded: state/player; empty hold →
     denied sfx + "buy in ARSENAL" toast) spends ONE stock: `add_flash`
     full-screen wipe + `_pow_burst(player.position, 1)` — every enemy ship
     explodes, all enemy fire vaporises, bosses take the heavy multi-bite.
     Polled next to the phase block in step input. Run-start drop-spawn
     deleted (that mechanism was the unreadable one); a stocked run now
     opens with a "NUKE ×N LOADED — PRESS [N]" toast. Shop toast + pow
     pickup both name the LIVE key via `Controls.key_label("nuke")`.
   - **Pow drops reload**: grabbing one adds +1 stock (hold full → score);
     first buy AND first grab both fire the `pu_pow` tutorial card, which
     now ends with a dynamic "DETONATE KEY: [N]" line (hud.gd appends the
     live binding at draw time).
   - `powerup.gd`: the `keep`/`label_text` stop-gap deleted.
   - `hud.gd`: NUKE stock readout right of PHASE — gold pips (dim when 0)
     + `[key]` label.
   - Tests: `tests/_test_nukekey.gd` NEW (autoloads via `root.get_node`,
     `-s` scripts see no autoload identifiers): wiring 3 + spend/flash/wipe
     3 + empty guard 1 + pow reload 2 = 9/9. `_test_playtest3.gd` rewritten:
     nuke-drop checks retired; floor checks made robust — the old "cruise
     132" check failed because the director legitimately spawns a WaveWall
     by f700 (deck rides wall speed 192, still moving = the fix); now
     asserts flow>0 w/o boss, ==0 during boss, and `_make_boss` takes 1 arg.
     Regressions: `_test_controls` ALL PASS, `_test_economy` 0 FAIL,
     `_test_ceremony` 0 FAIL. (`_cap25_nodrop` is a windowed screenshot
     tool — hangs headless by design, not a regression.)
7. **M1b wave ceremony + lobby music** — user playtest fixes, all in `main.gd`:
   - **Duo warp bug:** the wormhole ceremony fired on the FIRST boss of a duo kill.
     The whole ceremony (warp_t/banner/rings/shards/rare drop/sigil/region sync)
     moved into `_wave_ceremony(boss_weapon, boss_pos)`; primary boss block calls it
     only `if boss2 == null`, secondary block only `if boss == null` (region sync
     stays on the non-ceremony duo path).
   - **Blackout hazard:** ceremony now nukes leftover enemies + enemy bullets into
     sparks (boom+break sfx), re-centers the player at `Game.CENTER` with velocity
     zeroed and i-frames spanning the fade, and clears any held secondary charge.
   - **BH reap crash:** black holes self-free between reaps (hit-stop/pause skips
     the tick) → "previously freed" `.active` spam in step_game. Reap loop now
     `is_instance_valid`-gated.
   - **Lobby music:** `assets/music/lobby.wav` (generated earlier) loads at boot;
     `set_lobby(on)` crossfades the movement players between hub track and
     `music_tracks[music_movement]`, driven from `_process` for menu/hangar/
     gameover/continue (paused/settings hold current music; boss leitmotif wins).
     Heat stem never plays in the lobby.
   - `tests/_test_ceremony.gd` (new, headless): duo gate holds, field untouched,
     player unmoved, then last kill → warp on, field+fire nuked, player centered,
     invuln through fade. 10/10 PASS. Boot probe confirmed lobby crossfade in/out.
   - **OWED: listen to lobby.wav against the hangar visuals — may want a variant
     per screen later, per user's "main screen and hangar should have their own music".
8. **N6 weapon balance v1** — `tests/_test_n6.gd` fires the LIVE fire paths
   (shoot/fire_charge/fire_secondary/fire_secondary_charge) and measures per-volley
   damage + fuel economics, then renders the DPS/TTK table vs live enemy HP pools
   (`setup(lvl)` x difficulty mults). Table lives in `docs/BALANCE.md`.
   - **Found 1 real outlier: lattice_beam** — 2nd-priciest cells (50/rank), lowest
     damage (4/cell vs nova 32), tap DPS 1.6 vs 12.8, taps didn't pierce: "slow
     heavy beam" had zero mechanical identity.
   - **Fix (data-driven):** `Game.BOSS_WPN_DMG` identity-weight table in
     `game_constants.gd` (lattice 3.0, rest 1.0) applied in `add_bullet` (tap) +
     `_add_boss_bullet` (charge); lattice taps now pierce. Post: tap 12/cell,
     charge 108 (21.6/cell, level with hydra/prism).
   - Harness pins: fuel costs exact (1 tap/5 charge), primary tier scaling,
     lattice 3x pins, spread band, table covers all 8 weapons. ALL PASS.
   - Caveat in BALANCE.md: table assumes all bolts hit one target — flares
     radial weapons (nova/prism), understates lattice. Deeper tuning = future.
9. **N8b per-boss sigil cores** — each boss's rig now has its own `"core"` motif beside the
   shared rings: solstice=golden spiral (φ-growth twin arms), warden=Metatron's cube (13
   toruses), aegis=hexagram (2 triangle cages), hydra=pentagram {5/2}, titan=nested cube
   cages (pierces the rails on purpose), prism=triquetra, chorus=Big Dipper (7-star),
   void=hex frame w/ one bead in the void. New builders `_rod_data`/`_bead_at`/
   `_golden_spiral_data`/`_metatron_data`/`_poly_cage_data`/`_cube_cage_data`/
   `_triquetra_data`/`_constellation_data` + `_core_data` dispatcher; unknown core type
   falls back to the classic flower so a half-written table can't crash a spawn. Bug found
   en route: spiral arm 2 outgrew the rings (radius keyed off global θ → now arm-phase θ).
   Rings, tilts, weapon-hue tint and the S10 fuel glyph untouched. `tests/_test_n8b.gd`
   22 checks 0 FAILs. **OWED: visual check — fight any boss, look at the core.**
10. **N9 ship choice v1** — 3 fractal hulls (LATTICE=sierpinski / MERKABA / THORN=stellated)
   picked in the title hangar; `Game.SHIP_HULLS` table + `Meta.ship_hull` (rides saves,
   junk→default); `_ship_mesh(hull)` with hull-keyed mesh cache; phantom rig inherits the
   hull; 2-D fallback draws branch per hull. `tests/_test_n9.gd` 33 checks 0 FAILs;
   sweep 50/50 green. Cosmetic-only v1 (no per-hull stats yet).
11. **N2 boss↔enemy cycle v1** — survivor promotion (18 s → +60% HP elite, doubled shards,
   gold rings) + fallen-boss registry (Meta-persisted; level ≥6, 14% ambient revisit as a
   crowned champion). `_test_n2.gd` 29/0; regressions green (ab28b60)
12. **N4 arena motion + themes v1** — fixed-step wall-slaved deck slide (chrono-coherent,
   sign-flip knob if playtest disagrees) + `FLOOR_THEMES` per-region CC0 skin swap on the
   existing slab mat. `_test_n4.gd` 23/0 (60d356c)
13. **N3 living skies v1** — dome/star counter-rotation parallax drift, breathing + region
   pulse flare, 800-star twinkle window, aurora/pulsar `SKY_FAMILY` per region.
   `_test_n3.gd` 0 FAILs (d54299b)
14. **N1(b) region-0 score v1** — 16-bar/38.4 s stereo four-act arrangement over the
   100 BPM |Am–F–C–G| signature, loop-clean, installed over res://music.wav; original
   archived + recoverable from git. **OWED: user A/B listen** (5c2ce50)
15. **N1-spike (a)** — `tools/midi2grid.py` MIDI→event-grid pipeline validated on Moonlight
   m1 (BitMidi, PD composition); mido API traps logged; verdict GO for N1(b) (afab86d)
16. **Phase A quick wins** — N5 region-rolled death FX (hull burst / singularity-collapse
   rig + `Sfx.ship_death()`), N10 shield polish (transparent bubble + precessing rings +
   hit pulse; deflector white-hot in parry window), N8a sigil-bloom shrink (`fast` flag).
   `_test_n5_n10.gd` 21 checks; sweep 46/46 (ff03c84 + docs 4bba89c)
17. **#8 perfect-deflect parry** — RMB-raise white-hot window (12 steps) catches free,
   reflects bullets as gold parry bolts (dmg 4+level), gold flash + `Sfx.parry()`;
   bonus fix: `_nearest_target` always returned last enemy's position (6683064)
18. **ROADMAP v18** — user brainstorm captured as §3b backlog N1–N10 (planning-only)
   (4040b1e)
19. **#15b/c + #15a archetypes** — ShieldBearer (frontal ±70° arc, 3-hit shield) +
   Zigzagger (wall-bounce V); MineMiner (hold-station, 3 Merkaba mines, cap/420f window);
   `_test_b15.gd` 47 checks (8d43508, e610881)
20. **#36 black-hole polish hardening** — `_test_blackhole.gd` 14 checks, sfx pins 16→18,
    wobble retune 11→26 rad/s (phase-independent), sweep green (023bb9b, WIP aece4fd)

**Carried into next session:** owed user A/B listen of N1(b) score + the one-pass windowed
visual check (parry window, B15 kinds, N10 rings, N5 deaths, N4 deck slide direction +
skins, N2 crowns, N9 hull picker + merkaba/thorn ships in flight, **N8b boss sigil cores**)
— see OWED below.
Next build work: **N7 enemy AI (Phase C last item)** — N6 v1 shipped same day.

## RESUME HERE
- **State: all systems solid, all test suites green** (full sweep **92/92** headless
  on 2026-12-16 via `py tools/sweep.py`; 92 suites + `_test_driver` probe; newest:
  `_test_d2fixes.gd`, `_test_challenges.gd`, `_test_runsummary.gd`, `_test_shopbuild.gd`, `_test_superdrops.gd`, `_test_shardboost.gd`, `_test_hyperdensity.gd`, `_test_pacingband.gd`, `_test_bosscine.gd`, `_test_eliteaffix.gd`, `_test_adrenaline.gd`, `_test_modsyn.gd`,
  `_test_graze.gd`,
  `_test_chrono_refund.gd`,
  `_test_stamina_regen.gd`,
  `_test_shieldbreak.gd`,
  `_test_muzzlefx.gd`, `_test_altfire.gd`,
  `_test_mastery.gd`, `_test_dashaim.gd`, `_test_movefeel.gd`,
  `_test_bootcheck.gd`, `_test_profile.gd`, `_test_windowbounds.gd`; §2 Tier 0
  ALL DONE — `T0`; §2 Tier 1 ALL DONE — #6 CLOSED (`T1`+`T2`), #7 CLOSED
  (`T3`+`T4`+`T5`), #8 CLOSED (`T6`), #9 CLOSED (`T7`), #10 CLOSED (`T8`),
  #11 CLOSED (`T9`), #13 CLOSED (`T10`), #14 CLOSED (`T11`); §2 Tier 2:
  #15 CLOSED (`T12`), #16 CLOSED (`T13`), #17 CLOSED (`T14`), #19 CLOSED
  (`T15`) — §2 Tier 2 ALL CLOSED; §2 Tier 3: #20 CLOSED (`T16`), #21 CLOSED
  (`T17`), #22 CLOSED (`T18`), #23 CLOSED (`T19`), #24 CLOSED (`T20`) — §2
  Tier 3 ALL CLOSED). #37 tutorial polish batch v1 (entry 0, shipped), #2
  backup save slot (entry 1, shipped), #16 NG+ boss affixes (entry 2,
  shipped), #3+#6 gamepad pass v1 (entry 3, shipped), shootable enemy
  bullets (entry 4), #18 set pieces (entry 5), #24 overclock (entry 6).
- **Roadmap walk: §2 Tier 0 + Tier 1 + Tier 2 + Tier 3 ALL CLOSED** (#20
  `T16`, #21 `T17`, #22 `T18`, #23 `T19`, #24 `T20`; no open §2 items in
  these tiers). Remaining roadmap items live in Tier 4/5 and the pre-v17
  list (G4 parked, D2 live pass).
- **D2 fix list F1–F8: FIXED headless 2026-12-16 (`D2F`, `_test_d2fixes.gd`)** —
  F1 SLAM/AEGIS overlap, F2 settings blurb clip, F3 boss bar vs BOSS charge
  row, F4 pause footer ESC/P, F5 F1–F12 key names, F6 ghost HUD in title
  hangar, F7 fuel toast contrast, F8 charge shot FX cleanup. Windowed re-check
  2026-12-17 (`D2W`): F1/F2/F4/F5/F6/F8 OK; F3 and F7 not rechecked live.
- **D2 live walk second pass DONE 2026-12-17 (`D2W`)** — hints re-read,
  HULLS/EQUIPMENT/WEAPONS screens, ARSENAL overclock buy, NEW GAME + ask card,
  thruster hop, secondary NOVA BURST volley, pause/settings, gamepad profile +
  pad map all walked live; saves restored byte-identical.
- **D2 new findings F9–F12: FIXED headless 2026-12-17 (`D2W2`, `_test_d2walk2.gd`, sweep 93/93)** —
  - F9 (med, decision: preserve) title HANGAR purchases now carry into the next
    run: title NEW GAME starts a new run with the current profile (no
    `Meta.new_game()` call); fresh launch is still zero and pause NEW GAME still
    resets to a fresh profile. Subtitle updated to match.
  - F10 (med) `hangar_from_title` cleared in `start_game()` (plus mid-run H and
    title-hangar back); mid-run H opens the live bay (RESUME / SAVE).
  - F11 (low) HULLS picker draws a cursor from `hull_menu_index`, separate from
    the ACTIVE frame.
  - F12 (low) `hud.toast_y()` moves the toast above the logo (34) on menu/hangar
    screens and keeps it below the run track/boss bars in gameplay.
  - Windowed re-check of F9–F12 owed (F9 OC×N tag, F12 shop toast, F10 mid-run H,
    F11 HULLS cursor).
  Open longer items: G4 full 3-D conversion (parked), deferred v2 ideas.
- **Owed to the user (needs eyes/ears, not code):**
  1. N1(b) region-0 score A/B listen (installed; old handmade track archived).
  2. ~~One windowed visual pass~~ **DONE 2026-12-15 — user signed off** (parry window,
     B15 kinds, N10 rings, N5 deaths, N4 deck slide + skins, N2 crowns, N9 hulls in
     flight, N8b sigil cores, nuke white-flash feel, tutorial question-card sizing).
  3. Windowed look at the new **#12 level-up choice card** (layout, readability,
     selected-card highlight, select + pick feel), the #24 ARSENAL row/title hint/
     OC×N tag, and the #18 set pieces (banners, violet warp flash, vault drops).
     2026-12-17 (`D2W`): ARSENAL row, title hint and purchase toast checked
     live; the in-run OC×N tag was not seen because of F9 (now fixed headless:
     title NEW GAME arms + spends the token; windowed look still owed).
  4. Real-controller test of the **#3+#6 gamepad** map in a window (menus, fire
     charge/release, shield, stick move, capture page); headless only injects
     pad events, so no physical pad was exercised. 2026-12-17 (`D2W`): GAMEPAD
     profile + CONTROLS pad map + simulated pad RB/START/B worked; pad A hop
     needs a REAL controller (injected pad events are not a connected pad for
     polled input).
  5. ~~Windowed look at the **#16** NG+ boss affix tag~~ DONE via MCP
     (2026-12-16): NG+2 run, boss fired -> banner `SOLSTICE [HASTE]
     APPROACHING` + boss bar `SOLSTICE [HASTE]` both looked right.
  6. ~~Windowed look at the **#2** backup toast + `(BACKUP)` tag~~ DONE via
     MCP (2026-12-16): slot tag and amber toast both show; toast overlap
     fixed in `hud.gd` (toast steps below the run track / boss bars).
  7. ~~Windowed look at the **#37** polish batch~~ DONE via MCP (2026-12-16):
     title 9-row layout (HINT CARDS row), NUKE card with `HINT 5 OF 6` and
     keycap glyphs, HINTS re-read screen (READ / NOT MET YET rows). In-flight
     slide/fade feel and the 2-wipe re-trigger popup were headless-checked
     only; glance at them on the next play session.
  8. ~~Windowed re-check of the **D2 fixes F1–F8**~~ DONE via MCP (2026-12-17):
     `D2W` — F1 AEGIS 3 pips + 2 overshield hexes, F2 settings 13-row
     layout/footer/desc, F4 pause footer `ESC / P / START resume`, F5
     `F11` in pause/CONTROLS, F6 no ghost HUD in title WEAPONS/UPGRADES after a
     run, F8 charge wind-up + launch (clean rings, no column). `D2W3` — F3 boss
     top bar (`SOLSTICE` bar, BOSS charge row hidden, no overlap), F7 fuel cell
     toast readable on the black wormhole screen, CHALLENGE RULES screen (5
     rows, OFF/ON, active summary, footer) all OK live. F9–F12 fixes were
     headless only (`D2W2`) - a windowed glance is still owed.
- **Backlog after that (user's pick):** deferred v2s (per-hull stats, N2
  feeding trigger, N3 crystal/ion skies, N4 texture families); D2 playtest
  sign-off. G4 full 3-D conversion parked.
- **Hyper vs overclock (answer given 2026-12-14):** hyper = game mode with a permanent
  speed/difficulty multiplier; overclock = stackable modifier multiplying on top. The
  splinter bug (e5cd166) was exactly this: the multiplier compounded every frame on
  persistent vel and overflowed to NaN when both were on.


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
- `tests/_test_driver.gd` is a SceneTree `-s` probe (no pass/fail checks) — skip it in
  sweeps; use the real `tests/_test_*.gd` suites.
- Capture harnesses `tests/_cap_*.gd` write to `tests/out/` (regenerable, gitignored);
  env var `CAP_SHOT=<name>` picks the shot (e.g. `warp1|warp2|warp3`, `top|bot`).
- Shop draws UNDER the hangar overlay if drawn in the wrong pass; autoload access differs
  inside `-s` scripts; Variant inference bites on `game.*` assignments.
- Known pre-existing test flake: `_test_shield` deflect (see census row 5; autopsy in HISTORY).
- Save discipline: every new Meta field needs junk-tolerant restore (old saves must load).

## HYGIENE (queued small chores)
- ~~`_test_nebulae.gd` `save_png` SCRIPT ERRORs under `--headless`~~ DONE 2026-12-15:
  `_snap()` guards on headless + null texture; sweep is marker-clean (see log entry 2).
- Sweep judge = pass-markers OR (exit 0 ∧ no `**FAIL`/SCRIPT ERROR/Parse Error); skip
  `_test_driver.gd` (probe). Warm sweep ≈ 2 min for 68 suites.
- `.uid` discipline: every new `.gd` ships with its `.gd.uid` — include both in the same
  commit (this commit closes the `_cap_fx`/`_test_blackhole` uid gap).
- ~~Visual capture of miner/bearer/zigzagger never done~~ covered by the visual pass
  signed off 2026-12-15 (entry 1).

## HOW TO RUN
- One suite: `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/_test_X.gd`
  (`run_test.bat <name>` also runs a suite but windowed, and defaults to a capture script).
- Full sweep: `py tools/sweep.py` (per-suite timeout default 180 s + one summary
  line; `--timeout N`, name filter, `--list`); 92 suites + `_test_driver` probe
  (93 files), ~3 min total. Capture-script registry: `docs/CAPTURE_HARNESSES.md`.
  Note: Python is available as `py`, NOT as `python` on this machine.
- **Sweep script rules (learned the hard way, 2026-12-14):** always pass `--headless` AND
  skip `tests/_test_driver.gd` (a probe with no pass/fail checks). Non-headless runs open
  windowed Vulkan games whose real frame pacing breaks timing-sensitive checks (e.g.
  `_test_shield`'s recharge/wall race failed ~1/3 windowed, 0/10 headless).

## DOCS MAP
- `ROADMAP.md` — census (1–37) + evaluation matrix + quick-win shortlist + verify how-to
- `SESSION.md` — this file (current state only)
- `docs/HISTORY.md` — archive: ROADMAP v16, pre-slim SESSION, roadmap-old, ROADMAP_v1, dec7sess

