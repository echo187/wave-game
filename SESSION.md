## 🔧 Fix: bought continues were a silent essence drain (2026-12-10)
Player report: "essence reset mid session" after using a continue. Not a reset — the R4
sink (`_end_game`) auto-bought a continue for `CONTINUE_COST × (bought+1)` = 500 and the
UI never said so (continue screen showed only CONTINUES LEFT). Confirmed via save data:
`continues_bought: 1` in the affected lane, essence intact elsewhere. Fixes:
- `main.gd`: `last_continue_cost` var; toast on buy; free-continue branch resets it to 0.
- `hud.gd _draw_continue`: cost line under CONTINUES LEFT (spent + next price) when
  continues <= 0; `maxi(0, ...)` so a bought continue never shows "LEFT -1".
- `meta.gd save_autosave(game, slot, force)`: force flag — the buy branch now
  force-persists, since the score-guarded write could silently drop a real state change
  (bought-continue counter + essence spend) in a fresh run whose lane held a higher score.
Verified: driver run ALL DONE (main.tscn + hud parse), `_test_economy` 31 OK / 0 FAIL.

## 🔧 Follow-up: continue rework (2026-12-10, same report)
The silent buy wasn't the only problem — it also charged at DEATH, before the player
chose. Rework (player-approved): free continues (3 on normal) are spent first; once
they're gone the continue is an essence BUY charged on CONFIRM only — GIVE UP is
always free, and the offer screen now states the price and the perk up front.
- Every continue grants **+3 extra lives** (`Game.CONTINUE_LIVES = 3`) on the normal
  refill, so a continue is a fresh lease.
- Price stays `CONTINUE_COST × (Meta.continues_bought + 1)` (lifetime, rides the save,
  force-persisted). A per-run counter was tried and REMOVED: it double-counted the
  same purchase and inflated the 2nd buy to 1500.
- New test: `tests/_test_continue.gd` (SceneTree, rule-6 backup/restore) — 19 checks,
  0 FAIL: defaults, free-first, offer-charges-nothing, confirm-charges, give-up-free,
  broke→gameover, +3 lives.
- NOTE: `tests/_test2.gd` L4 expects lives=3 after a continue — stale scratch harness,
  it's now 6 (3 refill + 3 bonus). Left as-is (pre-R7, documented §-history).

## 🔧 Fix: player right-edge block (2026-12-10)
`player.gd` BOUNDS was `Rect2(40, 40, 920, 720)` since the initial commit — on the
1280-wide game space that blocked a 320px strip at the right edge and let the ship
40px below the bottom. The Nov-27 note claiming "x up to 960 = full screen" assumed
a 1000px-wide window; it never was. Now `Rect2(40, 40, 1200, 640)` (40px margin on
all sides). Only BOUNDS was wrong — enemies/bullets/shards clamp against Game.WIDTH/HEIGHT.

## ⛔ HARD RULE: test entry point
Never invoke `--script`/`-s tests/_test_driver.gd`. It `extends Node`, not
SceneTree, so Godot pops a "Can't load the script" alert and — headless, with
no one to click OK — **hangs until timeout**. This has wasted a hang twice.
The ONLY test entry point is:
```
timeout 60 C:/tools/Godot_v4.7.2-stable_win64.exe --headless --path C:/wave-game res://tests/_driver_run.tscn
```
If any test run exceeds 60s it is hanged — kill it and check the invocation,
don't wait it out.

## R7 — Controls foundation: key/mouse remapping (done 2026-12-10)

Roadmap item 2 (§0-v8). Everything input-related now routes through one autoload
instead of hardcoded keys, ready to carry R1 (shield) and R2 (chrono) bindings.

- **`controls.gd` autoload** (sibling of Meta/Sfx): 17-action table
  (`binds: ACTION -> [{kind: KEY|MOUSE, code}]`), defaults = the old bindings.
  Helpers: `pressed/just_pressed/released/matches`, `actions_for_key`,
  `actions_for_button`, `primary`, `key_label/binding_name`. Deliberately not
  Godot InputMap — JSON persistence matches the existing pattern.
- **Rebind semantics:** `rebind()` promotes existing entries, plain rebind
  FREES the old primary (alternates like arrows stay), and **conflicts
  auto-swap primaries** (e.g. binding boost to F swaps chrono onto the old
  boost key). `unbind()` clears fully (right-click during capture).
  `restore_defaults()` rebuilds the table.
- **Persistence:** `user://keybinds.json`; corrupt JSON falls back to defaults
  (tested); keycodes validated on load (note: ESC/ENTER/etc. live above
  0x400000 — the first validation range check was too narrow and would have
  rejected them).
- **Wiring:** `player.gd` — all 8 `Input.is_key_pressed` sites → `Controls.*`.
  `main.gd` — all 6 menu handlers, game/gameover/continue branches, LMB/RMB
  via `matches()`, F11, and capture interception in `_unhandled_input`
  (**presses only**; a release must not re-run capture) → `_capture_key` /
  `_capture_button`. Pause branch got a `if player:` null guard (same pattern
  as the fire branch) — harmless in prod, needed for handler-level tests.
- **CONTROLS page in settings:** action list, capture mode ("PRESS A KEY…",
  RMB clears to unbound, ESC cancels), RESTORE DEFAULTS row, `ctrl_page/
  ctrl_index/ctrl_capture/ctrl_msg` state; footers on title/hangar/pause/shop/
  slots/weapons/loadout/gameover/continue are now dynamic via
  `Controls.key_label()` so they track remaps live.

**Gotchas (new):** (1) `_handle_pause_input` only navigates the pause MENU —
pausing itself happens in `_unhandled_input`'s game branch; tests should feed
real `InputEventKey`s through `_unhandled_input` (helper `press()` in
`_test_controls.gd`) rather than call the inner handler and assert state.
(2) P is a default *alternate* of pause, so "rebind pause to P" is a promote,
not a swap — test rebinds should use a genuinely free key.
(3) `tests/_test2.gd` is a pre-R7 scratch harness (`extends Node`, needs a
`Main` node) that can't compile under `-s` — not part of the suite, ignore.

**Verification:** `_test_controls.gd` → **44/44 ALL PASS** (autoload presence,
defaults, resolution, labels, conflict-swap, unbind, persistence round-trip,
corrupt-file fallback, capture routing, remapped/default pause paths).
Full sweep green: `_test_archetypes/_test_behaviors/_test_boss_tune/_test_mods/
_test_settings/_test_tree` ALL PASS · `_test_pacing` PACING PASS ·
`_test_audio/_test_combo/_test_highscore/_test_nebulae` exit 0.

## Boss escalation rework #2 + score-gap bump (done 2026-12-09)

Playtest #2 reshaped the boss ladder and slowed boss cadence (triple shot racks
score too fast — fights were chaining almost instantly):

- **Cadence:** `BOSS_FIRST`/`BOSS_GAP_BASE` 1200 → **1400**, `BOSS_GAP_STEP`
  100 → **150**, cap 5000 → **6000**. `main.gd` init/reset literals synced.
- **Ladder:** bosses 1–3 solo (no escorts) → escorts from the **4th boss**
  (`BOSS_ESCORT_COUNT := 4`) → duos from wave **10** (`BOSS_DUO_LEVEL`), with
  the **first duo escort-free** (new `duo_count` var; escort gate:
  `boss_count >= 4 and (boss2 == null or duo_count > 1)`) → duos with escorts
  after that → boss archetypes roam the standard spawn pool as elites from
  wave **15** (`BOSS_ELITE_LEVEL`; pool weight 4, HP `26 + level*2`, radius 42,
  `elite = true` suppresses phase banners/music swaps).
- **Old gate removed:** `BOSS_ESCORT_LEVEL` is gone (was a wave-based escort
  gate; now escorts are boss-count-based).
- **Gotcha (re-confirmed + new):** test scripts must NOT reference boss
  `class_name`s (`is Boss`) — the `-s` loader compiles static deps before
  autoloads exist, poisoning the boss scripts for the whole run
  (`Identifier not found: Game`). Duck-type on `e.get("elite")` instead.
  Also `--check-only` reports `Game`/`Meta` autoload errors as false positives.

**Verification:** `_test_boss_tune` → **19/19 OK** (threshold/gaps ×4 incl. cap,
charge halving ×5, L1 solo vacuum, first-duo no-escort, second-duo escorts,
elites in L15 pool / none added at L10) · `_test_pacing` PACING PASS (literals
resynced to 1400/150/6000) · sweep green (`_test_combo`/`_test_mods`/`_test_behaviors`/
`_test_settings`/`_test_archetypes`/`_test_nebulae`: 0 fails).

## Boss pacing retune — later bosses, charge-shot nerf, escorts (done 2026-12-09)

Three playtest-driven changes:

1. **Bosses appear later.** First boss 600 → **1200**; gap `600 + 60·lvl` →
   `1200 + 100·lvl`, cap 3000 → **5000**. Constants now live in `game_constants.gd`
   (`BOSS_FIRST / BOSS_GAP_BASE / BOSS_GAP_STEP / BOSS_GAP_CAP`) so save-load and tests
   can't drift from main. Legacy-save floor in `meta.gd::_apply` synced to `BOSS_GAP_BASE`.
