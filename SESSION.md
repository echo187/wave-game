# Wave Game — Session State
Last updated: 2026-12-14 (SPLINTER NaN FIX SHIPPED — speed multiplier moved from
the persistent vel onto the desired vel; hyper/overclock no longer overflow to
inf/NaN (renderer "cannot be normalized" errors gone); `_test_splinter.gd` 7/7,
sweep+lint green. Previous: ALT+ENTER SHIPPED — fullscreen/windowed toggle wired
in `_unhandled_input` BEFORE the tutorial-card swallow, reusing the existing
`toggle_fullscreen()`/`set_fullscreen()` (persists to settings.json, windowed
returns at 1280x720). `_test_controls.gd` covers both directions. Previous:
WORMHOLE VACUUM SHIPPED — user: loot must be absorbed
*DURING* the black-hole sequence, not banked silently at ceremony or swept at
warp end. New `_absorb_pickups()` runs every warp step: all shards, powerups
and fuel cells on the old field stream into the pinned ship at 12px/step and
bank on arrival (~2s of the 3.4s fade, farthest corner included). The
ceremony no longer sweeps instantly; the warp-end `_sweep_pickups()` stays
as insurance for mid-blackout spawns. `_test_sweep.gd` phase 2 proves shards
bank while `warp_t > 0` still. NOTE: `var d := ...` fails to parse when the
source is an untyped array element — use `var d: Vector2 = ...`.
Previous: LOOT-SWEEP GAP FIX SHIPPED — second playtest: drops
STILL persisted. Root cause: the ceremony sweep ran BEFORE some loot existed —
(1) fuel cells (12 per boss kill) were never in `_sweep_pickups` at all,
(2) the duo boss's bounty (shards + fuel) spawned AFTER the ceremony fired,
(3) black-hole shards can spawn mid-blackout. Fix: `_sweep_pickups` now banks
fuel through `Meta.add_fuel`; the duo bounty spawns BEFORE the ceremony; and
the warp-END insurance (`warp_t <= 0`) now runs `_clear_field()` AND
`_sweep_pickups()` so anything physical spawned during the blackout is caught.
`tests/_test_sweep.gd` extended to 9/9 (fuel drain + bank). LESSON: when a
cleanup pass "doesn't work", check whether the cleanup runs BEFORE or AFTER
the thing that creates the leftovers — bounty/payout spawns are the classic
miss. Previous: LOOT-SWEEP SHIPPED — on level transition the ceremony
now auto-collects leftover shards (essence banked via `_collect_shard`) and
powerups (granted via `_grant_powerup`, extracted from the step loop so tiers/
toasts/nuke-reload are identical); powerups are shoot-collectable with a
unique `powshot` sfx; crystal essence stands upright and spins. New guard
test `tests/_test_sweep.gd` 6/6 verifies the sweep grants + banks. Previous:
WARP-LEAK fix + harness hardening SHIPPED — spawning
frozen for the whole wormhole blackout + director disarmed + `_clear_field()`
sweeps at warp lift, so nothing walks into the new level; `_test_driver.gd`
converted to a SceneTree `-s` harness (scene-runner tscn retired, scratch
Node scripts moved to `tools/scratch/`), `tests/_test_lint.gd` now guards
"every tests/*.gd is -s runnable"; `_test_warpclear` 6/6. Previous close:
NUKE-KEY rework SHIPPED — nuke is now a key press,
default **N**, rebindable on the CONTROLS page; screen wipe = every enemy
explodes + full enemy-fire vaporise + white flash; pow drops RELOAD stock
instead of exploding on grab; stock HUD pips + live key label; tutorial card
shows the live detonate key; `tests/_test_nukekey.gd` 9/9, `_test_playtest3`
rewritten (nuke-drop checks retired) 2/2. Previous close: M1b wave-ceremony + lobby music SHIPPED — warp ceremony
extracted to `_wave_ceremony()` in main.gd, duo-gated to the LAST boss kill, field
nuked + player re-centered on fire; BH reap validity-guarded; `set_lobby()` hub track
on menu/hangar/gameover/continue; `tests/_test_ceremony.gd` 10/10. Previous close:
N6 weapon balance v1 SHIPPED — live-fire DPS/TTK harness,
lattice_beam retuned; docs/BALANCE.md. Previous close: N8b per-boss sigil cores — 8 unique sacred-geometry
centrepieces replacing the shared flower-of-life; sweep 51/51 headless.
Previous close: N9 ship choice v1 — 3 fractal hulls, title-hangar picker, sweep 50/50.
Before: 12 commits — ROADMAP v18
planning, #8 parry, #15 miner/bearer/zigzagger, #36 hardening, Phase A N5+N10+N8a,
N1a spike + N1b score v1, N3 skies v1, N4 arena v1, N2 cycle v1).
Read this first after a context reset. Everything older lives in `docs/HISTORY.md` + git log.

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
- **N8b per-boss sigil cores SHIPPED (tests/_test_n8b.gd, 22 checks 0 FAILs; sweep
  51/51 headless, 3d59b1c).** Design: `SIGIL_MOTIFS[boss]["core"]` picks a per-boss centrepiece that takes
  the old flower-of-life slot; `_build_sigils` uses core when present, flower otherwise
  (fallback contract is test-pinned). Rings/tilt/hue/fuel-glyph regression-guarded in
  `_test_n8b` too. Test gotchas: `_raw_faceted_mesh` is unindexed (len = faces×3); the
  `Controls` compile noise at load is benign — all checks execute.
  See SESSION LOG entry 0 for the motif table + builders.
