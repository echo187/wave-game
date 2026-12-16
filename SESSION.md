# Wave Game — Session State
Last updated: 2026-12-16 — Roadmap §2 Tier 1 walk: #6 CLOSED (`T1`+`T2`), #7 CLOSED (mastery `T3`, alt-fire `T4`, muzzle FX `T5`), #8 CLOSED (shield-break slow-mo beat `T6`); sweep 77/77 via `py tools/sweep.py`; Tier 0 walk DONE (entry `T0`; 71/71); D2 live playtest first pass, findings F1–F8 open (SESSION LOG 2026-12-16, entry `D2`); #37 tutorial polish batch v1 (SESSION LOG 2026-12-16, entry 0; sweep 68/68); #2 backup save slot (entry 1; sweep 67/67); #16 NG+ boss affixes (entry 2; sweep 66/66); #3+#6 gamepad pass v1 (entry 3; sweep 65/65); shootable enemy bullets + #18 set pieces (entries 4–5); #24 overclock essence sink (entry 6; sweep 62/62). Prior: 2026-12-15 — #12 level-up choice card v1 shipped (SESSION LOG 2026-12-15, entry 0); visual pass signed off, `_test_controls` isolation fix, root cleanup (entry 1); full test-suite green sweep earlier same day (entry 2); 2026-12-14 SESSION CLOSE / INVENTORY. ~49 commits shipped today:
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


## SESSION LOG — 2026-12-16 (newest first)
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
D2. **D2 live playtest sign-off — first pass (OPEN; findings only, no fixes yet)**:D2. **D2 live playtest sign-off — first pass (OPEN; findings only, no fixes yet)**:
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
- **State: all systems solid, all test suites green** (full sweep **77/77** headless,
  2026-12-16 via `py tools/sweep.py`; 77 suites + `_test_driver` probe; newest:
  `_test_shieldbreak.gd`, `_test_muzzlefx.gd`, `_test_altfire.gd`,
  `_test_mastery.gd`, `_test_dashaim.gd`, `_test_movefeel.gd`,
  `_test_bootcheck.gd`, `_test_profile.gd`, `_test_windowbounds.gd`; §2 Tier 0
  ALL DONE — `T0`; §2 Tier 1: #6 CLOSED (`T1`+`T2`), #7 CLOSED
  (`T3`+`T4`+`T5`), #8 CLOSED (`T6`)). #37 tutorial polish batch v1 (entry 0, shipped), #2
  backup save slot (entry 1, shipped), #16 NG+ boss affixes (entry 2,
  shipped), #3+#6 gamepad pass v1 (entry 3, shipped), shootable enemy
  bullets (entry 4), #18 set pieces (entry 5), #24 overclock (entry 6).
- **Next roadmap walk: §2 Tier 1 continued** — #6 CLOSED (`T1`+`T2`); #7
  CLOSED (`T3`+`T4`+`T5`); #8 CLOSED (`T6`). Next open Tier 1 items: #9 stamina
  regen-rank meta, #10 chrono kill-streak refund + time trails, #11 graze
  phase meter + phantom aim upgrade, #13 mod synergy tags + 4th slot, #14
  last-life adrenaline aura.
- **Next build item: D2 fix list** (SESSION LOG entry `D2`): first live pass
  done 2026-12-16, 8 findings open (F1 SLAM/AEGIS overlap high; F2 settings
  clip, F3 boss bar overlap, F4 pause footer ESC/ESC, F5 raw F11 code, F6
  ghost HUD in title hangar, F7 warp toast contrast, F8 charge-shot FX look).
  Remaining D2 walk after fixes: buy ARSENAL overclock token, thruster hop,
  secondary weapon, hull picker/loadout screens, hints card re-read, real
  gamepad if available. Open longer items: G4 full 3-D conversion (parked),
  deferred v2 ideas.
- **Owed to the user (needs eyes/ears, not code):**
  1. N1(b) region-0 score A/B listen (installed; old handmade track archived).
  2. ~~One windowed visual pass~~ **DONE 2026-12-15 — user signed off** (parry window,
     B15 kinds, N10 rings, N5 deaths, N4 deck slide + skins, N2 crowns, N9 hulls in
     flight, N8b sigil cores, nuke white-flash feel, tutorial question-card sizing).
  3. Windowed look at the new **#12 level-up choice card** (layout, readability,
     selected-card highlight, select + pick feel), the #24 ARSENAL row/title hint/
     OC×N tag, and the #18 set pieces (banners, violet warp flash, vault drops).
  4. Real-controller test of the **#3+#6 gamepad** map in a window (menus, fire
     charge/release, shield, stick move, capture page); headless only injects
     pad events, so no physical pad was exercised.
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
  line; `--timeout N`, name filter, `--list`); 77 suites + `_test_driver` probe
  (78 files), ~3 min total. Capture-script registry: `docs/CAPTURE_HARNESSES.md`.
  Note: Python is available as `py`, NOT as `python` on this machine.
- **Sweep script rules (learned the hard way, 2026-12-14):** always pass `--headless` AND
  skip `tests/_test_driver.gd` (a probe with no pass/fail checks). Non-headless runs open
  windowed Vulkan games whose real frame pacing breaks timing-sensitive checks (e.g.
  `_test_shield`'s recharge/wall race failed ~1/3 windowed, 0/10 headless).

## DOCS MAP
- `ROADMAP.md` — census (1–37) + evaluation matrix + quick-win shortlist + verify how-to
- `SESSION.md` — this file (current state only)
- `docs/HISTORY.md` — archive: ROADMAP v16, pre-slim SESSION, roadmap-old, ROADMAP_v1, dec7sess