2. **Charge shot −50% vs bosses.** New `main.boss_damage_for(b)`: charge-type bullets deal
   halved (floor 1) damage to bosses only — the blast is unchanged vs everything else.
   The pierce was the real culprit: a charge shot re-hits the boss *every overlapping frame*.
3. **Boss escorts.** The spawn director used to be fully gated behind `boss == null` (boss
   fights were a vacuum). From director level `Game.BOSS_ESCORT_LEVEL` (5) onward, standard
   enemies trickle in during boss fights at 3× the ambient interval; set-pieces still pause.

**Gotcha (new):** `boss_gap()` and the director read **`main.level`** (the director's level),
not `player.level` — tests must set `main.level`. (Also re-confirmed: autoload ids don't
resolve in `-s` tests, so the pacing test mirrors the constants as literals.)

**Verification:** new `tests/_test_boss_tune.gd` → **11/11 OK** (threshold, gap formula ×3,
charge halving incl. floor, normal/hyper untouched, L1 vacuum, L6 escorts spawn).
Full sweep green: `_test_pacing` PACING PASS (updated to new literals) · `_test_mods` 0 ·
`_test_combo` 0 · `_test_behaviors` ALL PASS · `_test_settings` ALL PASS.

## Settings test repair — 7 failures → ALL PASS (done 2026-12-09)

The stale `_test_settings.gd` failures (pre-existing, stash-verified) split into **one real
regression + six stale expectations + one headless crash**:

- **Real bug — lost `KEY_O` pause shortcut.** `main.gd`'s own comment documented "pause screen (O)"
  but `_handle_pause_input` had no `KEY_O` branch (dropped in the pause-menu refactor). Restored:
  `elif kc == KEY_O: open_settings("paused")`.
- **Stale hardcoded indices.** The `nebulae` option was inserted at index 3 of `SETTINGS_OPTS`,
  shifting fps 3→4, so every `_settings_cycle(3)` hit nebulae and `settings_value(3)` returned
  nebulae's ON/OFF. Test now resolves indices via `SETTINGS_OPTS.find(...)` — order-independent
  forever. Same for the hangar-options check: SETTINGS lives on the **title** menu now
  (`title_options()`), not the hangar; test updated to match the documented intent.
- **Headless capture crash.** `_on_frame` frames 6/10 called `get_image()` unconditionally; under
  `--headless` it errors *and can hang* the dummy renderer. Guarded with
  `DisplayServer.get_name() != "headless"`.

**Gotchas (new):** `OS.has_feature("headless")` is **NOT true** under `--headless` — use
`DisplayServer.get_name() == "headless"` instead. And `get_image()` under headless can hang, so
guard *before* calling it, not null-check the result.

**Verification:** `_test_settings.gd` → **25/25 OK, ALL PASS, exit 0, clean output**. Full sweep:
`_test_mods` 0 fails · `_test_pacing` PACING PASS · `_test_combo` 0 failures · `_test_behaviors`
ALL PASS. (Windowed run still regenerates `_set_menu.png`/`_set_settings.png` as before.)

## T1: mod expansion 5 → 12 with tradeoffs (done 2026-12-09)

Seven new mods, every one a real tradeoff, unlock ladder L7–13:

- **glass** GLASS CANNON (L7): dmg ×1.5, max shield −1 (floor 1)
- **heavy** HEAVY HULL (L8): max shield +2, speed ×0.8
- **chronovore** CHRONOVORE (L9): chrono_max +50, chrono_recharge ×0.7
- **berserk** BERSERK (L10): dmg ×1.5 while `shield_hp <= 1` (conditional)
- **scavenger** SCAVENGER (L11): essence ×1.5, powerup drop rolls ×0.6
- **scholar** SCHOLAR (L12): XP ×1.5, dmg ×0.85
- **runner** RUNNER (L13): speed ×1.2, boost stamina drain ×1.5

Architecture: `player.dmg_mult()/speed_mult()/essence_mult()/drop_mult()` are the single home for
loadout math (stack multiplicatively — glass+berserk = 2.25). `Meta.recompute()` gained loadout
deltas for ceiling stats (glass/heavy/chronovore) since it already owns shield/stamina/chrono.
`unlocked_mods()` + `level_up()` now derive from `MOD_UNLOCK` — future mods are dict entries only.
Effect sites wired: `add_bullet`/`fire_charge` (×`dmg_mult()`), `_collect_shard` (×essence),
both `randf() < e.drop_chance` rolls (×drop), movement `power` (×speed), boost drain, `add_xp`.

**Bug fixed en route:** `_cycle_equip` never recomputed stats — new `_apply_loadout_stats()` in
main.gd recomputes + clamps shield/stamina/chrono after every swap (equipping glass used to leave
`shield_hp` above the new max).

**Gotcha (new):** in `--script`/`-s` test mode the entry script cannot resolve autoload identifiers
(`Game`/`Meta`) at compile time — fetch them at runtime via `root.get_node("Game")`.
Also: `var x := p.some_var` fails to infer when `p` is untyped — annotate explicitly in tests.

**Verification:** `tests/_test_mods.gd` → **39/39 OK** (dict integrity, unlock ladder, recompute
deltas + glass floor, all multipliers incl. conditional/stacking, absolute bullet-damage checks with
`damage_mult=1`, sharpshot/overdrive regressions, swap-recompute+clamp, charge-shot path).
`_test_pacing` PACING PASS · `_test_combo` 0 failures · `_test_behaviors` ALL PASS · headless scan
exit 0. `_test_settings.gd` shows 7 failures — **reproduced identically on stashed baseline**
(pre-existing: hangar SETTINGS row, headless fps cap, pause→settings nav); left untouched, needs
its own pass.

## Enemy behavior depth — G4.1 (done 2026-12-09)

Three new enemy archetypes, each with a real 3-D proxy:

- **`prism_striker.gd`** (cyan down-tetra, L3+): flies in, holds station at
  `WIDTH - 170`, strafes on a sine, fires 3-round aimed bursts every ~60f,
  then exits left. HP 4+, drops `energy`.
- **`tetra_bulwark.gd`** (large indigo dodeca, L4+): slow tank — crawls at
  0.55x speed while `base_y` tracks the player's lane. HP 12+, big hitbox,
  drops `health`. No shots; threat is mass.
- **`hex_skitter.gd`** (emerald cube, L2+): dodge archetype — scans
  `game.bullets` each frame; when a bullet is inbound within 110px on a
  closing trajectory it slips along the bullet's perpendicular (decaying
  impulse, 40f cooldown). HP 2+, drops `xp`.

New solid: **`hexa`** (cube) added to `Fx3d.solid_data` + `world3d` proxy
kinds `striker`/`bulwark`/`skitter` (meshes: tetra_down / dodeca / hexa).

Director wiring: spawn pool (skitter L2+, striker L3+, bulwark L4+),
`_spawn_of`, `place_at`, update dispatch, and set-piece scripts —
swarm now carries a 3-skitter echelon, nova storm a striker anchor.

**Verified:** `tests/_test_behaviors.gd` **17/17 ALL PASS** (hang-guarded:
whole suite in one `_on_frame`, abort → force-quit). `_test_archetypes.gd`
**23/23** regression green. Boot scan: 0 script errors. Capture
`_cap22_behaviors.png` (all three on screen).

**Gotchas learned this session:**
1. **New `class_name`s must be registered before `--script` tests run** —
   a one-off `Godot --headless --path . --editor --quit` rescans
   `global_script_class_cache.cfg`. Without it main.gd fails to parse with
   "Could not find type" for the new classes.
2. **A SceneTree test hangs forever if a step throws** — `quit()` inside
   `_on_frame` is never reached. Always add the abort guard
   (`if done and not finished: quit(1)`).
3. `--check-only` cannot resolve autoloads (`Game`) — even on shipped,
   working scripts. It is NOT a validation gate; run the real test.
4. `-s` tests: no `class_name` refs (autoloads don't exist at compile
   time); match on script `resource_path`. `var x := <untyped>` is a parse
   error — annotate explicitly.
5. Test boot ritual that works: `start_game()` inside `_on_frame`, then
   `state="game"`, `director_cd=1000000`, `next_boss_score=100000000`,
   `set_process(false)`, manual `step_game()`.

## Wave director — set-piece archetypes (G3.9, done 2026-12-09)

`main.gd`: every ~18–28 s of ambient drip (level 2+, never during a boss) the
director pauses the linear `spawn_interval` spawns and runs one scripted
set-piece, chosen so no archetype repeats back-to-back:

- **WALL GAUNTLET** — 4 breach walls (each carved with a guaranteed 2-cell
  opening) staggered 150 frames apart, dart runners threading the seams.
- **SWARM** — two 5-chaser V formations (verified spread >= 120 px at spawn)
  plus dart lines, 18 hostiles total.
- **NOVA STORM** — vanguard of 5 novas at staggered lanes (a real barrage;
  bullets verified live on screen), spinner sweep, and a golem added at
  level 4+.