- **N9 ship choice v1 SHIPPED (tests/_test_n9.gd, 33 checks 0 FAILs; full sweep 50/50).**
  - **Data** — `Game.SHIP_HULLS` (game_constants.gd): 3 entries `{id, name, desc}` —
    sierpinski/LATTICE (default), merkaba/MERKABA, stellated/THORN. `hull_valid()` +
    `hull_name()` helpers; ROADMAP's "junk-tolerant restore" rule = validate against ids.
  - **Meta** — `ship_hull` var; rides `_capture` ("ship_hull") + `_apply` (string +
    known-id only, else default; missing key = pre-N9 save reads default); `new_game()`
    resets it; `apply_to_player()` pushes it (belt-and-braces — the authoritative set is
    in `start_game` BEFORE `add_world`, because the proxy mesh + material bake at
    registration). Restored in `_apply` before `game.start_game()` so loads wear it too.
  - **3-D** — `world3d._ship_mesh(hull)`:merkaba→`_merkaba_mesh()`, stellated→
    `_stellated_mesh()`, anything else→the original sierpinski lattice (safe fallback).
    `_solid_mesh` cache key includes the hull ("ship:merkaba") — WITHOUT this a second run
    with a different hull would silently reuse the first run's cached mesh. Phantom rig
    (R6 phase-shift duplicates) takes the hull so they match the ship.
  - **2-D** — `player.hull` var; `_draw` body draw branches sierp/merkaba/stellated via the
    existing `Fx3d` primitives. Ghost afterimages stay sierpinski (faint, deliberate v1 cut).
  - **UI** — title hangar only (`hangar_options()` appends "hull" when `hangar_from_title`):
    `menu_mode "hull"` picker screen (`hud._draw_menu_hull`, 2-D previews of each frame),
    `_handle_hull_acts` (up/down + confirm writes `Meta.ship_hull`). Selection applies to
    the NEXT run; persistence rides existing save triggers (same discipline as weapon
    equips — choosing a hull then quitting without a checkpoint does NOT stick).
  - **Gotchas found this session** — bare `Node2D.set("hull", …)` silently does nothing
    (no declared prop): test cache nodes must be `load("res://player.gd").new()` instances.
    Proxy meshes are unindexed trisoups (tet = 12 verts, not 4): sierpinski = 192, merkaba
    = 24. `_mesh_cache` keys are a silent trap for any new per-entity visual variant.
  - **Deferred to v2:** per-hull stats/traits, mid-run hull swap, hull-specific 2-D ghost
    trails, mouse/hover support on the picker rows (keyboard-only v1).
