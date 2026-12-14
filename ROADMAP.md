# Sacred Geometry — Development Roadmap (v17 — slim, 2026-12-14)

> **START HERE (next session):** §FORWARD ROADMAP at the bottom of this file +
> SESSION.md. P1–P8 all SHIPPED (3-D conversion + perf done); the content track
> (R1–R8) is also complete. Next real item: M1 adaptive music / backlog B-items.

How to read: **C** = effort (S/M/L) · **W/I** = impact (HIGH/MED/LOW) · 🟢 solid / 🟡 thin / 🔴 gap.
**This file is the live roadmap.** Full history, completed-item specs, and the superseded
0-v5…0-v9 sections live in `roadmap-old.md` (read it only if you need the original detail).

---

## 0. Session handoff (2026-12-10, R4 + R5b/c economy session — READ FIRST)

**R4, R5b, and R5c all shipped this session. The boss-weapon economy is COMPLETE:**

tap volley → hold-to-charge → cells trickle back → enemies drop cells → hangar buys packs
→ FORGE converts cells into per-weapon POWER/CHARGE ranks → continue is an essence sink.

- **R4 essence rebalance** (was partially shipped on arrival, finished here): shard level
  scaling +10%/lvl → +5%, attunement +15% → +10%/rank (`meta.gd:shard_value`); costs are
  squared `base × (rank+1)²` with extended ranks (HULL max 5 @ wave 6, DAMAGE max 6 @ wave 9,
  wave-gated in the shop). **New: essence-bought continues** — once the free continues are
  gone, the next death offers one for `Game.CONTINUE_COST` (500 ×(bought+1)) charged on
  CONFIRM only (GIVE UP is free); each continue grants +3 extra lives (`Game.CONTINUE_LIVES`);
  `Meta.continues_bought` rides the save so reloads can't re-buy it free
  (`main.gd:_end_game`, `meta.gd`). `_test_economy` 31 checks green.
- **R5b boss-weapon fuel** (table-driven, shipped earlier this session): `Game.FUEL_ROWS`
  + `Meta.fuel/fuel_ranks`; boss kills burst cells of their weapon; regular enemies have a
  5%/kill chance to drop 1 cell of a random UNLOCKED weapon (`maybe_drop_fuel`);
  hangar fuel rows; starter pack auto-stocks on first unlock; HUD shows `[E] ×N / DRY`.
- **R5c recharge + charge shot + FORGE** (beyond original spec, shipped this session):
  cells trickle back in-run (1 per 2.5 s, cap 12 — drops/packs stack above it);
  HOLDING the secondary winds 0.9 s, release at full spends 5 cells on a heavy PIERCING
  volley (twin 2 bolts / nova 12-way / lance 3 seekers); hangar FORGE rows convert cells
  into POWER (+40%/rank volley dmg, 20/40/80) and CHARGE (×3/×5/×7/×9 charge dmg,
  25/50/100) per unlocked weapon; pierce + charge both take the boss double-dip
  halving (`boss_damage_for`). `_test_fuel` now 3 phases deeper: regen/charge/forge, ALL PASS.
- **Verification**: `_test_fuel` ALL PASS, `_test_economy` 31/0, driver T1–T6 clean,
  spot-sweep of weapons/controls/highscore/combo/settings all 0 fails, exit 0s.
- **`_test_driver.gd` mystery solved**: it is a SCENE runner (`extends Node`) — it can never
  run via `-s`/"Run Script"; that's the "doesn't inherit from SceneTree or MainLoop"
  alert. Correct entry: `res://tests/_driver_run.tscn`. NOT a bug; ignore the alert if it
  appears from a wrong entry point.

### Start-of-next-session checklist
1. Skim §0 + §2 work-order table. ~~R8 next~~ — **R8 SHIPPED 2026-12-10 (b157fbe)**:
   boss_base.gd shared brain + 5 new bosses (hydra/titan/prism/choir/monolith), all wired
   into main.gd spawns/patterns/weapons; `_test_r8_bosses` re-verified green 2026-12-12.
   Remaining content-track item: **M1 adaptive music** (prefaced by backlog B2 volume
   sliders) or a backlog B-item of choice.
2. Read §5 lessons BEFORE writing tests or editing economy code — several cost debugging cycles.
3. Test entry points per §4. The driver runs via its SCENE, never as a script.

---

## 0-old. Session handoff (2026-12-10, R5a weapon-selector fix — superseded)

**R5a shipped this session: menu equips now reach the LIVE player immediately.**

- **The bug (F5)**: the WEAPONS menu wrote `Meta.equipped_weapon` only; firing reads
  `player.equipped_weapon`, copied just once at run start (`Meta.apply_to_player`).
  WEAPONS is reachable mid-run (pause → hangar preserves the run) and the boss-drop banner
  says "equip it in the HANGAR" — so mid-run equips silently never took effect until the
  next run (the HUD showed the new weapon while the ship kept firing the old one).