Mechanics: `setpiece_script` is a `[frame, kind, x, y]` row list stepped by
`_step_director()` inside `step_game`; `x/y = -1` keeps the script's edge
spawn, otherwise `place_at()` repositions the just-spawned enemy (and its
`base_y` so sine weaves stay centered). A 150-frame tail after the last row
lets the moment breathe before the drip resumes; a boss appearance aborts
the piece; `start_game()` (and therefore save loads, which call it) resets
all director state. `setpiece_spawned` dict is the test seam.

**Verified:** `_test_archetypes.gd` **24/24** — deterministic harness
(`set_process(false)` + manual `step_game()`, like `_test_driver.gd`): counts
per archetype, breach carving, tail hold, drip pause (no ambient leak),
cooldown re-arm, V-formation geometry, `place_at` on nova/dart/wall, level-4
golem gate, no back-to-back repeats, level-1 gate. `_test_pacing.gd` 14/14
unchanged; headless scan 0 script errors. Captures: `tests/_cap21.gd` ->
`_cap21_gauntlet/swarm/storm.png` (windowed).

Gotcha found: `-s` test scripts compile **before** the Game/Meta autoloads
exist, so referencing enemy `class_name`s (WaveWall etc.) in a test hard-fails
the whole load ("Failed to compile depended scripts") — match on
`e.get_script().resource_path` instead. Also: freed instances linger in
`main.enemies` until idle — `queue_free()` + a step, or `free()` + `erase()`,
before dropping manual spawns.

## Housekeeping — repo tidy (done 2026-12-09)

No gameplay change. Repo hygiene pass, verified with a headless Godot scan
(`--headless --quit`, exit 0, no script errors):

- **`tests/`** — all capture/test harnesses moved out of the root: `_cap5..16.gd`,
  `_test_*.gd`, `_probe*.gd`, `_dbg.gd`, `_caps.gd` + the five scratch scenes
  (`_t3/_panel/_ship/shot2/test.tscn`). Their `res://` script refs updated;
  run commands are now `Godot --path . -s tests/_capNN.gd`.
- **Deleted** — ~34 MB of regenerable `_*.png` captures + orphan `.import` stubs,
  `shots/`/`_shots/`, orphan `.uid` files (`_cap3d`, `_probe_audio`), and scratch
  run outputs (`_diag.txt`, `_nb_out.txt`, `_out.txt`, `_pacing.out`, logs).
  Tracked `_g34_*_s.jpg` verification shots kept.
- **`archive/`** — legacy Python prototypes (`Wave Game/` folder) moved here and
  gitignored.
- **`.gitignore`** — added `archive/`, `_*.txt`, `_*.out`.
- **Git ownership** — repo is owned by `CHONKY\Echo` but work now runs as
  `echoe`; `safe.directory = C:/wave-game` added to BOTH `C:\Users\Echo`
  and `C:\Users\echoe` `.gitconfig` so git works under either account.

## G3.5/G3.6 — arena edge as light (not lines) + ship aim axis fix (done 2026-12-09)

Two user-reported defects fixed and capture-verified (`_cap15.gd`, snaps
`_g35_rim.png` / `_g35_boss.png` @ 1600×700 side-veil window, zero engine errors):

- **"No lines" restored (G3.5 revised)** — the G3.5 arena grid/rim-line/corner
  brackets were exactly the "lines someone drew on the screen" look the user
  rejected back at G2.0 (`a75a5e8`). All three line systems deleted
  (`arena_grid.gdshader` removed). The boundary is now ONE additive gradient
  quad (`arena_glow.gdshader`): alpha peaks on the arena rectangle and fades
  over 30px both ways, premultiplied `blend_add`, `depth_draw_never`. Reads as
  light falling away from the field; the 2-D letterbox veils finish it. No
  drawn lines anywhere.
- **Ship aim was mirrored (G3.6)** — the G3.2b "fix" used
  `Basis(Vector3.FORWARD, ...)`, but Godot's `Vector3.FORWARD` is **(0,0,−1)**,
  so the rotation ran about −Z and flipped left↔right (mouse right → nose
  left). The old "verification" was hand-math that assumed the wrong axis
  convention. Now `Basis(Vector3.BACK, -facing - PI/2)` — verified:
  facing 0 → apex +X, facing π/2 → apex −Y (world down). Lesson: verify basis
  math against Godot's axis convention, not from memory.
- **Harness improvement** — `_cap15.gd` parks the cursor down-right of the ship
  at frame 30 (via inverse `_mouse_to_world`) so aim is checkable in the snap.

## G3.4 — camera & light pass (done 2026-12-09)

Camera & light pass, all four roadmap items shipped and screenshot-verified
(`_cap14.gd`, 5 snaps `_g34_*.png`, zero engine errors):

- **Perspective tilt** — world3d camera now rides at `tilt_pitch = -11°` plus a
  slow sway that leans with player velocity (`_cam_pitch = lerp toward
  -11 + sway`, per-frame in `_update_camera`). Solstice dodecahedron reads 3-D
  without any gameplay-plane distortion (projection sync already existed from G3.1).
- **Bloom** — `bloom_env` WorldEnvironment: `glow_enabled`, `glow_intensity 0.9`,
  `glow_bloom 0.25`, tonemap filmic, warm ambient (color source, energy 0.35).
- **Fake DoF** — THIS BUILD HAS NO `dof_blur_*` ENV PROPS and NO `PointLight3D`
  (probe: `probe47.gd`; same class of gap as the vignette_* note). So the defocus
  is `focus_blur.gdshader`: 12-tap golden-angle radial blur on the `bg3d_rect`
  display surface only. `dof_t` eases to 1 while paused (menu sits on a soft world,
  HUD stays crisp), `dof_pulse` spikes 0.85 on boss death and decays. amount≈0
  skips all taps via branch (no `return` in processor fns — that's a compile error
  in 4.7 and killed the first shader run).
- **Dynamic lights** — `flash_light(pos2d, color, energy, radius, decay)` pool of 8
  OmniLight3D children of world3d (`_flash_lights`, per-frame decay via
  `_sync_flash_lights(delta)`; world-space z placed at the gameplay plane).
  Wired into: enemy death boom (warm pop, energy 0.06), boss death throes (gold,
  0.9), `boss_flash` phase turns (magenta), player crash (red), nova/dash cast
  (cyan). Verified: `_g34_light.png` shows the kill flash lighting the scene.

Files: `focus_blur.gdshader` (new), `world3d.gd` (+tilt, +bloom env, +light pool),
`main.gd` (dof vars + `_process` easing + 6 hook calls + aspect param in
`apply_display`), `_cap14.gd` (new), ROADMAP/SESSION updated.

Verified states: field baseline crisp (skip path), kill-flash lit, pause defocus
(2-D world + HUD stay sharp = Max Payne rule), boss-death pulse + recovery.

# Wave Game — Session Continuation File
_Last updated: 2026-12-09 — **G3.3b landed**: every projectile, enemy orb, essence shard and
powerup drop now renders as a real 3-D proxy (census-verified via `_cap13.gd`, zero errors).
The full 3-D handoff covers ship, all six enemies, boss, bullets/shards/drops; only WaveWall
(cell barrier) and particles stay 2-D by design. Next: G3.4 camera & light pass._

> **Read this first:** ROADMAP.md is the source of truth for what exists and what's open.
> This file is the running log of decisions + gotchas. Both were refreshed 2026-12-08.

## Project basics
- Godot 4.7.2 (Forward+) project at `c:/wave-game`, launched via `run_game.bat`
- Godot binary: `C:/tools/Godot_v4.7.2-stable_win64.exe`
- Main scene: `main.tscn` → `main.gd` (Node2D with game loop)
- **`Game` is an AUTOLOAD** (`project.godot` → `Game="*res://game_constants.gd"`), NOT a `class_name`.
  Consequence: `--check-only --script res://X.gd` on a single script reports a FALSE-POSITIVE
  "Identifier not found: Game" — ignore it; verify with a full-scene run instead.
- This Godot build has **no `Environment.vignette_*` properties** (verified via property list).
  Vignette is therefore drawn by the HUD, not the Environment.

## Files
- `main.gd` — game loop, effects (shake/hit-stop/flash/trails/rings/particles), banners, boss trigger
- `hud.gd` — menu, HUD, vignette texture, banner renderer
- `player.gd`, `boss.gd`, `projectile.gd` (incl. `"charge"` type), `powerup.gd`
- Enemies: `triangle_chaser.gd`, `merkaba_mine.gd`, `wave_wall.gd`
- `fx3d.gd`, `particle.gd`, `background.gd`/`background_generator.gd`, `sfx.gd`, `music.gd`
- `game_constants.gd` — autoload (WIDTH/HEIGHT/CENTER, mod data)