- **N2 boss<->enemy cycle v1 SHIPPED (tests/_test_n2.gd, 29 checks 0 FAILs; regressions
  _test_b12 / _test_save_ver / _test_n3 / _test_n5_n10 / _driver_run all green).**
  - **Promotion (survivors)** — any enemy alive 18 s (`PROMOTE_AFTER`) of FIXED-step life
    promotes via `_promote_elite()` (main.gd): +60% max HP & full heal (`PROMOTE_HP_MULT=1.6`),
    doubled `shard_base`, gold-ring ceremony + toast, once-only latch via node meta
    (`life_t`, `promoted`). Life integrates in STEP time so chrono/bullet-time delays
    promotion (N4 coherence).
  - **Fallen (dead bosses return)** — killing a boss files its roster slot in
    `main.fallen_bosses` (`_mark_fallen`: deduped, 0..7 filtered); persisted through Meta
    `"fallen_bosses"` with junk-tolerant `_apply` (ints/floats only, missing key = empty).
    From level 6 (`FALLEN_MIN_LEVEL`) the ambient spawner rolls 14% (`FALLEN_CHANCE`) to
    revisit one as a "fallen" champion: `_spawn_of("fallen", pos, idx)` builds the FULL boss
    archetype via `_make_boss`, elite, HP `34+level*3`, radius 46, gold crown ceremony
    (`_crowned_fallen`). Bosses stamp `cycle_idx` so their slot is remembered.
  - **Director stays pure (B12 pattern)** — `fallen_ok(level, fallen)`, `pick_fallen(fallen, r)`
    (returns roster INDEX, -1 when empty — _make_boss wants the index), `should_promote(t, done)`.
  - **Deferred to v2:** essence-feeding promotion trigger, demoted-boss "tell" (one signature
    phase pattern), world3d crown visual rig, whether the 8-cycle slot converts on revisit.
  - **Gotchas:** script-constant-style calls (`SpawnDirector.FALLEN_MIN_LEVEL` as function)
    don't compile from GDScript — route director calls through the `_dir()` indirection;
    `start_game()` clears the registry (test must re-arm); line endings are per-file mixed —
    `tests/_test_n2.gd` is CRLF, `meta.gd` is LF (re-check with a byte read before batch
    replaces; the N4 note claiming main.gd is LF did not hold for this session's edits).
- **N4 arena motion + themes v1 SHIPPED (tests/_test_n4.gd, 23 checks 0 FAILs; full sweep +
  _driver_run ALL DONE).** Two halves:
  - **Floor slide** — the deck's albedo `uv1_offset.x` integrates in FIXED step time: main's
    `step_game` scans for an active `WaveWall`, feeds `world3d.set_floor_flow(wall_px*60)`
    (px/s = `WaveWall.SPEED * Game.total_mult("enemy_speed") * 60`), then `step_floor_flow()`
    eases `floor_flow` toward `target + FLOOR_AMBIENT_FLOW(6 px/s)` (`lerp` k=STEP*4 ≈ 0.25 s
    τ) and moves `floor_uv_off = fposmod(off - flow*STEP/FLOOR_TILE_PX, 1)` written to
    `_floor_mat.uv1_offset`. Because it steps with the sim accumulator, chrono/bullet-time
    slows deck AND threat together (the ROADMAP coherence caveat). Direction: walls sweep
    arena −x which the MIRRORED arena→world mapping renders as world +x, so the uv offset
    must DECREASE — pinned by test; **flip the sign in `step_floor_flow` if playtest says the
    deck slides against the wall** (purely cosmetic, zero sim impact).
  - **Per-region deck themes** — `FLOOR_THEMES` (world3d.gd) maps the 10 regions onto the 3
    CC0 skins (granite_tile / blue_metal_plate / metal_plate, never back-to-back); new
    `_apply_floor_theme(idx)` swaps albedo/rough/normal + tints `FLOOR_TINT_BASE.lerp(col_b,
    0.35)` on the EXISTING slab material (no rebuild), called from `_build_p1_floor` and from
    `_apply()` (so region crossfade re-skins the deck live). `floor_skin` semantics CHANGED:
    "" (default) = theme table; any non-empty value (env `FLOOR_SKIN` or direct assignment —
    `_cap24_tex.gd` does this) still forces one skin for all regions, "none" strips to the
    plain slab. `_floor_mat` is the saved slab material ref; `FLOOR_TILE_PX=256` must match
    the build's `uv1_scale`.
  - **Gotchas:** `var x := w3d.FLOOR_THEMES[i]` fails type inference on a dynamically-typed
    owner (use explicit `: String` / `: float`); a `contains("metal_plate")` path check passes
    by accident for blue_metal_plate — compare FULL resource paths; world3d.gd and main.gd are
    LF now (the old CRLF warning is stale — re-check with a byte read before batch replaces).
- **Owed from earlier (unchanged):** user A/B listen of the N1(b) score v1 + the windowed
  visual pass (parry white-hot window, reflected bolt, B15 kinds, N10 ring outline, N5 death
  variants, and now: N4 deck slide direction + per-region deck skins — one playtest covers all).
- **N3 living skies v1 SHIPPED (tests/_test_n3.gd, 0 FAILs; _test_n5_n10 regression clean).**
  In `world3d.gd`'s P1 sky: the nebula dome drifts (+y) while the star shell now lives under a
  `P1StarRig` counter-rotating (-y) for parallax; dome brightness breathes on a slow sine and
  flares on the region-change `pulse`; a sliding window (`TW_N`=48/frame, all 800 stars in ~0.3 s)
  re-phases star scales for twinkle (per-star `{mmi,i,pos,b,s,ph,spd}` in `_tw_data` — NOT
  `_star_data`, which is an existing enemy-rig FUNCTION at ~L1726). New `SKY_FAMILY` table
  (aurora/pulsar alternating over the 10 regions) drives two new procedural families built once
  in `_build_sky_extras()`: four additive gradient aurora curtains tinted from the region's
  col_b, and a pulsar beacon (core + beam) tinted col_a with `pow(sin,24)` flashes; `_apply()`
  shows/hides + retints per region, `_animate_sky(delta)` runs from the mode_3d _process branch.
  Crystal field / ion storm families deferred. Gotchas learned: `Color.with_alpha()` does NOT
  exist in 4.7 (build `Color(r,g,b,a)`); test scripts must NOT reference autoload-dependent
  class_names (Background→player→Controls) at compile time — `load()` them at runtime instead;
  main may build the P1 sky itself (attract mode), so tests must respect the `_p1_sky == null`
  guard; MultiMesh reads use `get_instance_transform(i)`.
- **N1(b) score v1 RENDERED + INSTALLED (pending user A/B listen).** `tools/compose_region0.py`
  imports the synth primitives from gen_music.py (safe — `__main__` guard at L445) and arranges
  the original 19.2 s mono signature tune (8 bars @ 100 BPM |Am F C G| x2, chroma-verified)
  into a 16-bar 38.4 s STEREO four-act score: A statement (sparse bells) / A' answer (pluck
  arps + light kit) / B lift (fuller pads, octave-up bells, bass 5ths, snare) / A'' reprise
  (motif quote → bar-15 strip to ringing E5 bell pulling into the loop-point Am). Loop-clean
  via gen_music.render micro-fades (seam jump measured 0.0). RMS 0.133 matches the movement
  family (0.124-0.125); the old track was a +4 dB loud outlier. Installed over
  res://music.wav (6.8 MB, runtime-decoded so importer truncation is moot); ORIGINAL archived
  at archive/music_v0_handmade_19s.wav (local only — archive/ is gitignored); the original is
  also in git history: `git show HEAD^:music.wav > music.wav` restores it. Tests: _test_music_heat ALL PASS,
  driver scene ALL DONE exit 0. **Owed: user listen in windowed Godot** (fold into the pending
  visual pass). Re-render: `python tools/compose_region0.py [out.wav]`; edit the event tables
  (MOTIF_*/pads/drums) and re-render, never hand-edit the WAV.