- **Runtime repro first** (roadmap step 1): new `tests/_test_weapons.gd` — pre-fix
  **11/18 FAIL** (mid-run equip left the ship on the old weapon: 2 twin-fang bullets
  instead of 8 nova bursts; unequip didn't clear the live player either).
- **Fix**: `_handle_weapons_acts` (main.gd) pushes `player.equipped_weapon =
  Meta.equipped_weapon` right after `Meta.equip_weapon(wid)` when a run is live — mirrors
  the shop handler's live-apply precedent. Reads back from Meta (not the raw wid) so the
  unlocked-guard inside `equip_weapon` is respected. Run-start copy was already correct;
  slot loads were never affected (they call `start_game()`).
- **Tests**: `_test_weapons.gd` **18/18 green, exit 0** — run-start copy, mid-run equip via
  the REAL menu path for all 3 boss weapons, per-weapon bullet count/type/`weapon_id`
  (twin_fang 2 · nova_burst 8 · homing_lance 2), default-blaster fallback (1× "normal",
  empty `weapon_id`). Fully synchronous phases (shoot + inspect in the same frame) — no
  frame-timing deps; a new test style alongside `_test_shield.gd`'s dynamic windows.
- Full §4 sweep green (all 7 mandatory + chrono/controls/boss_tune/tree/nebulae/audio).
- **Findings (pre-existing, NOT from this change)**: (1) `_test_driver.gd` has a parse
  error at line 27 ("standalone lambdas cannot be accessed") — not in the §4 mandatory
  list, left alone; worth a look someday. (2) `_test_shield` flaked ONCE under load
  ("chaser destroyed by deflect" — pinned frame-8 check, the known irregular-headless-
  delta class); 5/5 clean reruns after. Candidate follow-up: convert that check to the
  dynamic deadline-window pattern.

### Start-of-next-session checklist
1. Skim §0 above + the R5 section (§2) — the live-equip push lives in `_handle_weapons_acts`.
2. No known bugs outstanding. Next up: **R4** (essence rebalance, M/HIGH) or **R5b**
   (table-driven boss-weapon fuel, M/HIGH — R8 depends on it). See "What's next" in §0c.
3. Test entry point: full sweep per §4 (now incl. `_test_weapons`); `_test_weapons.gd` is
   the reference for synchronous-phase tests, `_test_shield.gd` for dynamic-frame ones.

---

## 0b-old. Previous session handoff (2026-12-10, R1 drain follow-up — superseded)

**R1 polish shipped this session: the deflector now DRAINS while held.**

- **Slow hold-drain**: `player.proj_drain` (base **0.45/s** → full bar ≈ **13 s** of open
  projection; HULL PLATING slows it −12%/rank, floor −36% → ≈ 21 s maxed). Drained in
  `main.gd::_process` while `deflector_up()`. Recharge still only while released.
- **Burn-out**: at 0 the arc drops even with RMB held; ship arc + HUD bar flash red under 1 charge.
- **Bug fixed — "wall grind" instant-empty**: WaveWall is the one enemy that SURVIVES a deflect,
  so it re-triggered `try_deflect` every physics step — a whole bar gone in ~0.1 s. Now a deflect
  on a wall **shatters its contact cell** (same as a shot) for exactly 1 pip. Also fixed: walls
  resolve their frontal test from their own `x` (node position sits at screen origin) — main.gd
  passes the real contact point.
- **Bug fixed — "right click drains instantly" (the real cause)**: `proj_hp` was declared as an
  **int** (`:= 6`); every drain tick computed e.g. 5.992 and the int assignment TRUNCATED it to
  5 — one whole pip per frame. `proj_hp` is now a **float** (`6.0`); `mini()` clamps switched to
  `minf()` (main.gd ×3, meta.gd). **Lesson: never declare a stat that takes fractional drain
  as an int — GDScript truncates float→int silently on assignment.**
- **Tests**: `tests/_test_shield.gd` now **21 checks, 8/8 clean runs, zero flakes** (was flaky).
  Added: slow-drain-not-per-frame guard, wall one-pip + one-cell-shatter regression, fractional
  burn-out drop. Fixed the long-standing flakes by moving pinned-frame checks to **dynamic
  (deadline-window) checks** — headless frame deltas are irregular, so event-driven frames lag;
  `check()` is now numeric-aware (float vs int compare). `p.facing/mouse_aim` pinned during the
  combat window (injected mouse events can arm mouse_aim toward the (0,0) headless cursor).
- R1/R2 numbers still want a live playtest sign-off (D2) — unchanged.

### Start-of-next-session checklist
1. Skim §0 above + the R1 section (§2) — drain semantics live there.
2. No known bugs outstanding. Next up: **R5a** (weapon selector, M/HIGH) — see "What's next".
3. Test entry point: full sweep per §4; `_test_shield.gd` is the reference for the new
   dynamic-frame test style.

---

## 0c-old. Previous session handoff (2026-12-10, end of R6 + input-polish session — superseded)

### Shipped this session

**R6 — Mouse-navigable menus + custom cursor · ✅ DONE 2026-12-10** (original spec archived in `roadmap-old.md` §0-v8; all delivered):
- `hud.gd`: hit-region registry (`_hot` / `_hot_add` / `hot_at`), cleared each `_draw()`; hover
  tracks the cursor and SETS the menu selection; registered on all 9 menu screens
  (main title, hangar option rows via `_draw_option_rows(list)` list-param, shop, slots,
  loadout, settings, controls page, weapons) + direct-act rects on gameover
  (RETURN TO HANGAR / INSTANT RETRY) and continue (CONTINUE / GIVE UP rows).
- `hud.gd`: themed menu cursor `_draw_menu_cursor()` — the D4 cyan crosshair motif, brightens
  and grows over a hot region.
- `main.gd`: `_menu_mouse()` / `_menu_click()` / `_menu_act()` / `_menu_back()` /
  `_menu_wheel()` + `_list_index/_list_select/_list_confirm` plumbing, routed from
  `_unhandled_input` in all menu states. Click = select row, second click = confirm (direct
  buttons fire immediately); wheel = the W/S path; RMB = back/cancel per context. All seven
  `_handle_*_input` handlers refactored into `_handle_*_acts(acts)` cores so mouse and keyboard
  run identical code paths. Gameplay never consults the registry.
- Cursor policy (`_want_mouse_mode()` in `main.gd`, cached in `mouse_mode_cur`):
  gameplay = `MOUSE_MODE_CONFINED` **unconditionally** (fixed mid-session: the `mouse_seen`
  gate used to leak the OS cursor into combat when a run started keyboard-only);
  menus = `MOUSE_MODE_HIDDEN` + HUD cursor once the mouse has been seen; `VISIBLE` before
  any mouse motion.

**Post-R6 input polish (same session, beyond original R6 scope):**
- CONTROLS capture fix: only button PRESSES bind during capture (the release of the click
  that opened capture used to phantom-bind LMB). Capture is now a clean toggle.
- **Secondary bindings editable** (they existed in the data model but were read-only):
  `controls.gd` gained `rebind_at(action, slot, binding)`, `remove_binding`, `binds_count`,
  `slot_name`. In capture mode, TAB or wheel cycles the target slot (`#1`, `#2`, … `ADD NEW`);
  binding on ADD NEW appends a secondary; RMB during capture clears just the targeted slot
  (whole-action `unbind()` remains as a fallback; RESTORE DEFAULTS still resets all).
  HUD capture footer shows `SLOT: <name>`. Note: W/S were NOT used for slot cycling because
  they are themselves bindable keys.
- Gotcha learned (GDScript): `var x := <Variant-autoload member> and bool` fails to infer —
  annotate explicitly (`var x: bool = ...`). Several parse errors this session came from this.

### Verification state
- Full headless project run compiles clean (`--headless --path . --quit-after 5`, no script
  errors). NOTE: `--check-only --script` mode does NOT register autoloads, so "Identifier not
  found: Controls/Meta" there is a false positive — trust the full headless run instead.
- `_test_controls.gd` 44/44 and `_test_mods.gd` 39/39 predate these edits; re-run the `tests/`
  harness before relying on it (R6 + slot-binding changed `controls.gd`).
- Manual playtest of R6 passed: hover/click/wheel/RMB on every menu, remap toggle, no system
  cursor anywhere.

### R2 session addendum (2026-12-10, later) — chrono toggle SHIPPED

- **R2 — chrono toggle + bigger pool · ✅ DONE 2026-12-10**: `F` now TOGGLES bullet-time
  (press ON, press again OFF) via `Controls.just_pressed` + a `chrono_on` flag in `main.gd`;
  auto-OFF at 0, toggle dropped on pause/menu/run-start. Pool 100→**180**, drain 22→**20/s**
  (full bar ≈ 9 s), recharge 9→**16/s** (full refill ~11 s — scaled with the pool so the bar
  doesn't feel slower to come back). Energy powerup grant 40→**72** (same 40% of pool).
  **RMB mirror removed** — chrono is `[F]` only; RMB is now free for R1's shield.
- **keybinds v1→v2 migration** (`controls.gd`): old files keep every binding but drop mouse
  entries from chrono, then re-save at VER 2. CONTROLS page blurb now reads "toggle bullet-time".
- **Tests**: new `tests/_test_chrono.gd` (8 checks: engage, no-toggle-on-release, toggle off,
  drain, auto-OFF, RMB-no-engage, pause-drops-toggle — 8/8 stable). `_test_controls.gd`
  updated: chrono default is F-only, new v1→v2 migration cases, and the stale whole-action-
  unbind expectation replaced with slot semantics (the flagged coverage gap — now covered).
  Full sweep green (`_test_highscore/_test_settings/_test_mods/_test_combo/_test_behaviors/
  _test_archetypes/_test_pacing/_test_audio/_test_nebulae`). NOTE: `_test_archetypes`
  "V formation count" flaked once (got 6 want 5) — pre-existing timing flake in the
  setpiece-spawn path, unrelated to R2; 5/5 clean reruns after.
- Headless-input gotcha (for future input tests): `Input.parse_input_event` injects PHYSICAL
  key state — a synthetic key held across frames re-fires `just_pressed` every frame, and
  press+release in one frame leaves no edge. Toggle paths must be driven with single-frame
  holds or pinned flags; see the `_test_chrono.gd` header.

### ~~What's next (evaluation, 2026-12-10 post-R2)~~ — superseded by §0 (post-R4/R5 session)

Resolved: R5a ✅ · R4 ✅ · R5b ✅ (+R5c) ✅. Remaining: **R8 finale** (dependencies all done),
M1 adaptive music, backlog B-items.

No known bugs outstanding. R1/R2 numbers still want a live playtest sign-off (D2).
(R1 drain follow-up shipped later the same day — §0.)

---

---

## 1. System census (1–37) — current state (2026-12-14)

### Tier 0 — Foundation (5)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 1 | Autoloads (Game, Meta, Controls) | `project.godot` | 🟢 | R7 added Controls |
| 2 | Save/load/autosave (3 slots + autosave) | `meta.gd` | 🟢 | **B7**: `SAVE_VER` stamping, `_migrate()` chain, too-new refusal (no half-loads), corruption messaging |
| 3 | Key/mouse remapping | `controls.gd`, `keybinds.json` | 🟢 | R7: 17-action table, capture mode, conflict auto-swap, slot-based secondary binds (TAB/wheel/ADD NEW/RMB-clear) |
| 4 | Settings (graphics + audio) | `main.gd`, settings.json | 🟢 | bloom/shake/particles/nebula/FPS-limit/fullscreen + **B2 volume sliders** (master/music/sfx, quadratic taper `_vol_db()`, wraps to mute, persisted) |
| 5 | Headless test harnesses | `tests/` | 🟢 | ~20 `-s` suites + windowed capture scripts; full sweep <1 min; known pre-existing flake: `_test_shield` deflect |

### Tier 1 — Player & core combat (9)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 6 | Movement, dash, facing, afterimages | `player.gd` | 🟢 | remapped via Controls; sprint nearly free (backlog) |
| 7 | Weapons: 4 fire modes + charge shot | `main.gd`, `projectile.gd` | 🟢 | R5a selector fix + fuel per weapon (R5b), 8 boss weapons, R6.5 charge FX |
| 8 | Dual shields: AEGIS pips + DEFLECTOR | `player.gd`, `main.gd` | 🟢 | R1: aegis 3 / deflector 6, ±75° arc, hold-drain 0.45/s + burn-out |
| 9 | Stamina / boost (SHIFT) | `player.gd` | 🟢 | — |
| 10 | Chrono bullet-time | `main.gd`, `bullet_time.gdshader` | 🟢 | R2: F toggle, pool 180 / drain 20 / recharge 16 |
| 11 | Phantom phase shift | `player.gd`, `world3d.gd` | 🟢 | **R6+F4**: Q intangibility, violet Sierpinski duplicates that FIRE (phantom volley), banked phase charges, 3-D phantom rig |
| 12 | XP / leveling (per run) | `player.gd` | 🟢 | shield no longer scales w/ level |
| 13 | Mods / equipment (12) | `game_constants.gd` | 🟢 | 12 tradeoff mods |
| 14 | Lives + continues + revives | `main.gd` | 🟢 | R4: 3 free then essence buy on confirm (+3 lives), count rides save |

### Tier 2 — Enemies & director (5)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 15 | Enemy archetypes ×10 | legacy kind scripts + `orbiter.gd`/`sniper.gd`/`splitter.gd`/`splinter.gd`/`decoy.gd` | 🟢 | **B3 (2026-12-13)**: orbiter (orbit/spiral, L3+ w2.0), sniper (telegraph shots, L4+ w1.5), splitter→3 splinter fragments (L5+ w1.0), decoy (3 fake shards, L4+ w1.5); level gates + weights in `ambient_pool()` |
| 16 | Bosses ×8 (3 phases × 4 patterns) | `boss_base.gd`, `boss_*.gd` | 🟢 | R8: 3 legacy + hydra/titan/prism/choir/monolith; fuel drops; `_test_r8_bosses.gd` |
| 17 | Wave/spawn director + boss cadence | `main.gd`, `background.gd` | 🟢 | escort rule, double-boss ~stage 10; **L1**: `REGION_BIAS` 0.7–1.45× ambient-pool multipliers per region (locked kinds unaffected); `_sync_region()` shared by primary+duo boss paths |
| 18 | Set-piece vocabulary ×7 | `main.gd` (`_setpiece_script`/`_setpiece_pool`) | 🟢 | **B4+B4b**: pincer, clockwork (L4+ gated), essence rain (2× shards), duel (solo elite challenger); tempo: post-piece cooldown shrinks 60 steps/level past L2 (floor ≈13 s) |
| 19 | Enemy bullets | `enemy_bullet.gd` | 🟢 | — |

### Tier 3 — Economy & progression (5)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 20 | Essence shards + gravity well | `essence_shard.gd`, `meta.gd` | 🟢 | R4 rebalance; **F5**: pickup 66→48 reg px |
| 21 | Powerup drops ×8 + rarity tiers | `powerup.gd` | 🟢 | **B1 (2026-12-13)**: tiers 0–3 (`TIER_MULT [1,2,3,5]`), `_roll_tier()` baseline 8% rare / 22% uncommon, epic caller-supplied (signature/resource 4%/elite 10%/main boss guaranteed ≥rank 3), per-type caps, tier-tinted proxy + pulsing ring + toast |
| 22 | Meta upgrades ×12 + shop | `meta.gd` | 🟢 | R4: squared costs, extended ranks, essence-continue sink |
| 23 | Score / high score / records | `main.gd`, `hud.gd`, `records.gd` | 🟢 | R3 corruption fix; **B8**: run stats + achievements |
| 24 | Difficulty E/N/H + Hyper + Overclock | `game_constants.gd` | 🟢 | overclock tokens = open sink idea |

### Tier 4 — Presentation / 3-D stack (6)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 25 | Fx3d depth-aware renderer | `fx3d.gd`, `world3d.gd` | 🟢 | solid+cage proxies; **P8**: shared mesh cache (0.25→0.071 ms/spawn); **F5**: AABB floor seating + 1.12× cages; per-kind mesh colors incl. B3 family |
| 26 | Camera & juice | `main.gd`, `world3d.gd` | 🟢 | shake/hit-stop/flash/banners; **P6**: dash lean, hit-stop FOV kick, kill-driven rim heat |
| 27 | Particles | `particle.gd` | 🟢 | pooled (2048 disc/160 ring); only real perf wall (CPU per-particle) — refactor ruled out at current counts |
| 28 | Background + regions | `background.gd`, `background_generator.gd` | 🟢 | NASA nebula parallax; **L1** region identity (palette+music+spawn bias+tagged banners) |
| 29 | Post-processing + bullet-time grade | `main.gd`, `bullet_time.gdshader` | 🟢 | — |
| 30 | HUD + 8 screens | `hud.gd` | 🟢 | R6 hit-region menus + themed cursor; B2: 10-row settings overlay (row_h 72→44); PHASE pips + drain bar |

### Tier 5 — Audio (4)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 31 | SFX (procedural, 15+) | `sfx.gd` | 🟢 | — |
| 32 | Music: 4 movements + 8 boss themes | `music.gd`, `assets/music/` | 🟢 | phase crossfades; movement 0 handmade, 1–3 generated |
| 33 | Adaptive heat layer | `main.gd`, `tools/gen_music_heat.py` | 🟢 | **M1 (2026-12-13)**: `movement_{1,2,3}_heat.wav` stems (phase-locked to base), danger = foes/14×0.55 + lost-shield×0.45, Schmitt trigger (≥0.55 in / ≤0.30 out, 1.6 s ramp); region 0 stemless → off |
| 34 | Bus mixing + ducking | `audio_bus.gd`, `main.gd` | 🟢 | **B2**: Master/Sfx/Music buses; ducking rides `music_bus_db()` so slider moves mid-duck persist |

### Tier 1b — Added 2026-12-14 (35–37)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 35 | Thruster chain (hover / boost / SPACE jump) | `player.gd`, `main.gd` | 🟢 | keybind scheme v4; hover fuel drain; jump = burst impulse |
| 36 | Singularity black hole powerup | `blackhole.gd` (84 L, self-driven) | 🟢 | "hole" drop, pull r=300, collapses ~2.2 s, consumes ships+bullets |
| 37 | Tutorial hint system | `main.gd` TUT_CARDS, `hud.gd`, `meta.tut_seen` | 🟢 | one-time cards (thruster/weapon/energy/fuel/pow/hole), world freezes while up, key-only dismiss + 0.8 s grace, toggle row + NEW GAME hidden key |

Superseded: the pre-2026-12-13 29-row census (kept in git history); ghost replay parked (needs deterministic sim, B9); parked ideas: level-completion transition, boss-weapon sigil drops; D2 live playtest sign-off open.

## 2. System evaluation & enhancement matrix (v17, 2026-12-14)

Walk 1–37 one at a time. **Complexity** = cost to safely *change* the system:
`S` = small/self-contained · `M` = multi-file or state-touching · `H` = big file
(main.gd 3,924 / world3d.gd 2,590 / hud.gd 1,774) or perf-sensitive.
Enhancements are tagged **[E = effort S/M/L · I = impact H/M/L]**; ★ = quick win.

### Tier 0 — Foundation
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 1 | Autoloads | S (global) | save-watchdog / crash-safe restore [M·M] · autoload config validation at boot [S·S] |
| 2 | Save/load + migration | M | rotating backup slot (last-good copy) [S·M]★ · corruption diff report on load [M·L] |
| 3 | Remapping / controls | M | gamepad bind pass [M·H]★ · input-profile presets (kbd / mouse+kb / pad) [M·M] |
| 4 | Settings (graphics+audio) | M (UI lives in main.gd) | extract settings UI into its own script (debt that unblocks #30) [M·M] · remember per-monitor fullscreen bounds [S·L] |
| 5 | Test harnesses (43 suites) | S | single runner script w/ per-suite timeout + summary line [S·M] · capture-harness registry doc [S·S] |

### Tier 1 — Player & core combat
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 6 | Movement / dash | M–H (core feel) | input buffering + coyote-time polish [S·M] · gamepad move (pairs #3) [M·H]★ · 8-way dash aim indicator [S·L] |
| 7 | Weapons (4 modes + charge) | H | weapon mastery XP per run [M·M] · alt-fire variants (burst/charge mods) [M·H] · per-weapon muzzle FX pass [S·M] |
| 8 | Dual shields | M | **perfect-deflect parry**: deflect inside the flash window reflects enemy bullets [M·H]★ · shield-break slow-mo beat [S·M] |
| 9 | Stamina | S | regen-rank meta upgrade (ties #22) [S·M] |
| 10 | Chrono bullet-time | M | kill-streak refunds drain [S·M] · time-trail visuals [S·L] |
| 11 | Phantom phase shift | M–H | near-miss phase meter (graze to bank charges) [M·M] · phantom volley aim upgrade [M·M] |
| 12 | XP / leveling | S | **level-up choice card**: pause + pick 1 of 3 run buffs [M·H]★ |
| 13 | Mods (12) | M (data-driven) | synergy tags + tooltip matrix [S·M] · rare 4th-slot mod drop [M·M] |
| 14 | Lives / continues | S–M | last-life adrenaline aura (slight slow + dmg boost) [M·M] |

### Tier 2 — Enemies & director
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 15 | Enemy archetypes ×10 | **S each** (70–135 L scripts, proven G4.1 pattern) | new archetypes: zigzagger / miner (lays mines) / shield-bearer [S·H]★ each · elite tinted variants w/ affix [M·H] |
| 16 | Bosses ×8 | M each (boss_base 311 + ~120/script) | NG+ boss affixes [M·H]★ · death cinematic beat (0.3 s slow-mo + shard burst) [S·M] · name-card on entrance [S·M] |
| 17 | Wave director | M (spawn_director 201 + main glue) | soft dynamic difficulty band (rubber-banding) [M·M] · pacing debug overlay [S·L] |
| 18 | Set pieces ×7 | S–M (table-driven rows) | new pieces: ambush-warp / mini-rush / cache-vault [S·M–H]★ each |
| 19 | Enemy bullets | S | reflectable bullets (pairs #8 parry) [M·H] · Hyper density patterns [M·M] |

### Tier 3 — Economy & progression
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 20 | Essence shards | S (91 L) | magnet-radius meta rank [S·M] · pickup streak bonus [S·M] |
| 21 | Powerup drops ×9 | S–M (201 L, tiered) | new types: orbital drone / static field [S·M] each · tier visual variants [S·L] |
| 22 | Meta shop ×12 + ARSENAL | M (hud.gd) | rotating stock / sale rows [S–M·M–L] · slot-locker for favorite builds [M·M] |
| 23 | Score / records / stats | S (207 L) | end-of-run summary screen w/ sparkline [M·M] · PB toast [S·L] |
| 24 | Difficulty / Hyper / Overclock | M | **overclock essence sink** (spend tokens on run perks) [M·H]★ · custom challenge rules [L·M] |

### Tier 4 — Presentation / 3-D stack
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 25 | Fx3d renderer | H (1,047 L, perf) | distance LOD for cages [M·M] · perf/wireframe mode toggle [S·L] |
| 26 | Camera & juice | H (main + world3d) | boss-scale FOV shifts [S·M] · idle camera breathing [S·L] |
| 27 | Particles | S to touch / L to refactor | budget-aware quality presets [S·M] |
| 28 | Background + regions | S–M | per-region hazard props (ice drift, asteroids) [M·M] · wormhole-tinted bg per region [S·M] |
| 29 | Post-processing | M | damage vignette pulse [S·M] · boss-phase chromatic kick [S·L] |
| 30 | HUD + 8 screens | H (1,774 L) | split settings/shop into sub-scripts (enables #4) [L·M] · minimal-HUD toggle for shots [S·L] |

### Tier 5 — Audio
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 31 | SFX (procedural) | S (286 L) | positional stereo pan [S·M] · UI family (hover/click) [S·L] |
| 32 | Music | M (gen pipeline) | handmade movement-0 stem for region 0 [M·M] |
| 33 | Adaptive heat layer | S–M (shipped M1) | tuning pass w/ playtest [S·L] |
| 34 | Bus mixing | S (87 L) | SFX sidechain duck under boss stingers [S·L] |

### Added 2026-12-14
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 35 | Thruster chain | M (recent, player+main) | air-control tuning pass [S·M] · plume FX region-tinted [S·M] · fuel-saver mastery rank [M·M] |
| 36 | Singularity black hole | **S** (84 L, self-driven — ideal sandbox) | infall audio + entity stretch FX [S·M] · **enemy flee-the-hole AI** [S·H]★ · meta: pull-radius/rank upgrades [S·M] |
| 37 | Tutorial hints | M (hud draw + save) | polish batch: slide/fade anims [S·M] · "hint n of m" counter [S·M] · re-read screen for seen cards [S·M] · always-visible toggle row on NEW GAME [S·M]★ · re-trigger after 2 wipes on a wave [S·M] · card pacing (never mid-boss) [S·M] · keycap glyphs [S·M] |

## 3. Quick-win shortlist (cheap × high impact) — suggested walk order

1. **#36 black hole**: flee-AI + infall audio — brand-new system, S effort, huge feel [S·H]
2. **#15 archetypes**: miner / shield-bearer / zigzagger — proven pattern, S each [S·H]
3. **#8 parry**: perfect-deflect window reflects bullets — pairs with #19 [M·H]
4. **#12 level-up choice card** — the strongest new-player hook [M·H]
5. **#24 overclock sink** — closes the open-economy loop [M·H]
6. **#37 tutorial polish batch** — 7 small cards-of-work, big onboarding payoff [M·H]
7. **#18 set pieces ×3** — table-driven, S each [S·M–H]
8. **#3+#6 gamepad** — one pass through Controls unlocks pad play [M·H]
9. **#16 boss affixes (NG+)** — replayability, rides B6 [M·H]
10. **#2 backup save slot** — cheap insurance for the save system [S·M]

### Still-open roadmap items (pre-v17)
- **G4** full 3-D conversion of everything · C L · W HIGH · open
- **D2** live playtest sign-off · open
- Ghost replay — parked (needs deterministic sim)

## 4. Verify — how testing is done (read before writing any test)
Headless capture per `SESSION.md` (`_cap.gd` + `--script`), PNG ≈190KB+ = real render. All scripts parse clean before a capture run.

**The rules (learned the hard way — every one of these cost a debugging cycle):**

1. **Runner:** `"C:/tools/Godot_v4.7.2-stable_win64.exe" --headless --path . -s tests/_test_x.gd`
   (run from the project dir; exit code 0 = pass). Tests live in `tests/`, named `_test_*.gd`,
   `extends SceneTree`, driven by `process_frame` + a frame counter, `quit(1 if fails > 0 else 0)`.
   `grep` does not exist on this Windows host — search with Python or Godot.
2. **Autoloads (`Game`/`Meta`/`Sfx`) do NOT resolve as identifiers in a `-s` entry script** —
   the script compiles before autoloads exist. Fetch at runtime: `g = root.get_node("Game")`.
   Referencing `Meta.foo` directly in a test = compile error. `--check-only` also reports
   autoload errors as false positives — ignore them.
3. **Test scripts must not reference boss `class_name`s** (`is Boss`) — the `-s` loader compiles
   static deps before autoloads exist, poisoning the whole run. Duck-type instead (`e.get("elite")`).
4. **Never call `get_image()` under `--headless`** — it errors *and can hang* the dummy renderer.
   Guard captures with `DisplayServer.get_name() != "headless"` (note: `OS.has_feature("headless")`
   is **NOT** true under `--headless`). PNG ≈190KB+ = real render; ~4KB = scene failed to load.
5. **New `class_name`s need a rescan before `-s` tests run:** one-off
   `Godot --headless --path . --editor --quit`.
6. **Tests that touch `user://` saves must back up and restore** every file they read or write
   (see `tests/_test_highscore.gd` for the pattern) — never leave test state behind.
7. **After any change, run the full sweep:** `_test_highscore`, `_test_settings`, `_test_mods`,
   `_test_combo`, `_test_behaviors`, `_test_archetypes`, `_test_pacing`, `_test_weapons`
   (+ `_test_nebulae`, `_test_audio` when touching those areas). All green = ship.

---

## 5. Session lessons (2026-12-10, R4/R5b/R5c economy session — READ BEFORE R8)

**R8-critical (the boss base class will hit every one of these):**

1. **`var x :=` silently poisons a whole script on ambiguous types.** Any `:=` over a
   mixed/variant expression (autoload calls, `player.dmg_mult()` returns) fails inference
   → "Cannot infer the type" → the ENTIRE script stops parsing → every test reports
   "Nonexistent function 'start_game' in base 'Node2D'" and looks like a load failure,
   not a parse failure. Symptom mapping: *many identical Node2D errors* = check parse
   FIRST with `--check-only -s file.gd` before touching test code.
2. **Local variable names are function-scoped but must not collide with OTHER locals in
   the same function.** hud.gd already had `var title` in `draw_shop` — reusing `title`
   in the new forge-row loop broke the file. Use prefixed names (`ftitle`) when unsure.
3. **Menu-state actions are dispatched in `_unhandled_input` itself, not the sub-handlers.**
   Pause/hangar/back routing happens per-state in the top-level dispatcher; `_handle_hangar_acts`
   ignores acts like "pause". Tests that cancel a wind-up must inject real key events
   (`_unhandled_input(key_event(KEY_ESCAPE, true))`), not call sub-handlers directly.
4. **Autoloads DO resolve inside project scripts** (`main.gd` references `Meta` freely);
   the compile error only bites `-s` ENTRY scripts (§4 rule 2). Don't chase it in game code.

**Economy/design (carry into R8 balance):**

5. **The cell economy is table-driven end-to-end** (FUEL_ROWS → drops → packs → FORGE →
   charge costs) — a new R8 boss weapon is: BOSS_WEAPONS row + FUEL_ROWS row + boss script
   with `weapon_id` + fire-match arm + starter pack comes free via `unlock_weapon`.
   Verify each arm with one `_test_fuel` phase extension.
6. **Piercing = boss double-dip risk.** Any piercing bullet re-hits bosses every
   overlapping frame; it MUST go through `boss_damage_for`'s halving (floor 1) or it
   shreds bosses. New pierce sources: hook the `or b.pierce` branch, don't reinvent it.
7. **Starter packs interact with exact-count tests**: any test asserting exact fuel counts
   after `unlock_weapon` must overwrite `Meta.fuel` AFTER the unlock (pattern is in
   `_test_fuel` phase_menu). R8's 5 weapons will all get starter packs.
8. **Balance knobs are consts in game_constants.gd** (REGEN_EVERY/REGEN_CAP/CHARGE_COST/
   POWER_MAX/CHARGE_MAX/CONTINUE_COST) — tune there, never hardcode in main.gd.

**Tooling:**

9. **`echo $?` after a pipeline reports the LAST command's code** — `godot ... | grep ...`
   gives grep's exit status, not Godot's. Use `; echo exit=$?` as the first statement, or
   redirect to a file then grep. Same for `timeout`.
10. **Output truncation**: keep test output greppable (one line per check, fixed columns)
    so `cut -c1-70` survives context pressure. The fuel/economy tests follow this.


---

## 5. Things learned this session (append, 2026-12-10 — R4/R5 session)

1. **`_test_driver.gd` is a SCENE runner (`extends Node`), not a `-s` SceneTree test.**
   The "doesn't inherit from SceneTree or MainLoop" alert appears whenever it's launched via
   `--headless -s` or the editor's Run Script. Correct entry: `res://tests/_driver_run.tscn`.
   Not a bug — wrong entry point.
2. **`user://` autosave state leaks between tests.** A stray `autosave_1.save` written by
   `_test_weapons` broke `_test_highscore`'s fresh-state checks. `Meta` has no caching, so
   clearing the saves fixes it instantly. Rule 6 in §4 stands: back up AND restore, and clean
   up any saves you create.
3. **`grep -E "FAIL"` matches summary LABELS.** Tests that print `FAILS: 0` read as failures
   in sweep output. Count `**FAIL**` (the per-check marker) instead, or check exit codes —
   and note `$?` after a pipe is the LAST command's status, not Godot's.
4. **`--check-only -s main.gd` false-positives on autoloads** (`Identifier not found: Meta`) —
   known §4 rule; a full headless run is the only reliable parse check for main.gd.
5. **The python/terminal sandbox here starts in a different cwd than the Bash-style terminal
   tool.** Always use absolute paths (`c:/wave-game/...`) in `python` tool calls.
6. **R4 shipped as: rebalance (shard +5%/lvl, attunement +10%/rank), squared costs
   base×(rank+1)², wave-gated extended ranks (HULL 5 @ w6, DAMAGE 6 @ w9), and the new
   essence-continue sink** (`Game.CONTINUE_COST` 500, ×(bought+1) price, `Meta.continues_bought`
   rides the save so reloads can't re-buy free). `_end_game` tries free continues first, then
   the essence purchase, then game over.
7. **Boss-weapon economy loop is now COMPLETE** (tap → charge → regen → drops → packs →
   FORGE ranks → continue sink), which clears every dependency for **R8** — next up is the
   boss base-class extraction + 5 new bosses as data rows on the R5b fuel table.

---

## P1 — TRUE 3-D conversion, phase 1: arena floor + camera + aim (SHIPPED 2026-12-10)

The "isn't this just 2.5D?" pushback resolution. The game now renders on a real
floor plane under a fixed angled 3-D camera. Sim stays 2-D (1280x720 arena px,
fixed 1/60 step) so the deterministic harness keeps working; everything visual
is Node3D under `world3d`.

**Shipped:**
- `world3d.mode_3d` + `sim_t` (main writes `sim_t += STEP` per fixed step; while
  mode_3d, world3d._process locks its clock to sim time — no wall-clock drift).
- P1 arena floor: emissive grid slab + corner rim glow under a fixed angled
  camera; `_build_p1_floor()`/`_update_p1_floor()` in world3d.gd.
- Full-screen grade retarget: `bt_quad.texture = bg3d_vp.get_texture()` when
  `main.p1_3d` — the bullet-time/chrono grade now samples the 3-D render, so
  chrono effects still work (the old 2-D canvas quad is retired in floor mode).
- Aim: `world3d.screen_to_arena(p)` — mouse-ray → floor-plane intersection
  replaces the screen-locked cam2d math (verified: center screen → arena center).
- `_sync_entity_proj` mode_3d branch: entities pinned via `arena_to_world` +
  FLOOR_LIFT instead of cam2d projection.
- Toggle: `main.p1_3d := true`. Flip to `false` → legacy 2.5-D path runs
  untouched (both paths verified).
- boss_base.gd `_ready()` reparents under world3d when mode_3d (sim unchanged).

**Verification:** T1–T6 archetype suite green (15/15 runs), behaviors ALL PASS,
mods FAILS: 0, pacing PACING PASS, chrono OK, R8 boss suite OK, capture script
tests/_cap23_p1.gd produces correct viewport shots.

**Fixed same-day — test-hygiene flake ("V formation count got 6"):** the ambient
drip spawn fires the moment a setpiece clears (`spawn_timer` advances during
setpieces; `director_cd` only gates the NEXT setpiece, not ambient spawns). A
stray enemy leaked from the gauntlet section's drip-resume phase into swarm(),
and 22/104 (~21%) of drips pick "chaser" → count 6 instead of 5. Dump-verified
(stray at random y from TriangleChaser._ready's randf_range). Fix: `clear_field()`
at every section boundary in tests/_test_archetypes.gd. Not a game bug — the
drip behavior is intended; tests just must isolate sections.

---

## P2 — COMBAT IN 3-D (SHIPPED 2026-12-10, commits 14653f3 + docs)

Bullets are now real 3-D heads with collision that survives tunneling.

- **Swept collision**: player bolts use an enemy-center-to-segment sphere test
  (main.gd) instead of point-overlap — a 140px/frame bolt can no longer tunnel
  through a hitbox. `hit_radius()` per enemy kind + shards.
- **Particles**: kill rings render flat on the arena plane; sparks fly on
  ballistic arcs (no more vertical-plane billboards lying on the floor).
- **Bullet altitude**: bolts ride +0.05 and orbs +0.025 above the floor layer
  so they read as airborne, not painted on.
- **Homing trails**: homing_lance / null_void `queue_redraw()` only while
  steering, so the 2-D trail tracks the turn (straight shots pay nothing).
- **Tests**: `tests/_test_p2_combat.gd` 6/6 (swept hits across all 9 enemy
  kinds + shards); full suite sweep 6/6, 0 errors.

### THE RULE THAT COST THE DAY: sub-pixel proxies
An "invisible bullet" hunt ended at the camera: the proxies were always there,
correctly placed — they were ~10 world-px = 1–2 SCREEN px at the P1 floor
camera. **Any new entity proxy needs ≥24px at PLANE_DIST 2.0 / fov 62**
(heavy/specials ≥40). Current: default/hyper 44, charge 52, lattice 48,
lance/void 40, ebullet 36; chasers read at 68. Harness: `tests/_cap_p2_combat.gd`
(saves `_cap_p2_*.png`, 1280×720).

---

## FORWARD ROADMAP (v16 — the P-phase list, ordered)

| # | Item | C | W/I | Notes |
|---|------|---|-----|-------|
| P3 | Enemies get real 3-D reads | M | HIGH | **DONE 2026-12-12** — distinct mesh treatments shipped; enemies respect the floor layer |
| P4 | Bosses onto the P1 floor | M | HIGH | **DONE 2026-12-12** — boss-scale proxy sizing + sigil rigs verified at floor cam; sub-pixel rule re-derived in SCREEN px during P5 |
| P5 | Pickups/drops in 3-D | S | MED | **DONE 2026-12-12** (d67a92a) — sizes re-derived in SCREEN px (0.61 screen/reg), hover hierarchy via lift |
| P6 | Floor-camera juice pass | S | MED | **DONE 2026-12-12** (4215b42) — camera lean on dash, hit-stop fov kick, kill-driven rim glow; test 8/8 |
| P7 | Legacy 2-D path retirement decision | S | LOW | **DONE 2026-12-12: KEPT as escape hatch** — future 2-D level may reuse it; pre-3-D backups in `G:\wave-game\`; details in SESSION.md §P7 |
| P8 | Performance pass on 3-D | M | MED | **DONE 2026-12-12** — audit: pooling fine, stars/glow negligible; spawn churn fixed via shared solid+cage mesh cache in world3d.gd (0.25 → 0.071 ms/spawn). 720p/1440p stress: 7.4 ms avg w/ particles on, 2.6–2.9 ms off; realistic combat ~4.1–4.8 ms (200+ fps). Numbers in SESSION.md §P8, harness tests/_perf_p8.gd |

The content track is complete too (R8 shipped 2026-12-10, b157fbe — the "R8 boss data
rows" pointer in old session notes was stale; verified green 2026-12-12). Remaining
content-track work: **M1 adaptive music** (prefaced by backlog B2 volume sliders).
Backlog B-items DONE 2026-12-13 (B10/B5/B9/B11/B6/S10/B14/B13/B12) and the D2
live-playtest sign-off LANDED the same day — the track is clear.

**Parked ideas** (see SESSION.md): level-completion transition layer effects
(2026-12-12, user request) + sigil types tied to boss weapon drops — pair
naturally if the transition goes sigil-themed.

**Starting point**: SESSION.md §RESUME HERE + this table. P-table complete AND R8 shipped
— pick from M1 / backlog B-items / parked ideas (see SESSION.md §RESUME HERE).