## Done + approved by user
- **G3.2b + G3.3a + G3.3b — 3-D conversion sweep done** (2026-12-09, commits `e699048`,
  `5c82294`, + this one): ship aims at the mouse (true facing), enemies render as faceted
  per-face-normalled solids (`_faceted_mesh`: unindexed tris + explicit normals kill the
  "washed-out square" look), boss scale double-count fixed. Six enemy types converted to
  proxies: chaser=tetra 68px, mine=merkaba 68px (dual-hue + gen-1 shard `scale`), spinner=ico
  52px, nova=stellated star 48px (`_star_data`), golem=dodeca 84px; WaveWall stays 2-D (cell
  barrier, not a solid). G3.3b: projectiles → octa heads (`bullet`, px 10-24 by type), enemy
  orbs → octa (`ebullet` 12px), essence shards → diamond bipyramid (`shard` 16px, `_shard_mesh`),
  powerup drops → per-type solids (`drop` 26px: `_drop_mesh` shield=ico/invincible=merkaba/
  speed=star/health=tetra/energy=sierp/stamina=cube/xp+weapon=octa) with matching tinted cages.
  `_sync_entity_proj` refactored to the shared `entity_visual()` contract (spin/col/scale/**off**
  keys; `off` is arena-px bob converted by live `_px2u`) with `dart_visual` kept as OctaDart-only
  fallback. Every small entity spawns with `.game = self` set BEFORE `add_child` so its `_ready`
  registers (`current_scene` is null under `-s` harnesses — that's why the back-ref is mandatory).
  2-D `_draw` gated by `has_entity()` (bullets keep only the trail line under the head).
  **Gotchas:** `Object.get()` takes ONE arg in 4.7 (no default — null-guard instead);
  harness census must run at f48 BEFORE the f50 boss trigger (boss entrance wipes the field);
  `--check-only` on a lone script false-positives `Identifier not found: Game` (autoload).
- **G3.1 pipeline proof — octa_dart in true 3-D** (2026-12-09): dart 2-D nodes self-register a
  `MeshInstance3D` proxy with `world3d` (`_ready`/`_exit_tree`); `world3d` re-projects every proxy
  each frame onto a **camera-locked gameplay plane** (PLANE_DIST 2.0 in front of the backdrop
  camera; `_px2u = screen_s · 2·PLANE_DIST·tan(fov/2) / vp_h`, y-flipped for CanvasItem). The
  plane anchors on the **live 2-D camera** (`world3d.cam2d` = main's `cam`, pushed from both
  `_setup_post` and `_setup_world3d`) so darts stay glued through look-ahead pans, chrono dolly,
  zoom punch and shake. Entity scale parity via unit-octa AABB span → `ENTITY_PX` (40 px); chroma
  hue/desat-on-hit + spin `Basis` mirrored per-frame; 2-D `_draw` gated off by `has_entity()`.
  Shared `OmniLight3D` rides the first dart as the lighting proof. **Verification** (`_cap12.gd`,
  windowed+timeout): `unproject_position` vs expected 2-D layer px = **0.00 px on all 3 darts**;
  rendered green-pixel centroids within 1.2 px; zero runtime errors. Godot 4.7 API gotchas found
  the hard way: `OmniLight3D.light_energy` (not `energy_multiplier`), `mi.basis` (not
  `mi.rotation`), `Camera3D.unproject_position(Vector3)` is world→screen (2 args total; the
  `project_position` name is the inverse), packed-index `PackedInt32Array` flat format.
  Collision/hit math untouched — still pure 2-D. Next: G3.2 (ship + bosses as meshes).
- **G2.0 fake-3-D line strip + true-3-D plan** (2026-12-09): user rejected the 2.5-D line
  look ("lines someone drew on the screen") and chose **real 3-D** as the go-forward path.
  `background.gd` lost the perspective floor grid (`_draw_grid`/`grid_offset`), the merkaba
  deco (`_draw_structure`), the wireframe distant props (`_draw_distant`/`_init_distant`), and
  star sparkle cross-lines (halo-only now) — 401→286 lines, backdrop is pure nebula/bokeh/space.
  Verified via `_cap8.gd` (`_g20_menu.png`/`_g20_play.png`), 0 errors. ROADMAP §G2 rewritten as
  a phased **G2.0–G2.7** conversion plan (Camera3D shell → floor/sky → ship mesh → enemy meshes
  → lighting/bloom → particles → HUD), each slice capture-verified before the next. Entity
  wireframes (ship/enemies/aegis) intentionally left until meshes replace them (G2.3+).
  Gotcha: `--headless` capture hangs on `get_viewport().get_texture()` — run windowed + `timeout`.
- **3D-fidelity sprint part 2** (2026-12-09): `atmosphere.gd` (NEW, z_index 6 in the graded
  world) — two drifting foreground nebula veils + vignette wash (parallax separation, ROADMAP
  item-3 veil half) and radial warp streaks swept from the vanishing point while sprinting
  (driven by new `player.is_boosting`). `projectile.gd` depth ribbon: world-space `hist`,
  tapering quad strip whose older points shrink toward arena centre + lift (G1.4). Harness
  lesson: `Input.parse_input_event` with `InputEventKey{keycode, pressed}` DOES feed
  `Input.is_key_pressed` in a windowed `--script` run (set `physical_keycode` too). Note:
  stamina drain (1.05/process-frame, input-branch only) is mostly out-regen'd by the
  +0.6/frame regen — sprint is nearly free unless spamming; pre-existing balance quirk,
  left untouched.
- **3D-fidelity sprint part 1** (2026-12-09, commit `811ccea`): **G1.3 camera director** in
  `main.gd` (look-ahead pan `cam_look`, impact zoom-punch `cam_zoom_pulse` via `add_shake`,
  chrono dolly `cam_dolly`; `_mouse_to_world` reads cam live → aim unaffected) + **G1.2-lite
  perspective floor** in `background.gd` (true floor plane + fog gradient + sun glitter replaces
  the side-fan grid; base gradient overscans 48px + end caps — must stay <60px or spawn pop-ins
  show past the letterbox bars). Verified via windowed capture: pan/roll/punch/dolly telemetry +
  `_g1_move.png` / `_g1_chrono.png`. Godot 4 API gotchas hit: `lerp()` → Variant (use `lerpf`),
  no `Color.with_alpha` (use `copy()` + `.a`), per-vertex colors need `draw_polygon` (the
  `draw_colored_polygon` overload takes a single Color).
- **Tier-1 visual polish** (all in `main.gd`): neon bloom (WorldEnvironment), bullet trails,
  particle bursts, shockwave rings, screen shake, hit-stop, screen flash. User approved.
- **Powerup spawn fix** (they had been missing). User approved.
- **Charge shot** (Mega-Man blaster style): ~0.9s hold → golden bolt, 4× damage + pierces
  (`projectile.gd` type `"charge"`, player charge logic, `Sfx.charge_ready/charge_shot`).
  User said "looks good" → approved moving to Tier 2.

## Tier-2 status
- [x] **1. Vignette** — radial-gradient texture built in `hud.gd::_make_vignette()` (160×128
  pixel loop, squared falloff), drawn over gameplay+HUD and under the banner via
  `draw_texture_rect` in `_draw()`. (First attempt via `env.vignette_enabled` FAILED — property
  doesn't exist in this build; HUD-drawn version is the working one.)
- [x] **2. Wave transition** — `main.gd::show_banner(text, sub, col, dur, slow)` sets banner state
  + optional slow-mo (`time_scale` scales `acc` in `_process`, recovers via `lerpf` with
  `exp(-delta*6)`). "WAVE %d" banner fires on boss death with slow-mo. Rendered by
  `hud.gd::_draw_banner()` (glow band, accent rules with diamond ends, subtitle, fade in/out).
- [x] **3. Boss entrance** — boss trigger in `main.gd` now also: red "WARNING / BOSS APPROACHING"
  banner (slow-mo), dark flash, shake. `boss.gd::update()` "enter" state drops an orange trail
  via parent `spawn_trail`.
- [x] **4. Enemy danger colors** — `triangle_chaser.gd` now hot-orange `Color(1.0,0.52,0.12)`;
  `merkaba_mine.gd` fixed warm palette (gen0 crimson/ember, gen1 orange/red, gentle hue wobble).
  Boss + wave_wall were already warm. Cool-cyan player is now the only calm thing on screen.
- [x] **5. Powerup personality** — `powerup.gd` now draws a distinct glyph per type: W=double
  chevron, S=hexagon, I=3 rotating dashed rings, B=lightning bolt, X=seed ring+core (small label
  under each). `sfx.gd::pickup_whoosh()` added; wired as `"pickup"` in `main.gd` and played on
  collect alongside the existing `powerup` arpeggio.
- [x] **6. HUD styling** — `hud.gd`: SCORE glow underlay, `_bar()` helper (backing+glow+fill+
  diamond end-cap) for XP/stamina/shield-recharge/boss, `_pip()` diamond pips for WPN, `_hex()`
  hex pips for SHD, diamond anchor by the score cluster. Boss bar now uses `_bar` + end diamonds.

## Verified this session (end state)
- All scripts parse; full scene runs headless with **0 script errors**.
- Captures on disk (real renders, ~198KB each): `_w_warning.png` (boss warning banner),
  `_w_waveup.png` (WAVE 2 banner), `_w_vignette.png` (steady gameplay + vignette).
  (`view_image` couldn't open them from `c:/wave-game` before — it only sees the sandbox
  working dir; copy them there first if visual review is needed.)
- Bug fixed this session: `hud.gd::_make_vignette()` inner-loop body was under-indented
  ("Expected indented block after for") — now fixed and verified.

## How to verify (headless capture pattern)
Write a temp SceneTree script `_cap.gd`:
```gdscript
extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _snap(name: String):
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("res://" + name)
func _on_frame():
	f += 1
	if f == 6:
		main.start_game()
		main.score = 599          # forces boss trigger next step
	if f == 26:
		_snap("_w_warning.png")
		if main.boss:
			main.boss.hp = 1
			main.boss.check_hit(main.boss.position, 99)   # boss death → WAVE banner
	if f == 60:
		_snap("_w_waveup.png")
	if f >= 160:
		quit()
```
Run: `timeout 60 "C:/tools/Godot_v4.7.2-stable_win64.exe" --path . --script _cap.gd`
Then `rm _cap.gd`. PNG size sanity: real render ≈ 190KB+; ~4KB = scene failed to load.

## System #1 — Hangar / persistent meta-progression (DONE, verified 0 errors)
- User agreed to build ONE system at a time, each made robust. This is the first.
- **`Meta` is a NEW AUTOLOAD** (`project.godot` → `Meta="*res://meta.gd"`), a `Node`. Owns:
  - `essence` (currency), `ranks` (per-upgrade level), `UPGRADES` catalog (6 entries).
  - `restore()` (was named `load()` — **renamed because `load()` collides with Godot's
    global `load(path)` and broke parsing**; now `restore()`). `save()` writes JSON.
  - `rank_of / max_of / can_buy / buy / cost_of / reward_for / apply_to_player`.
- **6 permanent upgrades** (complement the per-run mods, don't duplicate them):
  Hull Plating (+max shield), Reactor (+max stamina), Overcharge (+1 weapon Lv),
  Damage Core (+12% dmg), Second Wind (revive once/run), Attunement (+15% essence).
- **Wiring:** `main.gd` — `shop_index`, `last_essence_earned`; `_handle_menu_input` (W/S select,
  D/Enter buy, Space start); `_end_game` awards `Meta.reward_for(score, level)` (Second Wind
  revive consumes a `revives_left` and continues instead of game-over); `start_game` calls
  `Meta.apply_to_player(player)`. `player.gd` — `damage_mult`, `revives_left`; `main.gd::add_bullet`
  + `fire_charge` apply `damage_mult`. `sfx.gd` — `denied()` buzz. `hud.gd::_draw_menu` is now
  the hangar (essence balance + upgrade list w/ rank pips + BUY costs + selection band).
- **GOTCHA (real bug, fixed):** `JSON.parse_string` returns **floats, not ints** (`a=5.0`).
  So `typeof(e) == TYPE_INT` silently fails and nothing loads. `restore()` now accepts
  `TYPE_INT or TYPE_FLOAT` for both essence and ranks.
- **GOTCHA (test-harness only):** a standalone `--script` SceneTree can't resolve the `Meta`
  global by name at compile time (yet `Game` can) — but the **game scene loads fine** and `Meta`
  resolves in scene context. Reach it via `get_root().get_node("Meta")` in tests.
- **Verified headlessly:** menu render, buy (hull+overcharge), stat application
  (shield_max 4 / weapon 2 after hull+overcharge), revive (state stays `game`), 2nd death →
  gameover, purchase denial, save/load round-trip (essence 30 / hull rank 1 restored). 0 script errors.
- **Hangar is the HUB (fixed a real bug):** originally game-over → Space jumped straight into a
  new run, so you could NEVER return to the shop to spend essence. Now the `gameover` state has
  its own input branch in `main.gd::_unhandled_input`: **Space → `state="menu"` (return to
  Hangar)**, **Enter → `start_game()` (instant retry)**. `hud.gd::_draw_gameover` text updated to
  match. Verified: death→Space→menu→Space→game, and death→Enter→game. 0 errors.

- **Hangar redesign (user-requested): spend without dying + return anytime + level-scaled growth.**
  - New `"hangar"` state in `main.gd`. **H key** opens it from anywhere in a run (game pauses, run
    preserved); H / SPACE / ESC / P closes & resumes. Main menu is still the Hangar (start screen).
  - `hud.gd::_draw_menu` → `_draw_hangar(resume: bool)`: `resume=false` = start screen, `resume=true`
    = dimmed overlay over the paused game with a "H / SPACE to RESUME" prompt. Dispatch updated.
  - `_handle_menu_input` → `_handle_hangar_input`: W/S nav, D/Enter buy (now also `Meta.recompute`
    live when in `hangar`), H/ESC close (mid-run) or SPACE start (menu). Persistent "H HANGAR" hint in HUD.
  - **Level-scaled growth:** `meta.gd` gained `level_factor(level) = 1 + 0.15*(level-1)`; `apply_to_player`
    → `recompute(p)` (idempotent, scales shield/stamina/damage by level, weapon = overcharge + W-pickups,
    damage = 1 + (0.12*rank + 0.05*rank^2)*factor). `essence_reward` also scales with level.
  - `player.gd`: added `weapon_powerup` counter; `level_up()` now calls `Meta.recompute(self)` instead of
    hard-coded +1/+10 (so purchased gear scales with level). Weapon pickup in `main.gd` now does
    `player.weapon_powerup += 1; Meta.recompute(player)` (was `weapon_level = mini(3, +1)`).
  - Verified headless (0 errors): menu→SPACE→game, H→hangar, buy hull live (rank2→shield5), H→resume,
    hull shield_max L1=5→L5=10, weapon 2→3 on W pickup.

## Enemy signature powerup drops (DONE, verified 0 errors) — 2026-11-27
- Each enemy type drops its own powerup on death at the kill spot:
  - TriangleChaser → **speed** (30%) · MerkabaMine → **shield** (40%) ·
    WaveWall per cell → **weapon** (12%) · Boss → **invincible** (guaranteed)
- Fields `drop_type`/`drop_chance` live on each enemy class (extensible for new enemy types).
- `main.gd::_spawn_drop(type, pos)` spawns a PowerUp at a spot — **re-asserts position after
  add_child** because `PowerUp._ready` parks it off-screen right (same _ready trap as enemies).
- Ambient spawner backed off: 22%→10% chance, drought 5→8 (hybrid: random + enemy-carried).
- Verified: all four drop types land at the kill spot, on-screen, correct type.
- **Test gotchas hit:** mine hp=2 takes 1 dmg/hit (needs 2 bullets); powerups drift off-screen
  and free themselves, so test waits must use baseline-relative counts, not absolute size.

## Essence v2 (DONE, verified 0 errors) — 2026-11-27
- Kills drop floating **essence shards** you collect (chaser 2×3, mine 2×4, wall cell 1×1,
  boss ring 10×8). Drift + bob + fade ~8s. Magnet mod pulls them. Deeper waves +10%/lvl,
  Attunement +15%/rank. New `Sfx.essence()` chime. Live "ESSENCE N" HUD counter.
  Saved on death AND on hangar exit (no mid-run loss).
- Files: `essence_shard.gd` (new), `meta.gd` (`shard_value`), `sfx.gd` (`essence`),
  `main.gd` (shards array, `_collect_shard`, spawn hooks, shard loop), `hud.gd` (counter).
- **Follow-up (this turn):** player `BOUNDS` widened to full screen (40px margin, x up to 960);
  **shooting a shard collects it** (charge shot pierces, like enemies). Verified via test driver.

## Sierpiński ship sprint + code audit (recorded 2026-12-04)

Code audit of the 2026-11-28 sprint (files touched after ROADMAP v2 was written at 09:20):
- **Ship**: `fx3d.gd` rewritten to a depth-aware pipeline (perspective `_project_full`, face fills,
  z-based edge width/alpha, painter pass, ~700L). New `sierp()` Sierpiński-tetrahedron primitive —
  the player ship: apex locked to facing, spin scales with velocity/boost, cycling chroma hue.
  `player.gd` draws sierp afterimage ghosts, `bubble()` shield pulse, charge orb at apex.
- **Weapons**: 4 fire modes in `main.gd` (default / twin_fang / nova_burst / homing_lance) + charge
  shot, `equip_index` cycler, dedicated weapons menu. Not previously documented in ROADMAP v2.
- **Enemies** (12:48): dodeca_golem splits into 2 OctaDarts on death; merkaba_mine has generation.
- **Bosses** (13:15): 3 distinct bosses confirmed (`boss.gd` Solstice, `boss_merkaba.gd`,
  `boss_aegis.gd`) with `boss_count` selector — ROADMAP v1/v2 "boss is a stub" was stale.
- Test panels: `_ship.gd`, `_caps.gd` (apex-tracking across 6 facings + face colors), `_panel.gd`;
  captures `_ship_final.png` etc.
- Chrono & essence systems unchanged from ROADMAP v2/v1 notes and verified matching code.
  Still open: chrono tactical depth (bullet-speed effect, chrono burst).
- ROADMAP bumped to **v3** (2026-12-04) with the above; rows #2, #11, #19 updated, new #29–31.
- Zero TODO/FIXME comments anywhere in the codebase.

## Version control (DONE, verified 2026-12-08)
- **The project is now a git repo.** First commit `722f616` = full baseline snapshot (117 files),
  followed by `24b7916` adding `.gitattributes` rules.
- **Identity is repo-local, and it's a placeholder** — `user.name = echoe`,
  `user.email = echoe@localhost`, stored in `.git/config` (NOT global, so it can't leak into other
  projects). Change it any time with:
  ```sh
  git config --local user.name  "Your Name"
  git config --local user.email "you@example.com"
  ```
  To re-stamp the existing commits after changing it: `git commit --amend --reset-author --no-edit`.
  Nothing here needs a GitHub account — git is local. Push later if you ever want a remote.
- **GOTCHA (cost me a debugging detour):** git refuses to operate with
  `fatal: detected dubious ownership in repository`. This folder is owned by `CHONKY/Echo`
  (SID …1000) while the Unsloth Studio process runs as `CHONKY/echoe` (SID …1002), so git's
  ownership safety check trips. **This is an artifact of the tooling, not a broken repo.**
  Workarounds: prefix commands with `-c safe.directory=C:/wave-game`, or permanently:
  `git config --global --add safe.directory C:/wave-game`.
  If you run git yourself from your own account and hit this, use the `--global` form once.
- `.gitignore` now excludes: `.godot/`, `_*.png` + their `.import` stubs (regenerable captures),
  `shots/`, `_err.txt`, `_run.log`, `_shotlog.txt`, `test_output.txt`, `*.log`, OS cruft.
  **The `_*.gd` dev harness scripts ARE tracked on purpose** — they're the verification pattern
  documented below and none of them is referenced by shipping code.
- `.gitattributes`: `.gd`/`.tscn`/`.godot`/`.gdshader`/`.md` pinned to LF, `.bat` to **CRLF**
  (Windows batch files need it), `*.png`/`*.wav` marked `binary`.
  **GOTCHA:** `.gitattributes` does **not** allow trailing inline comments —
  `*.bat text eol=crlf   # comment` fails with `"# is not a valid attribute name"`. Put comments
  on their own line. Verify with `git check-attr text eol -- run_game.bat main.gd`.

## Bullet-time / chrono system — verified + documented (2026-12-08)
- **Landed 2026-12-04 but was missing from ROADMAP v3** (written earlier that same day). Now has its
  own section: **ROADMAP §3a**. Full mechanics there; short version: the world renders into a
  `SubViewport`, a full-screen quad grades it through `bullet_time.gdshader`, and the HUD draws
  outside it so it stays crisp.
- **Verified this session:** built the `_cap.gd` harness, held F down via a synthetic
  `InputEventKey`, captured at frame 60 → `_verify_chrono.png` (**455 KB = real render**,
  **0 script errors**). Radial smear + desaturation visible around the Sierpiński ship.
  (Temp capture + harness deleted afterward; project tree left clean.)
- **Two stale claims corrected in ROADMAP v4:** post-processing is no longer "bloom only"
  (#23 🟡 → 🟢), and chrono is no longer "shallow" — the slow-mo genuinely scales the fixed-step
  accumulator so every entity slows; `chrono_boost = 1.75` keeps the player fast.
- **Gotcha:** `--headless` **cannot capture screenshots** in this build — the dummy renderer returns
  a null texture (`Parameter "t" is null` at `texture_2d_get`, then `save_png` on null). The
  documented pattern deliberately omits `--headless`. Keep it that way.

## Combo / kill-streak — DONE, verified 22/22 (2026-12-08)
- **Mechanics** (`main.gd`): `register_kill(base, at, col)` on both score sites (enemy +10,
  boss +1000) — extends chain, score = base × `combo_mult()`. Tiers `COMBO_TIERS = [5,10,20,35]`
  → 2x/3x/4x/5x cap; `COMBO_WINDOW = 2.5`s, decayed with **unscaled delta** so the chain
  expires in real time even in bullet-time. Taking a shield hit calls `break_combo()`
  (both collision sites). `combo_max` tracks the best chain; `reset_combo()` on new run.
- **Feel** (`sfx.gd` + `hud.gd`): new `Sfx.combo()` 55ms blip, registered as `"combo"`,
  **pitch_scale ramps 0.85→1.6 with chain length** (play_sound() gained a pitch param).
  HUD: multiplier chip after SCORE — cyan→gold→amber→red by tier, swells via `combo_pop` —
  plus quiet raw kill count and a 2px draining window bar.
- **Verified:** `_test_combo.gd` (kept in repo — uses the `_initialize()` + frame-callback
  pattern, **never `quit()` from `_init()`, that hangs the engine**) — 22/22 checks incl.
  ladder, score math, break-on-damage, pitch ramp. Plus real-render capture (225KB) showing
  the 3x chip mid-chain; 0 script errors. Harness deleted after, per house rules.
- **Env gotchas this session:** (1) `--headless` can't capture screenshots in this build —
  use the windowed binary (re-confirms the bullet-time note). (2) git started refusing the
  repo with "dubious ownership" (dir owned by a different Windows SID than the shell user);
  fixed via `git config --global --add safe.directory C:/wave-game`. (3) `--check-only` can't
  see autoloads (`Meta`/`Game` errors are false positives).

## Chromatic aberration — DONE, verified (2026-12-08)
- **`bullet_time.gdshader`:** new `ca` uniform (hint_range 0..0.03). Radial channel split:
  R offset outward / B inward along the center->pixel axis (G stays put), folded into the
  existing radial-blur tap loop — smear + CA share one pass, and both scale with `intensity`
  so they fade in/out together with `chrono_blend`. At intensity 0 the branch is skipped
  entirely: zero cost, zero change in normal play.
- **`main.gd`:** `ca = 0.012` set once in `_setup_bullet_time` (single tuning knob; shader
  multiplies by intensity, so the effect is invisible until chrono is held).
- **Verified:** capture harness (synthetic `KEY_F` hold, snapped frame 45 at blend≈0.95,
  windowed binary) → 525KB real render, 0 script errors. Red/cyan fringing grows toward the
  edges around the ship; HUD text stays crisp. Harness + capture deleted afterward.
- **Gotcha learned:** GDScript line comments are `#`, NOT `//` — a stray `//` produces
  "Expected expression after '/' operator" at parse time.

## G0 wrap-up — bloom pulse + unified light (DONE, verified 2026-12-08)
- **Bloom pulse (finishes G0.3):** `main.gd` keeps `bloom_env` (the WorldEnvironment's
  `Environment` from `_setup_post`) + `bloom_pulse` value; `add_bloom_pulse(m)` takes max, the
  decay runs in `_process` in real time (glow_intensity = 1.0 + pulse, −3.0/s) and the env
  write is skipped entirely once the pulse settles, so idle play never touches it. Wired to:
  shield hit ×2 sites (0.7), `_lose_life` (1.3), boss kill (2.0). Uses the existing glow —
  no new shader.
- **Unified light (G0.4):** `Fx3d.LIGHT_DIR` was already the single source of truth in fx3d
  (all four shading paths read it — tetra/merkaba, dart, sierp, chroma). The scene already lit
  from **upper-left** (`-0.4`), while the background's gradient + sun both sit at screen **right**
  (sun at 0.86 × WIDTH). Fixed the mismatch by flipping the entity key to upper-right
  (`+0.4, -0.65, -0.65`) so lights agree; `background.gd` comment now names the agreement.
- **Verified:** headless 240-frame run, 0 script errors; capture harness panel of tetra/
  merkaba/sierp/chroma → dodeca's right/upper faces bright, left faces dark, consistent with
  the right-side sun. Harness + PNG deleted afterward.

## Nebula-region backgrounds (ROADMAP v5 item 5) — DONE, verified 2026-12-08
- **`background.gd`:** new `REGIONS` const — 10 entries (`name`/`tex`/`col_a`/`col_b`) loading
  NASA/ESA public-domain photos from `assets/nebulae/` (sources credited in CREDITS.txt).
  `region_for_wave()` = `(wave-1)/2 % 10` → one region per 2 waves, 20-wave cycle. `set_region`
  drives a 2.6s crossfade: outgoing photo held in `prev_idx` under the incoming one, `fade`
  runs 0→1, `prev_idx` clears on completion (`instant` flag skips the fade for load/save).
  Photos render with parallax drift + slow rotation; each region's `col_a`/`col_b` tints the
  vertical gradient, horizon sun, procedural washes, and grid — Carina's amber ember vs the
  Crab's cold teal read completely differently.
- **`main.gd`:** region synced from wave on wave start (instant on save/load); a boss kill that
  crosses the boundary kicks off the crossfade and sets the banner sub-line `"ENTERING THE %s"`
  (a weapon-unlock banner on the same wave takes precedence — both draw the sub-line via
  `hud._draw_banner`). `set_nebulae` setting added to `SETTINGS_OPTS`, cycled in the graphics
  overlay (`O` from pause, or hangar → SETTINGS), persisted in `user://settings.json`.
- **`hud.gd`:** `NEBULA PHOTOS` row in the settings overlay; hangar SETTINGS description now
  mentions nebulae.
- **Bugs found by the visual pass (both fixed):** (1) `Color * float` in GDScript multiplies
  **alpha too** — derived palette colors came out semi-transparent and the world viewport's
  clear color bled through the backdrop; pinned alpha on all derived colors. (2) `_draw_hangar`
  only dimmed for the mid-run hangar — with a photo behind it the title menu was unreadable;
  added a dim layer for `state == "menu"` too.
- **Verified:** `_test_nebulae.gd` **29/29 checks** — all 10 textures load, region mapping
  (incl. wave-21 wrap), crossfade state machine (mid-crossfade held, completes, prev cleared),
  instant switch, the real boss-death hook (kill at score 600 → region 0→1 with fade underway),
  settings JSON round-trip, and any pre-existing user settings backed up/restored around the
  run. Captures (all real renders, 1600×900): title with Carina behind the menu, mid-crossfade
  (amber → purple handoff visible), boss WARNING, deep-field region.

## Next steps
1. ~~Combo / kill-streak~~ — **DONE 2026-12-08** (see section above).
2. ~~Chromatic aberration~~ — **DONE 2026-12-08** (see section above).
3. ~~Bloom pulse + G0.4 light direction~~ — **DONE 2026-12-08** (section above). **G0 is now
   fully complete.**
4. ~~Nebula-region backgrounds (ROADMAP v5 item 5)~~ — **DONE 2026-12-08** (section above).
5. **Audio quality pass (ROADMAP v5 item 6)** — current top pick: bus structure, master
   compressor + limiter, per-bus trim, before MIDI music (item 7).
6. Older, still open: user playtests on Hangar feel + essence balance (System #1) and Tier-2 polish.

**Working agreement that has held all session:** one system at a time, verify headlessly, then
re-evaluate with the user before starting the next. Keep going in that order.

## User preferences
- Tiered workflow: do a batch → test → re-evaluate with user → next batch.
- Cares about visual appeal and feel; game is a sacred-geometry-themed arena shooter
  (merkaba, wave walls, etc.).
- Casual tone ("lookin really good"); keep replies concise.

## Item 6 — Audio quality pass (2026-12-08)

**New `audio_bus.gd`** (`class_name AudioBus`, static, idempotent `setup()` — safe across scene reloads/test reruns):
- **Master** chain, in order: `AudioEffectEQ10` (−2dB@31Hz sub trim, +1dB@16kHz air) → `AudioEffectCompressor` (threshold −12dB, ratio 3, release 250ms) → `AudioEffectLimiter` (ceiling −1dB, threshold −4dB). Clipping is now impossible at the mix stage.
- **Music** bus (child of Master): EQ10 carve −6/−4/−3/−2dB @ 31/62/125/250Hz (clears space where boom/crash live), +1/+1.5/+1dB @ 4k/8k/16k lift, bus trim −3dB (music recedes under SFX).
- **Sfx** bus (child of Master): 30Hz highpass (removes unreproducible sub rumble, reclaims headroom), bus trim −1.5dB. Source player trims (−6dB) unchanged.

**main.gd wiring:** `AudioBus.setup()` first in the audio block of `_ready`; `music_player.bus = "Music"`, all 15 sfx players → `"Sfx"`. **Polyphony fix:** `const POLYPHONY = {shoot:4, enemy_shot:3, essence:3, boom:2, break:2, pickup:2}` via `max_polyphony` — at the default 1, rapid fire restarted the shot and clipped its own tail; now voices stack (they add, which is why the Sfx-bus limiter matters). **Ducking:** `duck_music(depth, dur)` (instant dip + linear release, real-time), hooked in `play_sound` for `crash` (−6dB/1.2s), `level_up` (−4/0.9), `charge_shot` (−4/0.7); `_update_duck(delta)` ticks at top of `_process`.

**API facts probed on 4.7.2 (do not re-guess):** EQ10/EQ21 **do exist** (earlier assumption was wrong); band props are literal names `band_db/31_hz`…`band_db/16000_hz` (−60..24dB). Compressor: `threshold` (hint −60..0), `ratio` (1..48), `attack_us` (20..2000), `release_ms` (20..2000), plus `sidechain` slot. Limiter: `ceiling_db` (−20..−0.1), `threshold_db`, `soft_clip_db/ratio`. HighPass: `cutoff_hz`, `db` slope (6/12/18/24). `max_polyphony` default 1: re-`play()` restarts; >1 stacks voices (docs/forum-confirmed; empirical here via bus-volume asserts). Default layout: single Master bus.

**Gotchas found (record for future runs):**
1. A new `class_name` file is invisible to `-s` test scripts until the editor rescans: run `Godot --headless --path . --editor --quit` once (updates `.godot/global_script_class_cache.cfg`).
2. `_test_nebulae.gd` **captures require a windowed run** — under `--headless` the dummy renderer's `get_image()` is null (`save_png on null` errors; logic checks still pass). Not a regression.
3. First test run caught two real design bugs (duck applied a frame late; `duck_db` not reset when the window drains in the same call) — fixed before shipping.

**Verification:** `_test_audio.gd` → **33/33 OK** (idempotent setup ×3, chain order + every EQ/compressor/limiter param, bus trims, all 16 players routed, polyphony values, duck via real `play_sound("crash")` hook + deterministic 5s release). Nebula regression: 29 checks OK headless; windowed run clean, 4 captures regenerated 22:22. `_probe_audio.gd` deleted after use.

**Next:** items 7–8 (big swings). Item 7 (MIDI-style music) can now build directly on the Music bus (ducking + carve already in place); consider a UI bus if menu SFX get their own sounds.

## 2026-12-08 boss pacing fix
- Root cause 1: boss reward (1000 x combo, max 5x) always exceeded the flat +600 next-boss threshold -> instant boss chains, no normal waves.
- Root cause 2: meta.gd save/restore never persisted next_boss_score/boss_count -> loading an autosave re-triggered the chain.
- Fix: boss_gap() anchors next threshold to live post-reward score (600 + 60/level, cap 3000); _capture/_apply persist+sanitize pacing fields.
- Verified: _test_pacing.gd 14/14 (no-chain 240f window, region advances at wave 3, legacy-save load safe).


## 2026-12-09 — 6b–6e landed (backdrop, boss music, rings v2, powerups)

- **6b Living backdrop:** `world3d.gd` gained reactive `_process` (ship-velocity parallax lean,
  nebula slow swirl, warp-streak stars on chrono/boost, boss-approach dim + pull-in, wave-transition
  star pulse), `set_mood()`, `pulse_stars()`, alpha breathe; main.gd hooks (`world3d.pulse_stars(1.0)`
  on wave transitions). Menu swirl + approach dim verified in `_cap11.gd` captures.
- **6c Epic boss music:** `tools/gen_music.py` renders 6 new loops `boss_{1..3}_{a,b}.wav`
  (stereo 44.1 kHz, ~13 s); main.gd dual-slot players `music_boss_a/b` (`_init_boss_music_players`),
  `start_boss_music(idx)` on spawn (index `((boss_count-1)%3)+1`, ducks region music -7 dB/1.2 s),
  `boss_phase_music(phase)` 0.5 s tween crossfade a↔b, `stop_boss_music()` on kill. Verified live:
  spawn → slot a @-7 dB; after `boss_phase_music(2)` → slot b @-7 dB, slot a @-60 dB.
- **6d Rings v2:** `Fx3d.orbit_ring()` — 12-arg 3-D orbiting rings (spin/tilt/hue/width/glow/
  segments/points) replacing the flat line rings in all three boss scripts; captures show rings
  sweeping in front of and behind the boss core with RGB chroma fringing.
- **6e Powerups:** per-axis scale clamp + 1/60 spin-rate fix; tetra/octa/ico/dodeca idle spins
  verified spike-free in `_6e_powerups.png`.
- **Verification:** headless parse clean; 600-frame runtime smoke test of `orbit_ring` (incl.
  degenerate guards) + all 7 powerup draw calls → `RUNTIME_SMOKE_OK`; `_cap11.gd` six 1920×1080
  captures all reviewed (menu swirl pair, powerups, boss approach, boss rings ×2). Remaining:
  manual feel playtest by the user.
- **Gotcha:** Godot 4.7 silently ignores a bare `.gd` passed as a positional scene argument
  (falls back to default `main.tscn`, exit 0, no prints). Wrap Node scripts in a minimal `.tscn`
  for scene-style runs; `--script` with a SceneTree subclass (capture harness pattern) is unaffected.

## 2026-12-09 — grey-box fix + v6 roadmap

- **Bug fixed (launch-screen grey boxes):** `world3d.gd` nebula billboards began with a
  raw grey base tint and only got their baked photo inside `set_region()`; on the menu
  nothing called it, so two translucent grey quads sat behind the title. Fix:
  `main.gd::_setup_world3d()` seeds the current region immediately (`bg.region_idx` or
  `region_for_wave(level)`), and billboards start alpha-0, guarded by `region_idx >= 0`
  in `_process`, fading in 0→1 once assigned. Headless parse check clean.
- **ROADMAP.md v6 section added:** 6a grey-box fix (done), 6b living backdrop (velocity
  parallax, nebula swirl, chrono warp streaks, boss-approach dim), 6c epic per-boss music
  (Super-Hexagon intensity, phase layers, via tools/gen_music.py), 6d orbiting chroma
  boss rings v2, 6e powerup geometry polish; plus Phase G3 full-3-D conversion slices
  G3.1 pipeline proof (octa_dart → real MeshInstance3D, 2-D coords projected) through
  G3.5 HUD-as-overlay. Order: 6b → 6c → 6d/6e → G3.1+.


## 2026-12-09 — menu split + ship-bay hangar (G3.8)

- **Title screen separated from the hangar.** `hud.gd::_draw_title_screen()` (dimmed nebula
  backdrop via `_draw_title_bg()`) is now the entry point: NEW GAME / LOAD GAME / HANGAR /
  DIFFICULTY / MODE / OVERCLOCK / SETTINGS (`main.gd::title_options()`). Ship management no
  longer lives here.
- **Hangar = dedicated ship-bay screen** over new procedurally generated art
  (`tools/make_hangar_bg.py` → `assets/nebulae/hangar.png`, loaded by `_draw_hangar_bg()`):
  one-point-perspective bay, vanishing point right-of-center so the **left wall reads as a
  wall**, carrying a **multi-pane viewport window** to a nebula/starfield; **docking cradle**
  with clamp arms, hazard chevrons, landing lights; **docked wireframe sierpinski ship**;
  split hangar door with status lamps; receding ceiling light strips; CRT scanlines + grain
  + vignette. Hangar options (`main.gd::hangar_options()`) are ship-side only:
  RESUME/SAVE (mid-run) or BACK (from title), EQUIPMENT, WEAPONS, UPGRADES, REFUND ALL.
- **Equipment sub-window moved out of pause into the hangar** (`menu_mode == "loadout"`,
  `_draw_menu_loadout()` + `_handle_loadout_input()`): 3 slots, A/D picks slot, W/S cycles
  the mod, unlocked-mods list below. Only offered while a run is live (loadout lives on the
  player). Pause screen no longer has slot cycling.
- **Pause menu rebuilt as a real menu** (`main.gd::pause_options()` +
  `_handle_pause_input()`, `hud.gd::_draw_pause()`): RESUME / SAVE GAME (slot picker) /
  LOAD GAME (double-press confirm; overwrites in-memory run, autosave written on pause-entry
  is the safety net) / NEW GAME (double-press confirm) / OPTIONS. H from pause jumps to the
  hangar for equipment. Footer: LV · SCORE · run autosaved.
- **`hangar_from_title` flag fixed the title→hangar flow:** BACK option (sets
  `state = "menu"`), H/ESC from a title-opened hangar returns to the title (no resume/save
  offered, no `_draw_game` on a null player), footer text switches accordingly.
- **Verification:** `tests/_cap20.gd` windowed SceneTree harness, 5 captures clean (title,
  title-hangar, mid-run hangar, loadout sub-window, pause menu); zero script errors.
  Generator bug fixes along the way: `fill_poly` needed `global img`; dead rivet block
  removed; window uses linear depth (`wall_pt(..., lin=True)`) so it stays on screen.

## 2026-12-10 — R1 dual shields (aegis + hold-RMB deflector)

- **Dual shield system** (user direction, supersedes roadmap Option A single pool):
  - **AEGIS**: existing pip shield, always on, base 3, trickle recharge (240f/pt, 140f w/
    AEGIS mod). `+(level-1)` level scaling REMOVED — **F1 fixed** (LV14 aegis stays 3).
  - **DEFLECTOR**: hold **RMB** (Controls `shield` action, v3 default) projects a ±75°
    frontal arc (`PROJ_ARC = 1.309`). Base 6 charges (`proj_hp/proj_max`). Frontal hits:
    1 charge each, enemy/bullet still destroyed, **no i-frames, combo survives**; rear/side
    hits fall through to aegis. Recharge 300f/charge (200f w/ AEGIS), **only while NOT
    projected** (`player.gd::try_deflect / is_frontal / deflector_up`).
- Scaling: HULL +1/rank on both pools; glass −1 / heavy +2 on both (`meta.gd::recompute`);
  `shield_bonus` feeds both, deflector ×2 (`main.gd` start); level-up / respawn / continue /
  `apply_to_player` refill both; shield+health pickups give +1 aegis, +2 deflector.
- **keybinds.json v2 → v3** (`controls.gd`): ver 1/2 accepted; empty shield binding claims
  RMB on load, then re-saves. Options page gained a DEFLECTOR row (hold: project).
- HUD (`hud.gd`): amber DEFLECTOR bar + "HOLD RMB" hint above the bottom-left panel
  (white-hot pulse while projected); pip row relabeled **AEGIS**. Ship draws a pulsing
  amber double-arc frontal wedge while projected (`player.gd::_draw`).
- Tests: new `tests/_test_shield.gd` **16/16** (defaults, F1 cap at LV14, live chaser +
  bullet absorption with no i-frames, behind-you fall-through to aegis, recharge pause/
  resume, empty-arc drop). `_test_controls.gd` extended (+v3 migration checks, shield=RMB
  default); mods + chrono suites green. Full headless compile clean.
- Gotchas hit: test file must be written UTF-8 (cp1252 default broke Godot's loader);
  autoload identifiers (Meta/Controls) don't resolve in `--script` entry scripts — use
  `root.get_node("Meta")`. A perpendicular shot correctly *falls through* the ±75° cone —
  test bullets must be placed inside the nose arc.

## 2026-12-10 — R1 drain follow-up (hold-drain, wall grind, int-truncation fix)

- **Hold-drain shipped**: `player.proj_drain` base **0.45/s** (full bar ≈ 13 s; HULL PLATING
  −12%/rank, floor −36% → ≈ 21 s maxed). Ticked in `main.gd::_process` while `deflector_up()`.
  Burn-out at 0 drops the arc even with RMB held; ship arc + HUD bar flash red < 1 charge.
- **Wall-grind fix**: WaveWall survives deflects → was re-triggering `try_deflect` every
  physics step (bar gone in ~0.1 s). Now a wall deflect shatters its contact cell
  (`check_hit`) for exactly 1 pip. Frontal test also now uses the wall's real contact point
  (`Vector2(e.x, player.y)`) — the node position sits at screen origin.
- **The instant-empty root cause**: `proj_hp` was an **int**; GDScript TRUNCATED every drain
  tick (5.992 → 5) = one pip per frame regardless of rate. Now float (`:= 6.0`); `mini()` →
  `minf()` at main.gd (level-up clamp, ×2 pickup refills) + meta.gd recompute.
- **Test suite de-flaked**: `_test_shield.gd` **21 checks, 8/8 clean runs, zero flakes**.
  New checks: slow-drain-not-per-frame, wall one-pip + one-cell-shatter, fractional burn-out.
  Pinned-frame checks converted to dynamic deadline windows (rear-hit, recharge-resume);
  `check()` numeric-aware; facing/mouse_aim/invincible pinned in the combat window.
- Roadmap bumped to v13 with a new §0 handoff (this session) + start-of-next-session
  checklist. Next queue: R5a → R4 → R5b → R8 → M1.

## 2026-12-10 — R5a weapon selector fix (live equip push)

- **F5 confirmed at runtime first** (roadmap: "runtime repro is step 1"): new
  `tests/_test_weapons.gd` — pre-fix **11/18 FAIL**: a WEAPONS-menu equip updated
  `Meta.equipped_weapon` but the live player kept firing the OLD weapon (mid-run equips
  only landed on the NEXT run; unequip didn't clear the live player either).
- **Fix** (`main.gd::_handle_weapons_acts`): right after `Meta.equip_weapon(wid)`, push
  `player.equipped_weapon = Meta.equipped_weapon` when a run is live — mirrors the shop
  handler's live-apply precedent. Reads back from Meta (not the raw wid) so the
  unlocked-guard inside `equip_weapon` is respected. Run-start copy
  (`Meta.apply_to_player`) was already correct; slot loads were never affected (they call
  `start_game()`). Stale comment on `player.gd:58` updated.
- **Why it mattered**: WEAPONS is reachable mid-run (pause → hangar preserves the run) and
  the boss-drop banner says "equip it in the HANGAR" — the only equip path was the broken
  one. The HUD showed the new weapon while the ship kept firing the old one.
- **Tests**: `_test_weapons.gd` **18/18 green, exit 0** — run-start copy; mid-run equip via
  the REAL menu path for all 3 boss weapons; per-weapon bullet count/type/`weapon_id`
  (twin_fang 2 · nova_burst 8 · homing_lance 2); default-blaster fallback (1× "normal",
  empty `weapon_id`). Fully synchronous phases (shoot + inspect `main.bullets` in the same
  frame) — no frame-timing deps; a new test style alongside `_test_shield.gd`'s
  dynamic deadline windows.
- Full sweep: all 7 mandatory suites green + chrono/controls/boss_tune/tree/nebulae/audio.
- **Findings (pre-existing, NOT from this change):** (1) `_test_driver.gd` has a parse error
  at line 27 ("standalone lambdas cannot be accessed") — NOT in the §4 mandatory list; left
  alone, worth a look someday. (2) `_test_shield` flaked ONCE under load ("chaser destroyed
  by deflect" — pinned frame-8 check, the known irregular-headless-delta class); 5/5 clean
  reruns after. Candidate follow-up: convert that check to the dynamic deadline-window pattern.
- Roadmap bumped to v14 with a new §0 handoff (this session). Next queue: R4 → R5b → R8 → M1.