- **N1-spike (a) DONE — MIDI→event-grid pipeline de-risked (committed).** `tools/midi2grid.py`
  (standalone by design; NOTE: gen_music.py DOES have an `if __name__ == "__main__":` guard at
  L445, so importing its synth primitives is safe — correction to the first spike note).
  Run: `python tools/midi2grid.py in.mid --json grid.json --out p.wav`.
  Validated on `corpus/moonlight_m1.mid` (BitMidi 28049, piano-midi.de/Krüger 1998 Moonlight m1):
  1144 notes / 362 s / 720 rubato tempo events (26–58 BPM) / peak polyphony 6 → grid JSON
  `{t,d,p,v,c}` per note + tempo/time-sig/key/program maps; additive-synth WAV preview renders
  continuous (RMS 0.03–0.05, tail decays), 3.8 s for a 6-min piece. **mido 1.3.3 API traps:**
  no `MidiTrack.play()` (accumulate ticks yourself, convert via tempo map), key_signature
  exposes `.key` not `.sharp/.mode`, no `mido.note_name` (local NOTE_NAMES table in the tool).
  **Verdict for N1(b):** GO. Caveats: (1) licensing — composition PD but Krüger's transcription
  is ©1998; fine as internal dev corpus (`corpus/.gitignore` commits .mid/.json, never 62 MB
  .wav renders), source ship-bound material from Musopen or hand-arrange; (2) this MIDI's key
  meta is garbage ('E' on a C♯m piece) — detect key from pitch histogram, not meta; (3) heavy
  rubato + mean velocity 45/127 — quantize/normalize before feeding game loops; (4) grid
  vocabulary maps 1:1 onto gen_music.py primitives (pad/pluck/bell/bass) for (b).
- **Next:** N4 + N2 done (same day); next per ROADMAP §3b: N9 (ship choice), then N8b (per-boss sigils). Still owed from last
  session: the in-game eyeball of parry white-hot window + reflected bolt + B15 kinds
  side-by-side (needs windowed Godot) — fold the new N10 ring outline and N5 death variants
  into that same visual pass.
- **PHASE A QUICK-WINS DONE (committed ff03c84): N5 + N10 + N8a.**
  - **N5 death FX** — dying now reads instantly and rolls by region: `death_is_singular(region)`
    (odd = singularity) in main.gd dispatches `_death_blast` (classic hull burst: triple shockwave
    rings, sparks, 40 particles, flash/shake/hit-stop/bloom) or `_death_collapse` (unfold groan,
    violet dim, `spawn_converge` wind-up → `world3d.ship_collapse(pos, done)`). The collapse rig
    (world3d.gd) is a crumpling singularity riding the #36 black-hole language: unshaded near-black
    event-horizon core + two violet edge-cage accretion rims spinning up, 0.6 s ease-in crumple,
    fires `done` on retire → `_death_implosion` (deeper boom + burst). Both crash paths
    (`_game_over`/`_enter_continue`) call `_death_explosion()`. New `Sfx.ship_death()`
    (sub-sine 95→22 Hz hull-collapse sweep, dict 19→20) + duck entry (-6 dB, 1.4 s).
  - **N10 shield polish** — player.gd `shield_pulse_t` set to 1.0 by ANY shield take
    (`shield_absorb` both branches + `try_deflect` catch), decayed 0.08/step in `update()`;
    2-D ring brightens/thickens + snaps an expanding ripple arc. world3d: bubble went
    near-transparent (alpha 0.03 base, pulse +0.12, cap 0.25) and TWO precessing edge-cage
    outline rings now carry the shape (builder `"rings"` key, drive in `_update_shield_rig`:
    brightness tracks fill, pulse spikes scale + emission). Deflector wall rides the #8 tell:
    white-hot while the parry window is open (`pw_heat`, `PARRY_WIN_3D := 12.0` mirror),
    amber once shut, emission 1.7 in-window.
  - **N8a sigil bloom shrink** — `levelup_bloom` 0.45/1.15 → 0.28/0.8 + `fast` flag through
    `sigil_bloom`/ceremony dict; fast ceremonies start fading at 30% (was 50%) so the level-up
    pop snaps instead of competing with the wave-clear ceremony. Boss-kill ceremony untouched.
  - **Tests:** new `tests/_test_n5_n10.gd` — 21 checks (region roll, ship_death stream+dict,
    PARRY_WIN_3D, pw_heat 1/0.5/0, two rig rings, collapse queue→retire→done, pulse spike/decay)
    — green; `_test_s10` +3 N8a pins; `_test_audio`/`_test_sfxvar` dict pins 19→20.
    Sweep: 46/46 `-s` suites green (`_test_nebulae` save_png headless error = known benign).
    **`_test_driver.gd` is NOT a `-s` test** — it hangs forever under `-s`; run it via the
    scene runner `res://tests/_driver_run.tscn` instead (verified green: T1–T6 ALL DONE).
    Any future sweep loop must exclude `_test_driver` or timeout each suite.
  - **Test-side lessons:** headless frame delta is tiny (~0.007 s) — a 0.6 s rig lives ~90+
    frames, so POLL for retirement instead of fixed `wait_frames`; world3d.gd continuation lines
    mix tabs + alignment spaces — `repr()` the anchor bytes before writing any batch replace;
    files are CRLF (write with `newline=""`).
- **#8 PERFECT-DEFLECT PARRY done (committed).** Holding RMB projects the deflector
  (R1 unchanged); the first `PARRY_WINDOW := 12` steps after the arc goes UP are the
  white-hot "parry now" window (`parry_age` on the raise edge, player.gd). A catch inside
  the window = PERFECT: free (no charge), bullet shots are reflected by `_parry_reflect`
  (main.gd) as a white-gold `"parry"` bolt at the nearest threat (boss2/boss/enemies, walls
  skipped), dmg 4+level; contact catches kill for free. Outside = ordinary absorb. FX: arc
  goes white-hot + halo in-window, burst ring on `parry_flash`, hit-stop 3, gold screen
  flash, new `Sfx.parry()` chime (sfx.gd, dict 18→19). `tests/_test_parry.gd` 25 checks,
  deterministic (step_game-driven like _test_blackhole) — 3× green. Regressions green:
  shield/b15/blackhole/audio/sfxvar/bulletvis + full sweep (driver via _driver_run.tscn).
  - **Bonus fix (real bug):** `_nearest_target` had `best = e.position` OUTSIDE its `if`
    → always returned the LAST enemy's position (phantom volleys + parry aim both used it).
  - **Design call:** walls never parry (`not (e is WaveWall)` at the contact call site) —
    terrain keeps the R1 contract "wall block costs ONE pip" (_test_shield pinned it).
  - Test-side lessons: `OctaDart._ready` randomizes `base_y`/`phase` AFTER any position you
    set — a straight-line projectile test threat must be TriangleChaser (pure homing, 30px
    hit_radius), not a dart, or the check is RNG luck; parry_age is 0 on the raise step
    (+1/held step) so window math is `age < PW`; parry bolt is straight-line (no homing).
  - `_test_bulletvis` counts `b.lift_px = player.air_h` occurrences in main.gd — every new
    bolt-spawn site bumps it (now 4: 3 weapons + parry reflect). `_test_audio`/`_test_sfxvar`
    pin the sfx dict size (now 19).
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
- **Sweep script rules (learned the hard way, 2026-12-14):** always pass `--headless` AND
  skip `tests/_test_driver.gd` — it matches a `_test_*.gd` glob but is `extends Node`
  (scene-runner only, run via `_driver_run.tscn`); passed to `-s` it pops a MODAL "doesn't
  inherit SceneTree" alert that blocks the loop until clicked. And non-headless runs open
  windowed Vulkan games whose real frame pacing breaks timing-sensitive checks (e.g.
  `_test_shield`'s recharge/wall race failed ~1/3 windowed, 0/10 headless).

## DOCS MAP
- `ROADMAP.md` — census (1–37) + evaluation matrix + quick-win shortlist + verify how-to
- `SESSION.md` — this file (current state only)
- `docs/HISTORY.md` — archive: ROADMAP v16, pre-slim SESSION, roadmap-old, ROADMAP_v1, dec7sess

