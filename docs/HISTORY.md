# Wave Game — Archive

Consolidated 2026-12-14. All superseded roadmaps and session logs, kept for history digs only.
Live docs: `ROADMAP.md` (census + evaluation matrix) · `SESSION.md` (current state). Git history has everything too.

---

# PART 1 — ROADMAP.md v16 (full, pre-consolidation)

# Sacred Geometry — Development Roadmap (v16 — slim, 2026-12-10)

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

## 1. System census (1–34) — current state (2026-12-13, post-B1/B2/B3/B4/B4b/B8/L1/M1)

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

Superseded: the pre-2026-12-13 29-row census (kept in git history); ghost replay parked (needs deterministic sim, B9); parked ideas: level-completion transition, boss-weapon sigil drops; D2 live playtest sign-off open.

## 2. Planned work

**Work order (head of queue first):**

| # | Item | C | W | Status |
|---|---|---|---|---|
| — | ~~R1~~ dual shields (aegis + hold-RMB deflector) | M | HIGH | ✅ 2026-12-10 |
| — | ~~R2~~ chrono toggle + bigger pool (180/20/16) | S | MED | ✅ 2026-12-10 |
| — | ~~R5a~~ weapon selector fix (live-player equip) | M | HIGH | ✅ 2026-12-10 |
| 4 | ~~R4~~ essence rebalance + sinks | M | HIGH | ✅ 2026-12-10 |
| 5 | ~~R5b~~ boss-weapon unique fuel (table-driven) | M | HIGH | ✅ 2026-12-10 (+R5c) |
| 6 | ~~R8~~ boss overhaul + 5 new bosses | L-XL | HIGH | ✅ 2026-12-10 (b157fbe) — verified green 2026-12-12 |
| 7 | **M1** adaptive music intensity (normal waves) | M–L | MED–HIGH | open — biggest presentation gap |
| — | ~~R3~~ high score derived from slots + autosave | S | HIGH | ✅ 2026-12-10 |
| — | ~~R6~~ mouse menus + themed cursor + wheel/RMB | M | MED | ✅ 2026-12-10 |
| — | ~~R7~~ Controls remapping + slot-based secondaries | L | HIGH | ✅ 2026-12-10 |

### M1 — Adaptive music intensity during normal waves · C M–L · W MED–HIGH

Boss themes with phase crossfades already shipped (6c). Missing piece: the region/ambient
tracks are static during normal waves — no danger-driven intensity. Plan: layered stems per
region (calm / combat / danger), crossfade on enemy count + player HP + boss presence; needs
user volume control first-ish (see backlog B2) and care in `main.gd` (boundary refactor B12).
Supersedes v5 item 7 (MIDI-style music) and v7 T2; original specs in `roadmap-old.md`.

### ~~R1 — Shield rework~~ · ✅ SHIPPED 2026-12-10 (dual shields — supersedes Option A)

User direction turned the single-pool Option A into a **dual shield system**:

- **AEGIS** — the small always-on pip shield: base 3, slow trickle recharge (1 pip / 4s,
  140f with the AEGIS mod). The old `+(level-1)` growth is gone (**F1 fixed**; LV14 stays 3).
- **DEFLECTOR** — the powerful front shield, **HOLD RMB** (default, via Controls/R7) to
  project a **±75° frontal arc**. Base 6 charges; each frontal hit absorbed costs 1 charge
  (the enemy still dies, **no i-frames, combo survives** — a successful block, not a hit).
  Hits from behind/broadside fall through to the aegis. Recharge is slow (1 charge / 5s,
  200f with AEGIS) and runs **only while not projected** — tap-blocking beats tanking.
- **Scaling**: HULL PLATING grows both pools (+1/rank; glass −1 / heavy +2 on both);
  `shield_bonus` feeds both (deflector ×2). Level-up / respawn / continue refill both;
  shield + health pickups grant +1 aegis and +2 deflector charges.
- keybinds.json migrates **v2 → v3** (an empty shield binding claims RMB; everything else survives).
- HUD: amber DEFLECTOR bar + "HOLD RMB" hint above the bottom-left panel (white-hot pulse while
  projected); the ship draws a bright amber frontal arc; pip row relabeled AEGIS.
- Verified: `tests/_test_shield.gd` 16/16 (incl. live enemy/bullet absorption and the
  behind-you fall-through), `_test_controls.gd` + v3-migration checks, mods + chrono green.
- **Same-day drain follow-up (see §0)**: hold-drain 0.45/s (full bar ≈ 13 s, HULL slows it),
  burn-out drops the arc + red-flash warning, wave-wall grind fixed (1 pip + 1 cell shattered),
  and the **int-truncation instant-empty bug fixed** (`proj_hp` is float; `mini`→`minf`).
  Suite now 21 checks, zero flakes (dynamic-frame style).

### ~~R2 — Chrono: toggle instead of hold, bigger pool~~ · ✅ SHIPPED 2026-12-10

- **F = toggle**: press ON (drains), press again OFF; auto-OFF at 0 via Controls `just_pressed`.
- **Bigger meter**: base 100 → **180**, drain **20/s**, full bar ≈ **9 s**; recharge 9 → **16/s**
  (scaled with the pool — see session addendum). Energy pickup 40 → **72**.
- RMB mirror **removed** (`_mouse_button` chrono branch deleted); chrono = `[F]` only, remappable.
- keybinds.json migrated v1 → v2 (mouse entries dropped from chrono on load).
- Verified by `tests/_test_chrono.gd` (8/8) + updated `_test_controls.gd`.

### ~~R4 — Essence economy rebalance + new sinks~~ · ✅ SHIPPED 2026-12-10

Original spec (kept for reference): · C M · W HIGH

- **Income down** (F4: catalog fully bought ~wave 15): shard level-scaling +10%/lvl → +5%/lvl
  (or flat); enemy payouts trimmed ~30–40%; attunement +15%/rank → +10%/rank.
- **Costs up**: `base × (rank+1)` → `base × (rank+1)²`, bases ~1.5× → catalog ≈ 15–20k.
- **Sinks**: ship now = boss-weapon fuel (R5b) + extended upgrade ranks (HULL 3→5, DAMAGE 4→6,
  gated by wave/level) + essence-bought game-over continues. Follow-ups: consumables,
  cosmetics, overclock tokens (full brainstorm in `roadmap-old.md`).

### ~~R5 — Boss weapon selector fix + unique fuel~~ · ✅ ALL SHIPPED 2026-12-10 (R5a + R5b + R5c)

- **R5a fix first** (F5) — **DONE 2026-12-10**: live push added in `_handle_weapons_acts` (main.gd) — equip now writes `player.equipped_weapon` immediately, run-start copy unchanged; repro+verification in `tests/_test_weapons.gd` (18 checks: run-start copy, mid-run equip via the real menu path, per-weapon bullet count/type/weapon_id, default fallback). Full sweep green (`_test_driver` has a PRE-EXISTING parse error at line 27, not in the §4 list; `_test_shield` flake-watched: 1 load-induced fail, 5/5 clean reruns).
- **R5a original spec** (F5): menu equips write `Meta.equipped_weapon` but firing reads
  `player.equipped_weapon`, copied only at run start. Push equips into the live player
  immediately (equip + run start), and verify at runtime that `weapon_id` actually changes
  bullet behaviour in `projectile.gd`/fire code — runtime repro is step 1.
- **R5b fuel** (unique per weapon): TWIN FANG → Fang Cells, NOVA BURST → Nova Charges,
  HOMING LANCE → Lance Cores. Guaranteed drop burst from that boss's kill (+ small elite
  chance); essence-bought shop rows; 1 fuel/volley, at 0 fall back to default blaster;
  persisted in meta slots. HUD fuel counter by weapon name. Build **table-driven**
  (fuel → weapon → drop source → price) so R8's 5 weapons are pure data. Balance: keep 2×
  boss bonus; fuel makes spam costly. (D3 open: starting grant, burst size, prices.)

### ~~R8 — Boss roster expansion: 5 new bosses + overhaul~~ · ✅ SHIPPED 2026-12-10 (b157fbe)

**Shipped**: `boss_base.gd` shared brain + boss_hydra/titan/prism/choir/monolith.gd; 8
BOSS_WEAPONS ids + FUEL_ROWS rows; spawn/pattern/fire-match arms wired in main.gd;
`tests/_test_r8_bosses.gd` (fuel-table consistency, per-boss patterns/2× identity, elite
form, starter packs) green — re-run verified 2026-12-12. Original spec follows.

Depends on R5a/R5b + R4 + R7. First step: extract a **shared boss base class** (phase /
pattern / telegraph / drops) from the 3 existing bosses so all 8 share one brain; per-boss
behavior scripts only. Each new boss: unique Fx3d geometry identity, 3 phases × 4 patterns,
telegraphs, arena tint + music cue, elite form for the post-wave-15 pool, unique weapon with
its own fuel (R5b data row), essence-buyable in hangar. Placeholder lineup: Fractal Hydra,
Lattice Titan, Vortex Prism, Shard Choir, Monolith Null. Extend `tests/` boss determinism +
`_cap*` capture per boss.

### G4 — Everything exists in 3-D (flat-layer conversion) · C L · W HIGH · open

User order 2026-12-10: "converting this game and all its assets, background, everything so
that it exists in this 3-D plane." Audit result: the world3d.gd stage (camera, key/fill
lights, stars, nebulae, arena rim) + every gameplay entity proxy are already real 3-D, and
the 2-D gradient backdrop is retired. What still floats as flat 2-D *above* the 3-D scene:

- **G4a — particles → 3-D** · ✅ SHIPPED 2026-12-10: `world3d` pools all particles
  into two additive MultiMeshes (disc billboards for dots/trails/spark-streaks,
  annulus for shockwave rings), packed onto the gameplay plane every frame via
  `arena_to_world`; fades premultiplied into instance RGB; 2048+160 capacity.
  2-D `_draw` kept as the no-world3d fallback. Verified: `tests/_cap22.gd`
  capture + T1–T6 suite green.
  `particle.gd` (dots/trails/sparks/rings, `_draw` circles &
  arcs) → pooled billboards in `world3d` (disc-texture MultiMesh for dots/trails/sparks,
  annulus for rings, additive + bloom-friendly, per-instance color+scale). 2-D sim (pos/vel/
  life) unchanged so tests stay green; `_draw` kept only as the no-world3d fallback.
- **G4b — atmosphere → 3-D**: `atmosphere.gd` foreground veils + boost warp streaks →
  real 3-D geometry streaming past the gameplay plane.
- **G4c — WaveWall**: the last 2-D entity ("cell barrier by design"). Decide: real 3-D
  wall grid on the plane, or keep 2-D with a written rationale.
- **G4d — main.gd flat effects**: trails/rings/flash layers drawn on the 2-D world canvas
  → 3-D (screen shake & hit-stop are camera/sim effects and stay as-is).
- **G4e — retire the 2-D world canvas**: once nothing world-space draws in 2-D, the world
  layer's z-stacking goes away; 3-D becomes the primary render surface. Bullet-time grade
  (`bullet_time.gdshader` SubViewport) retargets to the 3-D output. HUD/menus stay a 2-D
  overlay by design (Max Payne rule).

Invariant: simulation stays 2-D internally (determinism tests, capture scripts, and game
feel untouched). Order: G4a → G4b → G4c → G4d → G4e.

### Decisions log

- **D1 ✅** shield Option A: hits while projected consume 1 pip + i-frames; no can't-fire tradeoff.
- **D1b ✅** pool = base 6, cap 9, no level scaling; difficulty `shield_bonus` kept.
- **D4 ✅** cursor: cyan aim-crosshair motif — **shipped with R6**.
- **D5 ✅** high score derived from slots — **shipped with R3**.
- **D2 ✅** chrono numbers SHIPPED as proposed (180 / 20 per s / ~9 s, recharge 16) —
  **live playtest sign-off 2026-12-13: "feels great"** (user, post-backlog build).
- **D3 ⏳** fuel economy (starting grant, burst size, price/10 units) — settle when R5b is built.

### Code findings still live (full F1–F7 table in `roadmap-old.md`)

- ~~**F1** unbounded shield scaling~~ → **resolved by R1**. ~~**F2** chrono hold-only, 100 pool~~ → **resolved by R2**.
- ~~**F4** essence income outruns ~3,840 catalog~~ → **resolved by R4** (2026-12-10). ~~**F5** equip never reaches live player~~ → **resolved by R5a**.
- (F3 high score, F6 hardcoded keys, F7 keyboard-only menus — all resolved by R3/R7/R6.)

---

## 3. Open backlog (consolidated from v7 T-items / v5 / v6 — details in `roadmap-old.md`)

| # | Item | C | I | Notes |
|---|---|---|---|---|
| B1 | Powerup tiers / rarity | M | Med | 8 flat types; rarity colors ×2/×3/×5, stacking caps, epic = boss-only (v7 T4) |
| B2 | Audio volume sliders | S | Med | Music/SFX/Master → `settings.json`; pairs with M1 (v7 T6) |
| B3 | Enemy archetypes 8–10 | S each | Med-H | orbiter / sniper / splitter-mini / decoy — proven G4.1 harness (v7 T7) |
| B4 | Set-piece vocabulary | S-M | Med | pincer / essence rain / duel / clockwork — `setpiece_script` rows (v7 T8) |
| B5 | Stamina rebalance | S | L-M | drain² speed-scaled or burst-dash (v7 T9) |
| B6 | NG+ / endless scaling | M | Med | needs B7 first (v7 T10) |
| B7 | Save schema versioning | S | Low* | *gates B6/B8; `"ver": N` + migration chain (v7 T5) — do before either |
| B8 | Achievements / run stats | M | L-M | needs B7 (v7 T11) |
| B9 | Colorblind palettes | S | Low | 2–3 presets in settings (v7 T12; also v5 settings remainder) |
| B10 | SFX variation pools | S | L-M | pitch/texture variants per boom/pickup (v7 T13) |
| B11 | Shield system depth | S-M | Med | overshield / shield slam / last-stand — pairs with R1 + B1 (v7 T14) |
| ~~B12~~ | ~~`main.gd` boundary refactor~~ **DONE 2026-12-13** | — | — | Shipped as the *brain split*: `spawn_director.gd` (ambient pool gates, setpiece pool/tables/banner copy, weighted pick) + `music_director.gd` (danger formula, Schmitt trigger, movement map, heat-target decision, MUSIC/HEAT constants). `main.gd` keeps all state + tick loop and its old methods/constants are thin delegators/aliases (`SETPIECES`, `MUSIC_VOL`, `HEAT_*`), so every call site and all 38 suites were untouched. Full state ownership move rejected: tests hold ~150 direct `main.<music state>` refs and GDScript has no property forwarding. `_test_b12.gd` 41/41; main.gd 3,814 → 3,672 lines. |
| B13 | Map / progression system | M | Med | ✅ DONE 2026-12-13 — radar already existed; shipped the run track (region-cycle timeline + boss-charge bar + NG+ door) (v5 item 8) |
| B14 | New enemy families | M | Med | torus / stellated forms (v5 P2) |
| B15 | Test re-runs | S | — | ~~full headless suite after R6 + slot tests~~ **DONE 2026-12-10** (R2 session): full sweep green; slot semantics covered in `_test_controls.gd` |

Graphics items G0–G3 are complete or superseded by the G3 true-3-D sweep (2026-12-09);
G1.1 depth layers / G1.2 reflections are moot now that entities render in real 3-D.
All graphics checklists preserved in `roadmap-old.md`.

---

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

# PART 2 — SESSION.md (pre-slim, as of 2026-12-14)

# Wave Game — Session State
Last updated: 2026-12-14 (tutorial-dismiss hardening + 3-act wormhole rework).
Read this first after a context reset.

## TUTORIAL/WARP REWORK, 2026-12-14 (follow-up to the cards+hole+warp commit)
- **Tutorial dismiss hardened**: `_unhandled_input` used to close a card on
  ANY unhandled input — including mouse motion, so a stray click/move while
  shooting insta-killed it. Now: the card swallows ALL input; only a real
  key press (not echo) closes it, and only after a 0.8 s grace (`tut_at`).
- **Wormhole is now a 3-act sequence** (`game.WARP_DUR = 3.4`, was 2.6 flat
  overlay). hud._draw_warp phases by prog = 1 - warp_t/WARP_DUR:
  act 1 (0-42%) a black disk opens with burning rim + spiral streaks being
  sucked in; act 2 (42-60%) full blackout with faint arcs/drifting stars;
  act 3 (60-100%) iris opens (giant-stroke annulus trick: draw_arc at
  hole+cover with width cover*2) revealing the NEW level, rim glow + outward
  streaks. hud draw order moved: warp UNDER banner/toast/card so the wave
  banner reads over the black.
- **Wave banner deferred**: boss kill stores `warp_banner = [text, sub, col]`
  instead of show_banner; step_game fires it (with a level_up sting) once
  warp_t <= WARP_DUR*0.55, i.e. as the blackout lands. Flags reset in
  start_game.
- GOTCHAS: (1) `hypot()` is NOT a Godot global — use Vector2(w,h).length();
  (2) hud's `var game` is untyped, so `game.WARP_DUR` is Variant — annotate
  chained vars `: float` or parse-error cascades; (3) `-s` + `--headless`
  can't resolve the `Game` autoload identifier (harmless noise for branches
  that don't touch it; windowed `-s` runs are the way for captures);
  (4) tests/_test_driver.gd is NOT a SceneTree script — don't run it with
  -s or Godot pops an alert; (5) capture drift: the live sim keeps stepping
  warp_t between frame-8 setup and frame-60 snap (~0.4 s) — _cap_fx overshoots
  warp_t to compensate. CAP_SHOT=warp1|warp2|warp3 = the three acts.

## TUTORIAL + SINGULARITY + WORMHOLE, 2026-12-14
- **Tutorial system**: one-time how-to cards (main.gd TUT_CARDS: thruster,
  weapon, energy, fuel, pow/nuke, hole). Trigger on first pickup / first
  thruster press; world freezes while a card is up (step_game pump); ANY key
  dismisses (_unhandled_input early-return) + 9 s auto-dismiss safety net
  (hud._draw_tut_card). Seen-list rides the SAVE (Meta.tut_seen, junk-tolerant
  restore); a fresh NEW GAME gets hints back (reset clears it). Toggle:
  TUTORIAL HINTS row in settings AND press move_left while the NEW GAME
  confirm is armed on the title screen (line updates to show ON/OFF live).
- **Singularity powerup** ("hole" type, violet, label O; ambient drop pool):
  spawns BlackHole (new blackhole.gd, self-driven _physics_process gated on
  game.state). Pull radius 300 (enemies dragged in, their bullets vaporised),
  grind core 64 (check_hit x3/tick, kills pay shards, no loot chain), bosses
  dragged 70 px/s + bitten every 6th tick, life 7 s, fade in/out. Reaped in
  step_game; cleared in start_game.
- **Wormhole transition**: boss kill sets warp_t = 2.6 + toast; hud._draw_warp
  draws expanding rings + radial star streaks + white-out flash. (SUPERSEDED
  same day by the 3-act rework above — WARP_DUR 3.4, phased disk/blackout/iris.)
- **Tests**: tests/_cap_fx.gd (CAP_SHOT=tut|hole|warp -> out/cap_fx_*.png,
  verified numerically). Sweep green: powjump, settings, economy, save_ver,
  ng, thrust, controls, slam, fuel.

Read this first after a context reset.

## SHOP v2, 2026-12-14 (scrolling shop + NUKE consumable, commits a2f9a62→next)
- **Wordless nuke** (a2f9a62): the POW! pickup became a pure FX eruption —
  `_pow_burst` kills EVERY enemy ship arena-wide + vaporises all enemy fire;
  bosses take a 20×-tier bite instead of dying. Drop label is just `*`.
  The comic "POW!" HUD glyph is deleted (no state, no draw code, no tests).
- **Shop scrolling**: `_draw_menu_shop` does a layout pre-pass (unscrolled
  row baselines yu0/fu0/fo0/nu0 + section headers), eases `game.shop_scroll`
  toward a selection-follow target (lerpf 0.45), draws rows offset by `sc`,
  and CULLS any row/whose band doesn't fit the window [view_top, view_bot]
  so nothing bleeds under the fixed header/footer. Scrollbar thumb right edge.
  `shop_scroll` resets to 0 on shop open. Wheel works free (routes via
  move_up/down → selection follow). GOTCHA: `var x := game.some_var` fails
  to infer (Variant) — annotate `: float` explicitly.
- **NUKE purchase**: new ARSENAL section, last row of the shop list (index =
  upg+fuel+forge). `Meta.nuke_stock` (cap 3, price 400, `buy_nuke()`) rides
  the save ("nuke_stock" key, junk-discipline restore, old saves → 0).
  `start_game()` spends ALL stock AFTER the pickup-array clear, spawning each
  as a grabbable "pow" drop ahead of the player (380+90i, mid ± 110).
- Capture: `tests/_cap_shop.gd` (CAP_SHOT=top|bot). NOTE: shop draws under
  `state = "hangar"`, not "menu". Autoloads aren't globals in `-s` scripts —
  use `root.get_node("Meta")`.
- Status: `_test_powjump` FAILS: 0, `_test_thrust` OK. Visuals confirmed top
  and bottom of the scroll range.

## SLAM v2, 2026-12-14 (part 4, commit 09fe38e)
- **Wall breach**: `WaveWall.slam_breach(cx, cy, r)` shatters EVERY solid
  cell within the blast (seam-distance aware — the node sits at the origin).
  `_slam_impact` mirrors the bullet-shatter rewards per cell (kill points,
  spark/ring at the seam, shard, per-cell signature-drop roll).
- **Sound**: impact plays `play_sound("hit")` — the same crack bullets make.
- **Grace**: `try_slam()` sets `invuln = 12` (0.2 s) so the dive never eats
  a hit; `_slam_impact` re-arms `maxi(invuln, 12)` at impact. All four hit
  gates already read `invuln`, so coverage is automatic.
- **HUD**: both bottom panels are now 4-row symmetric stacks (baselines
  py+14/32/50/68): left = AEGIS / DEFLECTOR / WEAPON / LV, right = LIVES /
  THRUSTER / CHRONO / STA. THRUSTER bar flush right, "3x TAP: SLAM" hint
  right-aligned beside it. DEFLECTOR promoted from a floating strip to a
  panel row.
- **Tests**: _test_thrust.gd +10 checks (breach band count, far-seam miss,
  grace timing, wiring) — all suites green.

## BULLET VISUALS, 2026-12-14 (part 3)
- **Airborne fire origin**: projectiles carry `lift_px` (arena px) stamped at
  spawn from `player.air_h` in all three player-shot paths (`add_bullet`,
  `fire_charge`, `_add_boss_bullet`); `entity_visual()` emits it as `"off"`
  so the 3-D head leaves the lifted hull and keeps that altitude for the
  flight. 2-D hit logic untouched. Grounded shots carry zero (no `off` key).
- **Charge bolt bigger**: proxy_px 52 -> 64 (~23%) per user ask; knobs are
  the match table in projectile.gd `proxy_px()`.
- **Tests**: new tests/_test_bulletvis.gd — 6 checks, 0 fails.

## THRUSTER HOVER + SLAM, 2026-12-14 (part 2)
- **One SPACE press routes by state** via `player.thrust_press()` (returns
  TEV_HOP/THRUST/SLAM/NONE; main.gd picks FX). **Deterministic chain (user
  ask, v2): tap 1 hop → tap 2 ALWAYS ignites the thruster → tap 3 (hovering
  or cutting down) ALWAYS slams.** No timing windows — SLAM_WINDOW was
  removed in follow-up commit.
- **Gauge**: THRUST_MAX 100, drain 55/s (~1.8s flight), regen 30/s grounded,
  min 20 to ignite. Fuel-out = gentle CUT descent (220 px/s) + normal
  landing; slam = 620 px/s dive.
- **Slam impact** (`_slam_impact` in main.gd): SLAM_R 150px shockwave —
  fodder dies (shard, no loot chain, WaveWall excluded), bosses clip;
  rings + shake + boom. FX: "SLAM!" toast, hover exhaust sparks, HUD
  THRUSTER bar above the deflector strip (hud.gd, cyan/white-pulse/red-flash).
- **air_h is now the single source of visual height** (hop arc, hover, cut,
  slam all feed it); entity_visual + _hop_off (shield/phantoms) ride air_h.
  airborne() = air_t>0 or air_h>0, so all four hit gates stay covered.
  HOP_PX is 75 (wall-clear fix, b150509) — the stale "34" below is history.
- **Tests**: tests/_test_thrust.gd — 37 checks, 0 fails (chain routing,
  gauge drain/regen/min gate, cut vs slam landings, wiring). _test_powjump
  FAILS: 0, _check_hop3d fails=0 (rig_gap 0.0), _test_controls 51 OK.

## POW! + THRUSTER JUMP, 2026-12-14
- **POW! burst powerup** (`_pow_burst` in main.gd, "pow" type in powerup.gd):
  pickup detonates a 400px comic shockwave — vaporises enemy bullets (spark
  per pop), 5x tier damage to enemies (kills pay shards, no loot chain), half
  bite to nearby bosses, double ring + sparks + shake + boom, HUD "POW!" glyph
  (hud.pow_burst, tilt + pop-in). Sources: any-kill rare drop (~2.2%), boss
  drop pools, ambient pool. Knobs: radius/damage live in `_pow_burst`.
- **Thruster jump (SPACE)**: player.gd consts AIR_TIME 0.45s / AIR_CD 0.95s /
  HOP_PX 34 (visual lift only, via entity_visual "off"; sim untouched). All
  four hit gates in main.gd skip the player while `player.airborne()`.
- **Keybind scheme v4**: SPACE now owns the new `thruster` action; fire is
  LMB-only. controls.gd migrates v3 saves (strips SPACE from fire, keeps
  customs, backup file written). CONTROLS page lists thruster. **If fire-on-
  space feels missed, rebind fire or flip the defaults — user decision.**
- **Tests**: new tests/_test_powjump.gd (24 checks: hop logic, all 4 gates,
  live POW burst vs real bullet/dart fixtures, v3->v4 migration). Fixed two
  real bugs it caught: `EnemyBullet` has no `.active` (use queue_free), and a
  type-inference parse error. tests/_test_controls.gd expectations updated to
  the v4 scheme (SPACE->thruster, fire label LMB).
- **Full sweep 2026-12-14**: all 41 suites exit 0, zero real failures; driver
  scene (`res://tests/_driver_run.tscn`, NOT a -s script) T1-T6 ok. Known
  benign noise: b12/b14 Nil-fixture SCRIPT ERRORs + nebulae save_png-null in
  headless — all pre-existing, tests pass through them.
- Capture scripts: tests/_cap_powjump.gd -> tests/out/cap_powjump_{pow,jump}.png.
- **BUGFIX (same day, user report "ship isn't actually jumping"):** world3d's
  entity sync DROPPED the `off` vector in the mode_3d branch
  (`(w + cam.basis*off) if not mode_3d else (w + UP*lift)`) — the hop arc and
  all pickup bobs (shard/fuel/powerup, ±3-5px) were computed but never
  rendered in the 3-D rig. Fixed: mode_3d branch now adds `off` (already in
  world units, Y-up). New guard `tests/_check_hop3d.gd` (headless, measures
  ship proxy Y grounded vs apex + shield-rig tracking + wall clearance).
- **Follow-ups (same day, user playtest):** HOP_PX 34 -> **75** (user: "jump
  high enough to clear the wall"; WALL_H 0.58, apex now 0.849) and the shield
  rig + phantom rig were free-standing Node3Ds placed WITHOUT `off` - they
  stayed on the floor mid-hop (user: "shield doesn't move with the ship").
  Fixed via shared `_hop_off(n)` helper in world3d.gd; guard asserts rig tracks
  ship at apex (gap 0.0).
- User confirmed wall brightness reads fine 2026-12-14 (closes the open item
  below).

## ENTITY HULL-DETAIL TEXTURES, 2026-12-14 (parked-plan item finally shipped)
- **UVs everywhere**: `_faceted_mesh` now emits per-triangle box-projection UVs
  (dominant-axis projection, whole-mesh bbox normalised, pre-multiplied by
  `ENT_TEX_REPEAT := 1.0`). Positions/normals/winding untouched; the wall/floor/
  particle paths don't go through it. 2-D sim unaffected (additive render data).
- **New assets** (`assets/textures/`): Poly Haven `blue_metal_plate` diff+nor+rough
  1K (CC0, CREDITS.txt updated) + **`ent_hull_detail_1k.png`** — baked offline
  (PIL): grayscale luminance, 2/98-percentile normalised, remapped 0.70..1.06.
  Raw diffuse was too dark to use directly (median lum 0.23).
- **`_ent_mat` skin**: for every kind EXCEPT bullet/ebullet/shard/drop/fuel —
  albedo_texture = neutral detail map (multiplies palette albedo, hue survives),
  albedo bumped 0.55 -> 0.65 to hold average brightness (map mean 0.85),
  roughness_texture = blue_metal_plate rough raw, roughness 1.0. Emission untouched
  (G3.2b lesson respected). Env `ENT_SKIN=none` restores the flat look; toggle
  mirrors `FLOOR_SKIN`.
- **Capture**: `tests/_cap_tex1.gd` (close-range line-up, `CAP_TAG` env picks the
  filename) -> `tests/out/_cap_tex1_{textured,flat}.png`. 3x zoom A/B eyeballed by
  the agent (workaround for the image-tool path issue: copy PNGs into the agent
  cwd first, `view_image` can't read C:\wave-game directly). Verdict: subtle
  facet mottle + sheen variation, hue preserved, no darkening.
- **Tests**: full sweep 39 suites, zero **FAIL** markers; `_test_driver` T1-T6 ok
  (scene runner). New textures needed one `--headless --import` rescan.
- **Knobs if user wants more/less**: detail range in the baked PNG (re-bake with
  PIL, e.g. 0.55..1.15 = stronger), `ENT_TEX_REPEAT` (more panel lines), or
  `ENT_SKIN=none` per launch.
- CLOSED 2026-12-14: user confirmed wall brightness reads fine.

## SESSION CLOSE 2026-12-14
- Wall restyle + brightness pass wrapped here; user: "good progress for today, let's wrap it up".
- Brightness pass (post cap_wall2): bumped shimmer alpha, body emission, core and
  rail intensities one notch to match the original vibrant neon red; re-captured
  `tests/out/cap_wall2_{a_curtain,b_pulse}.png` clean, zero script errors.
  NOT visually eyeballed by the agent (image-view tool path issue) — user to confirm
  brightness reads right next session; if too hot/dim, the four values above are the knobs.
- Possible next-session items: verify fused-segment seams at close range, then enemy/
  character textures (Poly Haven) were the original broader plan but only floor/bg shipped.

## WAVE-WALL 3D RESTYLE, 2026-12-14 (user playtest: "tiles" look)
- User screenshot showed the barrier reading as a stack of tiles: red slabs +
  flat light-blue shattered-cell floor seams. Fix in `world3d.gd` only
  (`wave_wall.gd` untouched; its 2-D `_draw` was already continuous):
  - **Floor seams GONE** — no more blue flat tiles under shot cells; a gap is
    now clean floor.
  - **Full-depth cell slabs** (`CELL_H * FLOOR_S`, no 6 px gap) so contiguous
    solids touch end-to-end and fuse into one curtain.
  - Per cell: hot inner **core strip** (kept z-shrunk 8% vs the body or its
    coplanar faces z-fight) + bright **top rail**, both children of the body
    slab so the solid/gap toggle covers all three.
  - Shimmer phase `+ float(i)` removed (neighbouring cells flickering out of
    step re-created the tile look); one curtain-wide breath + pulse band now
    drives body/core/rail emission together.
- Capture: `tests/_cap_wall2.gd` (windowed `-s` run; `Wall.new()` via
  `load("res://wave_wall.gd")` — direct global-class identifiers in a `-s`
  entry script fail parse-time autoload resolution) →
  `tests/out/cap_wall2_{a_curtain,b_pulse}.png`; boot clean, no script errors.
  Wall parked at x=580 with cells 6-8 + 13 shot open for the shots.

## CUT DECK + TRAPEZOID v2, 2026-12-13 (user-drawn lines/arrows on 1080p capture)
- **Deck CUT to a band** (`game_constants.gd`): `FLOOR_FAR_EXT := -144` /
  `FLOOR_NEAR_EXT := 64` -> deck spans arena y **144..784** only (was -128..912,
  full screen). Above the far edge and below the near edge = dome/starfield void,
  matching the user's two red lines (screen y~436/977 @1080p vs drawn 430/985).
  Both edges land on 64-px grid lines: phase y0 = -360-ext_n must be 24 mod 64, so
  ext_n stays a multiple of 64 (64 ✓); -424 ≡ 24 mod 64 ✓. `_build_p1_floor` is
  generic in ext, no code change there.
- **Corner posts GONE**: `_update_arena_rim` early-returns + hides `_arena_rim`
  when `mode_3d` (the additive rim quad read as 4 glowing corner posts; user
  circled all four). 2-D mode untouched. No rim in P1 anymore — cut deck edges
  against the dome do the boundary work.
- **Ship trapezoid v2** (user red arrows): `PLAY_TOP := 180`, `PLAY_BOTTOM := 750`,
  `PLAY_HW_TOP := 1140`, `PLAY_HW_BOT := 744`. Arrow coords solved through the
  pinhole camera (eye (0,7.6,-6.4), vfov 62, F~899px@1080p, screen x~25/1895,
  y~450/930). `player.gd _clamp_play` unchanged (lerps the four constants).
- Verified: `tests/_cap31_cut.gd` -> far corner settles (-500, 180), near corner
  (1384, 750), shots `tests/out/_cap31_{farcorner,nearcorner,centre}.png` show
  the cut band, void top+bottom, no posts. Run:
  `C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap31_cut.gd`.

## VISUAL + FEEL PASS 2026-12-13 (post-ROADMAP, user-driven)
- **Floor/background textures**: Poly Haven CC0 maps wired in (`granite_tile` arena
  slab; `FLOOR_SKIN` env still selects, "none" = plain dark).
  Background images + stars restored in 3D (bt_quad); dome + star pixel detail up.
- **Arena side wings** (`world3d.gd _build_p1_floor`): the slab quad + grid stretch
  `FLOOR_WING_PX := 1408` arena px left AND right (half-width 640 -> 2048 px = 20.48
  world u), so the deck meets the screen edges; far/near edges UNCHANGED so the dome +
  stars stay visible in the band above the rim, and the glowing rim still marks play.
  `uv1_scale` widened with the quad; 1408 = 22*64 so grid phase stays exact. Supersedes
  the earlier full-screen "apron" (12288x8192 metal_plate quad, REMOVED): it covered
  every camera ray (top-of-screen ray hits the plane at z=18.1, apron reached z=52.7)
  which occluded the entire sky dome — "background completely gone". Camera facts used:
  CAM_P1 at (0, 7.63, -6.4), pitch ~48 deg, vfov 62 -> left-edge rays need |x| ~13.2 u
  at the slab far edge (z=3.6); 20.48 u keeps margin for director wobble.
- **Blaster impact SFX** (`sfx.gd` + `main.gd`): new `Sfx.hit(p)` (falling square
  pew-thud + lowpass noise crack + sub) replaces the glassy `break_hit` at the three
  bullet-impact sites (boss / duo boss / enemies). `break` untouched for deflects,
  shields, essence pops. Dict is now **16 players**; `_test_audio` + `_test_sfxvar`
  pins updated 15 -> 16. Polyphony 3, 3-variant pool, +/-5% pitch jitter.
- **Weapon tier**: level 2 is now a tight twin volley (2x normal, +/-0.07 rad) before
  the level-3 hyper burst — no more 1 -> 3 jump. Total dmg unchanged (4).
- Gotchas: (1) script-compile failures surface as "Nonexistent function ... on Node3D";
  (2) early-frame captures (~50 f) hide the background fade-in and can mask sky
  occlusion bugs — `_cap30_bg.gd` now snaps at f=300 AND prints screen-edge ray/floor
  hit points, which is how the apron-vs-dome occlusion was measured.
- All green: `_test_weapons`, `_test_audio`, `_test_sfxvar` (FAILS: 0), capture clean.

## STATE: ROADMAP CLEAR 🎉
All backlog B-items shipped (B10, B5, B9, B11, B6, S10, B14, B13, B12) with a
green 39-suite sweep, and the user live-playtested the build: **"feels great"**.
D2 (chrono + R1/R2 numbers) signed off 2026-12-13. No open code items.
Possible future work (all parked, not committed): M1 adaptive music, ghost
replay (needs deterministic sim), level-completion transitions + sigil drops.

## BACKLOG RUN 2026-12-13 (user: "lets do all of it") — IN PROGRESS
Order of attack: B10 ✅ → B5 ✅ → B9 ✅ → B11 ✅ → B6 ✅ → transitions+sigil drops ✅ (S10)
→ B14 ✅ → B13 ✅ → B12 ✅ → D2 ✅ (user playtest: "feels great", 2026-12-13).
**RUN COMPLETE — nothing remains.**

### _test_slam flake — SOLVED 2026-12-13 (test-only fix, game untouched)
The ~40-75% "slam fired on release" failures were NEVER the full-AEGIS gate
(instrumented runs: shield 3/3 intact, slam fired every time). True cause: the
detector waited for `stamina <= max-35`, but stamina regen (+0.6/f past the
30-frame idle gate) lifted the spent bar back over the threshold before the
next frame sampled it — pass/fail was tick-order luck. Fix: the test pins
`p.stamina_idle = 0` every frame (regen off, cost exact) + keeps invuln/top-up
hygiene so the AEGIS can't drop mid-trigger. Result: 8/8 runs exit 0.
**Gate stays FULL AEGIS by design — do not loosen it to fix tests.**

### B12 — main.gd boundary refactor: DONE (2026-12-13)
Shipped as the **brain split** — decisions moved out, state stayed:
- `spawn_director.gd` (RefCounted, `game` back-ref): ambient pool gates + region
  bias, setpiece pool gates + never-twice guard, all 7 scripted spawn tables,
  `pick`/`roll` weighted selection, banner copy (`BANNERS`), `SETPIECES`.
- `music_director.gd` (RefCounted, `game` back-ref): `MUSIC_MOVEMENTS/VOL/FADE`
  + `HEAT_ENTER/EXIT/RAMP` constants, `danger()` formula, `heat_wanted()` Schmitt
  trigger, `movement_for_wave()`, `heat_target()` one-frame mix decision.
- `main.gd` keeps ALL state (setpiece*, music players/tracks/heat/duck/boss slots)
  and the tick loop; old methods/constants are thin delegators/aliases
  (`ambient_pool`, `spawn_enemy`, `_setpiece_*`, `_start_setpiece`, `music_danger`,
  `_heat_wanted`, `_update_music_heat`, `SETPIECES`, `MUSIC_*`, `HEAT_*`), built
  lazily via `_dir()`/`_music_dir()` helpers + in `_ready`.
- **Full state-ownership move REJECTED on purpose:** tests hold ~150 direct
  `main.<music state>` refs (heat_player, duck_db, music_on...) and GDScript has
  no property forwarding — moving state would mean magic `_get/_set` or touching
  dozens of suites. Brain split gives the boundary with zero call-site churn.
- main.gd 3,814 → 3,672 lines. `tests/_test_b12.gd`: **41/41, exit 0**.
- Driver T1–T6 ok. Full sweep: see below.
- Gotcha caught in review: banner typo "PINCHER" → "PINCER" before commit.

### B13 — map / progression: DONE (2026-12-13)
Scope decision (v5 item 8 "wave track vs radar"): the radar branch was already
shipped (`hud._draw_radar`), so B13 = the **run track**: a top-center timeline
answering "where am I in the run".
- **Game pure helpers** (`game_constants.gd`, append-only): `TRACK_CYCLE := 20`
  (mirrors Background 10 regions × 2 waves), `cycle_wave(level, cycle)` →
  1..cycle position, `boss_charge(score, from, to)` → clamped 0..1 with
  zero/inverted-span guards.
- **Background**: `region_color(wave)` → REGIONS[col_a] — the track cells
  borrow the live palette so the timeline always matches the backdrop.
- **main.gd**: `next_boss_from` = the score the current boss window started at.
  Anchored to **score at anchor time** (NOT the old threshold — that left the
  bar ~5% pre-filled by the overshoot). Set at all 3 re-anchor sites + run
  reset; `meta.gd` saves/restores it (old saves fall back to `to - 900`).
- **hud.gd** `_draw_run_track`: 20 region-tinted cells (lit at the current
  wave), white needle + "LV n" tag, BOSS charge bar underneath (flashes while
  a boss is engaged), right cap = NG+ door (pulsing gold "ASCEND READY" /
  "NG+n" / "NG+n MAX").
- Tests: `tests/_test_b13.gd` **25/25** exit 0 (cycle math, charge clamps,
  region_color wiring, anchor semantics, HUD hook, save key).
- Visual: `tests/_cap_b13.gd` → `_cap_b13_midrun.png` / `_cap_b13_ascend.png`.
- **Sweep: 38 suites green** (37 under `-s` + driver via scene runner), 2026-12-13.

Ghost replay stays parked (needs deterministic sim — document plan, don't
half-build).

### B14 — new enemy families (halo + stella): DONE (2026-12-13)
Two new families, each with one signature mechanic. Pool is now 16 archetypes.
**Halo** (`halo.gd`, kind `"halo"`, L3+, weight 8) — gold torus (96px, largest
ordinary enemy) built from the existing `_torus_data` rig, tumbles on two axes.
The hole is GENUINE empty space: pure `Game.halo_zone(dist, hole_r, tube)` →
`"safe"/"hit"/"outside"` routes BOTH `check_col` and `check_hit` — the player
can slip through the middle unharmed and shots fly through it; only the ring
band hurts / takes damage. Drops `shield`; shard_base 3; hp 4 + lvl/2.
**Stella** (`stella.gd`, kind `"stella"`, L4+, weight 6) — true small stellated
dodecahedron, geometry SHARED with the fx3d stellated primitive
(`Fx3d._stellated_data`, winding corrected against core face normals). Spike
cycle via pure `Game.stella_spiked(frame)` (240f period, 40% spiked): soft =
vulnerable, small hull; spiked = thorns shatter bullets (`check_hit` false +
flash), contact radius 28→40, hull ×1.16 + hot red. Fires a slow 6-way radial
thorn ring (`radial_burst()`, fixed 4.4 speed — deliberately multiplier-free so
the pattern stays a readable dodge puzzle at NG+). Drops `stamina`; shard_base 4.
Wiring: pure helpers appended to `game_constants.gd`; mesh cases +
palette-seam tints (`Palette.hsv("halo"/"stella", …)`) in `world3d.gd`; pool
entries, `_spawn_of` branches, target-taking update dispatch in `main.gd`.
Both ride the B6 elite roll (armored/champion tint + double essence) for free.
Tests: `tests/_test_b14.gd` 44/44 exit 0 (zone boundaries, duty-cycle purity,
hole-passage both paths, thorn invuln, hexagram burst via stub game, mesh
hole/winding/cache, pool gating, live `_spawn_of` + proxy registration).
Visual: `tests/_cap_b14.gd` → `_cap_b14_soft.png` / `_cap_b14_spiked.png`.
**Sweep:** all 38 suites green — 37 under `-s` (exit 0, zero FAILs) +
`_test_driver` via its scene runner (T1–T6 ok). Full green 2026-12-13.
**Harness gotchas (2):** (1) new `class_name` scripts need one
`--headless --import` rescan before `-s` runs resolve them; (2)
`_test_driver.gd` is NOT a `-s` test — run
`res://tests/_driver_run.tscn` or it hangs forever under `-s`.

### B6 — NG+ / endless scaling: DONE (2026-12-13, commits 1489d3e + a7393bf)
**Part 1 — endless elites** (1489d3e): from L20 ordinary spawns roll ARMORED
(2x hp, ember tint) or CHAMPION (1.3x hp, +25% speed, gold tint); chance
10%+2%/lvl cap 50% (`elite_chance/roll/tint` pure helpers in game_constants,
`elite_force` test hook); both pay double essence via `shard_base` x2.
Mechanical `elite_kind`/`elite_speed` vars on all 14 archetypes (default 1.0 =
no behavior change); tint bakes at the `world3d._ent_mat` chokepoint (one line,
rides the B9 palette seam); gold ring + once-per-run toast from main; roll
happens BEFORE `add_world` so tint is right at proxy registration.
**Deferred (documented in code):** armored hitbox growth — `hit_radius()` is a
hardcoded per-archetype method, not a field; tint + hp carry elite identity.

**Part 2 — ascension / NG+** (a7393bf):
- `game_constants.gd`: `ng_plus` var + `ng_mult(ng, key)` PURE (enemy_hp
  +35%/lvl, essence +20%/lvl, spawn_rate -6%/lvl floor 0.6 — NOTE spawn_rate
  multiplies the spawn INTERVAL, lower = denser), `can_ascend(level)`,
  NG_MAX 9, NG_FROM_LEVEL 20; folded into `total_mult` (single seam, zero
  call-site churn). Unknown keys = 1.0: lives/continues/speed never bend.
- `meta.gd`: `ng_plus` rides the save — **SAVE_VER 1 → 2** (migration is the
  generic tagging loop; missing field defaults 0 in `_apply`, junk keeps ours,
  over-cap clamps). `ascend(game)` guards on META's own ng_plus (NOT
  Game.can_ascend — Game.ng_plus is only the mirrored copy; caught by test).
  `new_game()` wipes it. Resets continues_bought/active_slot/autosave_lane.
- `main.gd`: `Game.ng_plus = Meta.ng_plus` in start_game (mirrors onto the
  multiplier path; _apply→start_game covers the load path too). Pause menu
  gains "ascend" after "new_game": denial toasts fire on FIRST press (cap /
  below floor), legal ascends take the two-press confirm, then
  `Meta.ascend(self)` + level_up + gold toast + `start_game()`.
- `hud.gd`: ASCEND row label; pause status line wears `NG+n` when > 0.
- Tests: `tests/_test_ng.gd` — 37 checks green. `_test_save_ver.gd` had two
  hardcoded migration targets (1) → now `SV` (schema bump fallout, expected).
- Sweep after part 2: save_ver/b6/highscore/economy/continue/controls/
  settings/mods/stamina/combo/palette/pacing/weapons/b11/slam all exit 0.

**Pre-existing flake (NOT a B6 regression):** `_test_shield` "chaser destroyed
by deflect" fails ~30% on clean HEAD (bisected 2/4 at 63b633d before B6 edits).
Likely the frame-window timing quirk documented in the test — worth a look
when something touches _test_shield.

**Harness note:** under `-s` runs, vars fetched via `root.get_node("Game")`
are VARIANTS — `var x := g.some_string` fails to infer; annotate explicitly.

### B11 — shield depth: DONE (2026-12-13, commits 91263bd + next)
**Part 1 — overshield + last stand** (91263bd):
- `player.gd`: `overshield` (max 2, `shield_absorb()` eats it BEFORE pips,
  decays 1 pt / 6 s via `overshield_decay` frame counter), `try_laststand()`
  (once per wave: 1 pip + 90 i-frames, gated on the LAST STAND mod).
- `game_constants.gd`: LAST STAND mod, unlock 14 (mod tables now 13 entries —
  `_test_mods` counts updated 12→13).
- `main.gd`: both lethal-hit sites route shield_absorb → try_laststand →
  `_end_game`; shield/health pickups convert to overshield at full shield;
  overshield/laststand reset at the two wave-reset sites.
- `hud.gd`: overshield = white-blue hexes past the recharge bar.
- Test: `tests/_test_b11.gd` — 17 checks green.
- **Harness gotchas:** (1) autoload `Game` is NOT resolvable under `-s`
  SceneTree runs — preload the constants script / instantiate directly.
  (2) `main.player` is nil until `start_game()` — standalone
  `load("res://player.gd").new()` + `root.add_child` for unit checks.

**Part 2 — shield slam** (ties shield to offense, T14 spec):
- `main.gd`: `SLAM_STAMINA_COST 35 / SLAM_BOLTS 10 / SLAM_BOLT_DMG 6`.
  `try_shield_slam()`: needs `state=="game"` + FULL AEGIS + stamina ≥ cost;
  deducts stamina, FX (ring/sparks/shake/light, charge_shot+boom), spawns a
  10-bolt radial ring via `add_bullet(pos, ang, "normal", 6)` — the bolt
  path means kills/drops/combo/Rec.note_kill come free. Trigger: the
  fixed-step update polls `Controls.released("shield")` next to the
  deflector-drain block (poll-based edge; sub-frame taps are lost like
  every other polled edge).
- `hud.gd`: pulsing "SLAM" armed-light by the AEGIS hexes — cyan when
  shield full + stamina affordable, dim grey otherwise. **Gotcha: hud.gd's
  game ref is `game`, NOT `main`** (cost one debug cycle — the first edit
  wrote `main.SLAM_STAMINA_COST`).
- Test: `tests/_test_slam.gd` — 12 checks green (both gates, release-edge
  trigger, stamina deduction, ring size, bolt dmg, real chaser kill).
- **Test-timing note (inherited from _test_shield):** process_frame runs
  BEFORE Controls re-snapshots input, so injected press/release polls 1–2
  frames late — size windows for that (`_test_slam` uses a dynamic
  pass-by-deadline pattern).
- Regressions after part 2: shield/b11/controls/settings/mods/stamina/
  combo/highscore/palette/pacing/weapons all exit 0.

### B9 — colorblind palettes: DONE (2026-12-13)
- `palette.gd` (NEW, `class_name Palette`): `Palette.mode` (0/1/2) +
  `Palette.hsv(family, h, s, v)` static remap. Hue-only — s/v/luminance
  untouched (hit-desat readability, G3.2). Preset hues tuned by greedy
  search under Viénot 1999 CVD simulation (min pairwise distance across
  semantically-distinct families: deuter 0.152→0.345, tritan 0.178→0.403).
- `world3d.gd::_ent_mat` is the ONE chokepoint (3-D albedo bake): all 11
  family hues now route through `Palette.hsv("<kind>", …)`. Untouched by
  design: dart (cycles), ship (player cyan anchor), boss_* (boss_col),
  bullet/drop, merkaba. Materials bake at spawn → preset changes land on
  next wave's spawns; live enemies keep old tint (acceptable, documented).
- Settings: `"palette"` inserted in SETTINGS_OPTS after "fullscreen";
  `set_palette_idx` var; `settings_value` shows DEFAULT/RED-GREEN/BLUE-YELLOW;
  `_settings_cycle` wraps + persists; `_load/_save_settings` round-trip the
  `"palette"` key. HUD row 7 "COLOR PALETTE"; row_h drops 44→40 for >10 rows
  so the footer stays on-screen at 720px; "DEFAULT" renders dim-grey not amber.
- Test: `tests/_test_palette.gd` — 20 checks ALL PASS (identity, overrides,
  Viénot sim separation ≥0.28 per mode, overlay cycle + JSON persistence).
  Regressions: settings/audio/sfxvar/shield all exit 0.
- **Gotchas (new):** (1) brand-new `class_name` files need a one-time
  `--headless --editor --quit` rescan before `-s` test runs see them
  (global_script_class_cache.cfg is stale otherwise). (2) Godot 4 `Color`
  has NO `.hue` and NO `distance_to` — compare Colors directly / do manual
  RGB euclidean.

### B10 — SFX variation pools: DONE (commit 10ca9ba)
- `sfx.gd`: every synth takes optional `p: float = 1.0` pitch multiplier;
  new `Sfx.variant(name, p)` dispatcher (boom/break/pickup/crash/shoot/
  essence; noise synths re-seed per render, so repeated calls differ).
- `main.gd`: `SFX_VARIANTS` {boom:3, break:3, pickup:3, crash:2} baked at
  setup into `sfx_pool` (name -> Array[AudioStreamPlayer]; entry [0] is always
  the base `sfx[n]` player — `_test_audio`'s "sfx dict == 15" contract holds).
  `SFX_JITTER` = per-play pitch jitter (±0.02..0.08) in `play_sound`; default
  arg changed 1.0 → 0.0 where 0.0 means "jitter me", explicit pitches pass
  through untouched (combo chain pitch preserved). `denied` deliberately
  jitter-free (consistent UI feedback).
- Test: `tests/_test_sfxvar.gd` green. Regressions: _test_audio, _test_combo.

### B5 — stamina rebalance: DONE (commit ebe9f4c)
- Old: regen +0.6/f ran in the same tick as drain 1.05/f → net −0.45/f,
  "sprint nearly free" (v7 T9). Now (player.gd):
  - `stamina_drain(speed)` = base (afterburner 0.7 else 1.05; runner ×1.5)
    × (0.5 + 0.5·min((s/16)², 2.25)) → 0.5×..1.625× base, capped. Ref 16 px/
    step ≈ boost terminal velocity.
  - Regen gated: `stamina_idle >= STAMINA_REGEN_DELAY` (30 frames = 0.5 s
    breather). `boosted` flag set in the movement branch; counter resets/pins
    at 0 on boosted frames, climbs otherwise.
- Test: `tests/_test_stamina.gd` green. Regressions: chrono/pacing/mods.
- **Harness gotchas (new, cost real time):** (1) `player.loadout` is an ARRAY
  of mod-id strings — `loadout.append("runner")` / `.erase(...)`, never
  dict-index. (2) With main.tscn loaded, `Input.parse_input_event` key state
  lands ONE FRAME LATE — inject at f(n), assert at f(n+1); a release in the
  same frame as an update still drains. (3) float32 pitch round-trips
  (1.234 → 1.2339999…) — compare with tolerance, not str().

### NEXT: B9 — colorblind palettes (scoping done)
- Enemy colors are NOT centralized: each of ~20 enemy scripts hardcodes
  `Color(...)` in its _draw; merkaba_mine lerps dynamically. Plan: a small
  static `Palette` seam (presets: default / deuteranopia / tritanopia) applied
  at the semantic danger-color sites + a settings-persisted `palette` option
  in the SETTINGS overlay (SETTINGS_OPTS in main.gd). Keep luminance
  separation (warm-vs-cool already good).

## BOSS ENTRANCE TWEAKS — DUO LANES + SMOOTH FIELD CLEAR: DONE (2026-12-13)
- **Duo separation** (main.gd boss-trigger block): when `boss2` is made, its
  `entry_y_frac`/`anchor_frac` are set to `boss.entry_y_frac ± 0.22` (side
  alternates per duo fight via `duo_count % 2`), clamped [0.16, 0.84], and
  `enter_x_off += 90` so the pair trails in staggered. MUST be set before
  `add_world(boss2)` — `BossBase._ready` reads `entry_y_frac` for the spawn pos.
  Most bosses anchored at 0.5 → duos used to enter dead-on top of each other.
- **Smooth field clear**: boss trigger no longer `queue_free()`s the field
  instantly. Enemies are moved to a new `dispersing` array (declared beside
  `enemies`) as `{e, vx: 5-9, vy: -3..-1}` dicts; a per-frame loop in step_game
  (just before the Bullets section) glides them off the right edge while
  `modulate.a` fades (−0.045/frame ≈ 22 frames), frees at α≤0 or
  `position.x > WIDTH+140`. WaveWall special case: move `e.x` (face), not
  position. Because they leave `enemies` immediately, nothing targets or
  collides with them mid-transition (player-safe, verified by probe).
  Continue/respawn clear-list also drains `dispersing`.
- **Test**: `tests/_probe_boss_entry.gd` — 15 checks ALL PASS (duo spawn,
  lane offset ≥0.20, anchor follows entry, spawn Y/X separation, glide+fade,
  dispersal completes, wall retreats, ambush-on-player takes no damage).
  Regressions: archetypes/behaviors/fuel/b1b3/music_heat/settings ALL PASS.
  Captures: `tests/out/cap_boss_entry_{early,late,cleared}.png` (windowed run
  — headless has no viewport texture; gotcha re-confirmed).

## BUGFIX — WaveWall corner ping: DONE (2026-12-13)
- Symptom (user-reported): bullets "hit nothing" and pinged at the TOP-LEFT
  corner of the field. Root cause: WaveWall is a Node2D that stays at the
  origin — its face rides `var x`. The deflect path (main.gd ~3303) was
  already fixed for exactly this, but the BULLET loop still used `e.position`
  (= (0,0)) for `register_kill` (kill ring at the corner) and the pierce/charge
  branch ring. Fast bullets also die ~26px in front of the visible seam
  (`absf(b.x - x) < 26` band), so impacts read as "nowhere".
- Fix (main.gd bullet loop): `fx_at := Vector2(e.x, hp_at.y) if e is WaveWall
  else e.position` feeds register_kill, the cell-shatter sparks/ring/shards,
  and the pierce ring. Regular enemies unaffected (fx_at == e.position).
- Test: `tests/_probe_wall_fx.gd` — 6/6 ALL PASS (cell shatters, bullet
  consumed, wall survives+sweeps, ZERO particles at the corner, fx at the
  seam). Regression sweep green: archetypes 53, behaviors, fuel, b1b3,
  music_heat. (`_test_driver.gd` is a helper lib, not standalone.)
- GOTCHA (again): `var v := w.x` on an untyped `w = load(...).new()` is a
  PARSE ERROR — no type to infer from. Use `=` in probe/test code.

## B1 + B3 — POWERUP TIERS + ARCHETYPES 8–10: DONE (2026-12-13)
- **B1 tiers**: `powerup.gd` gained `tier` (0–3), `TIER_MULT [1,2,3,5]`,
  `TIER_NAME`/`TIER_COL`, `mult()` with clamping, tier-tinted 3-D proxy color,
  and a pulsing tier ring + glow in `_draw` (both render paths). main.gd:
  `_roll_tier(epic_pct)` (baseline 8% rare / 22% uncommon, epic caller-supplied),
  `_spawn_drop(type, pos, tier)` rolled at all four spawn sites (signature drops,
  resource drops w/ 4% epic, elite bosses 10%, main boss guaranteed epic at
  harvest rank ≥3 else 35%). Collection grants scale ×2/×3/×5 with per-type caps
  (invincible ≤1500f, speed ≤1200f, phase banked ×m), stamina tiers add chrono
  top-up, tier toast on pickup.
- **B3 archetypes** (5 new scripts, all `class_name` at res:// root):
  `orbiter.gd` (spiral-in orbit L3+, w 2.0, drops speed), `sniper.gd`
  (telegraph line + aimed shots, L4+, w 1.5, drops energy), `splitter.gd`
  (drifter, L5+, w 1.0, drops shield; bursts into 3 `splinter.gd` homing
  1-HP fragments via main.gd death branch), `decoy.gd` (L4+, w 1.5, emits up to
  3 fake essence shards, 6s life, collecting one pops it for zero essence).
  Wired into `ambient_pool()` gates, `_spawn_of`, targeted `update()` dispatch,
  fake-shard collection branch, and `world3d.gd` (meshes octa/tetra_down/ico/tetra
  + magenta/red/amber family colors). NOTE: splinter is split-only — it has no
  `_spawn_of` case by design.
- Test: `tests/_test_b1b3.gd` — 81 checks ALL PASS (tier table/clamps, roll
  distribution vs bounds, spawn+grant through step_game with caps, pool gates
  L2–L5 with exact weights (bg nulled to strip bias), _spawn_of wiring, full
  orbiter/sniper/splitter/splinter/decoy state machines incl. orphan-fire and
  burnout paths, fake-shard no-pay collection, 3-D mesh proxies). Regressions:
  archetypes ALL PASS, behaviors ALL PASS, pacing PASS, p5_drops_sim PASS.
- **Gotchas**: (1) new `class_name` scripts need an editor rescan
  (`--headless --editor --quit`) before `-s` harnesses see them — stale
  `.godot/global_script_class_cache.cfg` = "Identifier not declared" cascade
  in main.gd. (2) `var x := SOME_ARRAY[idx]` / `:= dynamic_call()` hard-fails
  parse (Variant inference) — annotate `: Color` / drop the `:`. Same family as
  the B2 gotcha. (3) headless `-s` tests that error before `quit()` hang
  forever — always run under `timeout`. (4) `str(Vector2)` is `(600.0, 300.0)`
  — float formatting in expected strings.

## B2 + M1 — VOLUME SLIDERS + ADAPTIVE MUSIC INTENSITY: DONE (2026-12-13)
- **B2**: `vol_master/vol_music/vol_sfx` (0–100, default 100) persisted in
  settings.json. `_vol_db()` quadratic taper (100→0 dB, 0→−60 floor);
  `_apply_volumes()` pushes trim+slider to Master/Sfx/Music buses; ducking now
  rides `music_bus_db()` so a slider move mid-duck is never clobbered.
  SETTINGS overlay gained MUSIC/SFX/MASTER VOLUME rows (+10 per press, wraps
  to mute, green=100% / grey=0% / amber=partial); row_h packs 72→44 once there
  are 10 rows or the footer falls off the 720px screen. Subtitle now reads
  "graphics + audio options".
- **M1 heat layer**: `tools/gen_music_heat.py` renders `movement_{1,2,3}_heat.wav`
  (same BPM/chords/loop contract as the bases — verified sample-exact loop
  lengths, so crossfades are beat-clean). Region 0 (handmade `music.wav`)
  has NO heat stem by design → intensity off there. Runtime: `heat_player`
  (Music bus, −60 silent) + `heat_tracks` parallel to music_tracks; danger =
  foes/14 × 0.55 + lost-shield × 0.45; Schmitt trigger (enter ≥0.55, hold
  until ≤0.30, HEAT_RAMP 1.6 s); stem phase-locked to the base via
  `get_playback_position()`; off during boss music / music-mute / non-game.
- Test: `tests/_test_music_heat.gd` — 38 checks ALL PASS (taper math, bus
  writes incl. float32-safe compare, duck-on-slider, persistence round-trip,
  danger math, Schmitt hysteresis, stem table shape). `tests/_probe_heat.gd`
  (windowed probe) verified the live ramp: calm −60 dB → load full at −11 dB
  → cleared back to silence, stem swap follows movement.
- Sweep green: settings 25 / audio 34 / archetypes 53 / pacing 14 / behaviors
  17 / weapons 18, zero FAIL (logs tests/out/sweep_b2m1_*.txt). Capture:
  tests/out/cap_b2m1_settings.png.
- **Gotchas**: (1) `var x := SETTINGS_OPTS[i]` / dict-of-vars inference hard
  fails main.gd parse — annotate `: String` / `: int` explicitly in a `-s`
  harness the same way. (2) `region_for_wave(level)` returns 0 at low levels →
  no heat stem; probes must jump `level` up (level 13 → movement 3). (3) bus dB
  round-trips as float32 — compare with `is_equal_approx`, never str().

## L1 — REGIONAL IDENTITY PASS (the level-design polish): DONE (2026-12-13, 3f8adc8)
- Scope decision: regions were purely cosmetic (photos/palette/music). L1 makes
  each region shape the encounter mix, mildly — `REGION_BIAS` in background.gd,
  0.7–1.45x multipliers on the ambient pool only (EAGLE DEPTHS heavies, ORION
  GATE static defense, WHIRLPOOL fast kinds, TRIFID aggression, ...). Locked
  kinds are no-ops, so unlock pacing/difficulty are untouched.
- main.gd: `spawn_enemy()` split into pure `ambient_pool()` (level gates +
  bias application) + the roll; region-change banner now carries the tag
  ("ENTERING THE EAGLE DEPTHS - HEAVIES PROWL").
- **Bugfix found en route**: the duo (boss2) kill path did `level += 1` with
  NO region sync — bg/music/world3d went stale when the second boss crossed a
  region boundary. Region sync extracted to `_sync_region() -> bool`, now used
  by both the primary and duo boss paths (primary keeps its banner side effects).
- Test: `tests/_test_regions.gd` 15/15 (bias math, lock gating, sync helper,
  region formula). Sweep green: archetypes / pacing / behaviors / boss_tune /
  nebulae / save_ver.
- **Gotcha**: in a `-s` SceneTree harness `main.bg` is Nil inside `_initialize`
  — `_ready` lands on the first frame, so defer with
  `process_frame.connect(_run, CONNECT_ONE_SHOT)` (as _test_archetypes does).
- HUD note: the "WAVE n: REGION" label reads live `bg.region_name()`, not
  `region_for_wave(level)` — harnesses that force `level` without syncing bg
  show a mismatched pair; that is a harness artifact, not a game bug.
- NEXT: roadmap after B8 — remaining M-item is **M1 adaptive music intensity**
  (layered stems, crossfade on enemy count + HP + boss presence; needs the B2
  volume work first-ish per ROADMAP).

## B4 — SET-PIECE VOCABULARY: DONE (2026-12-13)
- **PINCER** (main.gd `_setpiece_script`, L2+): a VERTICAL squeeze — twin 5-chaser
  streams (upper/lower bands, staggered) enter from the right edge (the only side
  enemies spawn on) and converge on the mid lane while a striker holds the seam
  and dart/skitter runners thread between; from L4 a bulwark seals the middle.
- **CLOCKWORK** (L4+, pool-gated behind the bulwark/golem unlocks): a 6-mine
  ring unfolds around the arena core (280×210 px ellipse), counter-phase dart
  volleys tick across the field, bulwark leads the final march, golem closes.
- **Pool gating**: new `_setpiece_pool()` — clockwork stays out of the roll
  below level 4; `last_setpiece` still prevents back-to-back repeats.
- New banners: PINCER "TWO FLANKS FALL - THREAD THE SEAM", CLOCKWORK
  "BREAK THE RING - RIDE THE TICKS".
- **Harness**: `tests/_test_archetypes.gd` pincer()/clockwork() sections —
  gating, stream/mine geometry, full spawn counts, no-bulwark-below-L4.
- **Gotchas**: (1) explicit spawn x/y only applies when BOTH are ≥0 — a -1
  x falls back to the enemy's own `_ready` edge randomization, which OVERWRITES
  any earlier placement; give chasers/mines explicit right-edge coords.
  (2) Snapshot probes must wait past the LAST spawn frame of a set piece
  (pincer bands at frame 75; clockwork ring at frame 50 — mines tick i*8).

## B4b — director polish (essence rain / duel / tempo): DONE (2026-12-13)
- **ESSENCE RAIN** (L2+): alternating chaser/dart/skitter waves from the right,
  spinner holds mid, nova finale. `_setpiece_spawn` doubles `shard_base` for
  every enemy spawned while this piece is active — kills genuinely pay double.
- **DUEL** (L3+): one elite challenger enters alone at mid-field (frame 30),
  three dart runners + spinner close the piece. Banner "ONE TRUE CHALLENGER —
  READ AND PUNISH".
- **Tempo**: post-setpiece cooldown now shrinks 60 steps per level past L2
  (floor 780 ≈ 13 s). L2 behavior unchanged (18–28 s) so the old gauntlet
  timings stay valid.
- **Harness**: `_test_archetypes.gd` essence_rain()/duel() sections (pool
  gating, doubled-shard proof at shard_base==4, solo-challenger placement,
  full spawn counts). Fixed a latent flake: `force_setpiece` re-roll guard
  12 → 60 (12 missed ~11% of rolls with a 7-piece pool; clockwork timed out).
  Result: ALL PASS, 55 checks incl. the previously-skipped clockwork ones.
- **Sweep**: `_test_pacing`/`_test_behaviors`/`_test_weapons` all green
  (tests/out/sweep_b4b_*.txt).
- **Captures verified**: tests/_cap_b4b.gd (windowed) → cap_b4b_duel.png
  (banner + solo challenger, W4) and cap_b4b_rain.png (gold banner + two
  gold-rimmed chasers raining from the right, W4). The exit-time "4 ObjectDB
  leaked" warning is the documented pre-existing harness flake.

## F4+F5 — playtest-feedback batch: DONE (2026-12-13)
- **F4 phantom volley** (phase shift is now offensive): while phase burns,
  the violet duplicates fire at the nearest enemy every `PHANTOM_FIRE_EVERY`
  (42 ticks ≈ 0.7 s) with fixed `PHANTOM_DMG := 1`. `add_bullet` gained a
  `dmg_override` param so phantom shots are loadout-independent. controls.gd
  phase blurb updated to "absorb fire AND shoot". Harness: `tests/_cap_f4.gd`.
- **F5 measured floor seating** (`world3d.gd`): the hand-tuned per-kind lifts
  failed because raw tetra/hexa meshes are NOT centre-symmetric. New `_seat_cache`
  lifts each kind's proxy by its mesh-AABB lowest point; cages ride **1.12×**
  larger than the solid so the wireframe reads as a hull around the craft
  (fixes "clipping into floor" + "missing wireframe geometry" playtest notes).
- **Aegis bubble rework** (same batch): smooth-normed ICO instead of the shared
  faceted solids, and its OWN glass `StandardMaterial3D` (per-pixel, roughness
  0.18, metallic 0.55, emission, CULL_DISABLED) instead of `_sigil_mat()` —
  unshaded flat colour at F4's alpha read as a solid blob / broken geometry.
- **essence_shard.gd**: pickup shrunk 66→48 reg px ("too big" playtest note).
- **Verification**: full sweep → `tests/out/sweep_f45/` — all green except the
  documented pre-existing `_test_shield` "chaser destroyed by deflect" flake
  (fails on clean HEAD too; sim-side, untouched by this visual-only batch).
  Captures visually verified: seating on floor, hull readability, phantoms
  firing mid-phase. Debug cruft purged (root `*_crop.png`, `tests/_dbg_bub*.gd`,
  `tests/_cap_dbg*.gd`); `_cap_f4.gd`/`_cap_f5.gd` kept (repo tracks harnesses).
- **Gotcha**: the `_cap_f4/_cap_f5` harnesses log a benign `_spawn_of` nil-
  assignment error (main.gd:2398) during setup — captures still render (≥160KB
  PNGs). Not worth chasing unless a real harness grows from them.

## B7 — SAVE SCHEMA VERSIONING: DONE (2026-12-12)
- **meta.gd**: `const SAVE_VER := 1`; every write stamps `"ver": SAVE_VER` in
  `_capture`. `_ver_of()` reads missing/garbage ver as 0 (pre-B7 saves).
  `_migrate()` is the version→current chain (pure dict transforms; v0→v1 just
  tags — `_apply` already restores leniently). `_usable()` is the shared load
  gate: returns {} and sets `last_load_error` when a save is from a NEWER game
  (friendly line the menu toasts) — never half-loads. `can_overwrite_autosave()`
  refuses to clobber a too-new lane. `load_slot`/`load_autosave` gate + report
  "SAVE FILE IS CORRUPTED" for corrupt-but-present files (missing stays silent).
  `_summarize()` carries `ver` + `too_new` for the menu.
- **main.gd**: slot-load denial now toasts `Meta.last_load_error` instead of a
  bare denied beep.
- **Tests**: `tests/_test_save_ver.gd` (stamp, legacy migration, too-new
  refusal incl. no-half-load + disk-untouched, score-guard protection, corrupt/
  missing messaging, summary flags) — exit 0.

### Test-harness gotchas (2026-12-12)
- `_test_highscore.gd` backup/delete was a silent no-op: guards used bare names
  (`FileAccess.file_exists("save_1.save")`) which do NOT resolve against
  `user://` → always false → nothing ever deleted/backed up. It only passed on
  a clean `user://`. Fixed: guard via the `DirAccess` itself. Keep every test
  doing exact-state restore (drop what it created, put back only real backups).
- **Pre-existing flake**: `_test_shield` "chaser destroyed by deflect" fails
  ~40% of runs on clean HEAD too (bisected via stash — NOT the B7 changes).
  `try_deflect` only spends a pip; chaser death must ride another path.
  Natural next investigation for suite determinism.
- Charge-shot FX "motes not converging" was a misdiagnosis (R6.5): convergence
  target is the charge orb 26px ahead of the hull, and the headless harness
  ticks ~0.41×/frame so two-frame probes look frozen. Frame-trace before
  believing a particle system is broken.

## R6.5 — CHARGE-SHOT FX: DONE (63f4107)
- Converge motes on the charge nose, directional muzzle sparks (`Particle.aim_dir`),
  charge hum, capture harness `tests/_cap27_chargefx.gd`.

## R6 — PHANTOM PHASE SHIFT: DONE (2026-12-12)
- **Mechanic** (player.gd): Q (controls.DEFAULTS promoted to `const`, remapped in
  controls.gd) burns a phase charge for PHASE_DUR=240f of intangibility; enemies
  pass through; two violet Sierpinski duplicates flank the ship via
  `phantom_positions()` (±39px perpendicular, facing-relative). Charges bank from
  "phase" powerup drops (powerup.gd + main.gd `_spawn_drop("phase", …)` rare drop,
  violet torus mesh + "P" glyph in world3d solid cache). HUD: PHASE pips ◆◆◇ +
  drain bar (hud.gd) + toast.
- **3-D phantom rig** (world3d.gd `_build_phantom_rig`/`_update_phantom_rig`):
  floor mode samples bg3d_vp so the 2-D sierp draw never renders in 3-D (same
  orphaned-layer story as the shield — see 3ff1fa4). Two free-standing rig roots
  (absolute flank offsets, NOT proxy children), faceted ship mesh, unshaded
  violet mats, alpha = same fade/flicker envelope as the 2-D draw, flank
  offsets spread 1.4× (1× clustered on the hull — cap26 A/B).
- **Leak fix**: `_free_player_rigs()` queue-frees shield+phantom roots on
  unregister/invalid-entity (they hang off the world node; dict erase alone
  stranded frozen rigs). NOTE: intermittent "4 ObjectDB leaked at exit" in
  -s capture scripts reproduces on clean HEAD too — pre-existing harness flake.
- **Harnesses**: tests/chk_phase_scene.gd/.tscn (scene boot — `-s` mode has no
  autoloads; PASS, with early-abort net), tests/_cap25_*.gd capture A/Bs.
  cap26 confirms violet duplicates flanking the hull on the floor.

## RESUME HERE (next session)
1. **Status**: R6 follow-ups all ✓ (shield 3ff1fa4, R6.5 charge FX, B7 save
   versioning, B8 stats+achievements fa420ac) · F4/F5 playtest batch ✓ (594d56b)
   · B4 set-piece vocabulary ✓ (pincer + clockwork) · B4b director polish ✓
   (essence rain + duel + tempo, this commit). Ghost REPLAY stays parked per
   §B8 next-up (needs deterministic sim, B9 territory).
   → NEXT UP: ~~level-design polish pass~~ DONE as **L1 regional identity**
   (3f8adc8). ~~M1 adaptive music~~ DONE with **B2 volume sliders** (this
   commit — top of this file).
1. **P8 is DONE** (see §P8 below) — the whole P-phase table is complete.
2. **R8 is ALREADY SHIPPED** (b157fbe, 2026-12-10): boss_base.gd + 5 new bosses wired
   end-to-end. The "R8 boss data rows" note in ROADMAP/SESSION was a stale pointer from a
   pre-b157fbe handoff — verified 2026-12-12: 8 boss scripts on disk, 8 BOSS_WEAPONS ids,
   FUEL_ROWS + fire-match arms in main.gd, `tests/_test_r8_bosses.gd` exit=0 ALL OK.
3. Real next candidates (pick with the user):
   - ~~**M1 adaptive music** + **B2 volume sliders**~~ DONE (this commit).
   - **Backlog B-items**: B1 powerup tiers/rarity, B3 archetypes 8–10 (B4 set-pieces done)
   - **Parked ideas** (below): level-completion transition + sigil drop types — the sigil
     one now has 8 boss weapons to attach to.
   - **D2**: live playtest sign-off on shield/chrono numbers.

### S10 — transitions + sigil drops: DONE (2026-12-13, commit 54ade28)
Both parked ideas below shipped as one family (the roadmap said they pair).
- **Sigil drops**: fuel cells were generic tinted octas; each weapon's cell
  now builds its SIGIL_MOTIFS glyph — flower (motif petals) fused with the
  motif's beaded rings, tilts baked in by new pure `_merge_data(a, b, xf)`
  in world3d.gd, scaled by `FUEL_SIGIL_SCALE` (0.55). `_solid_mesh` keys
  "fuel" by wid (same trick as drop types); unknown wid → G3.7b twin-ring
  fallback. Helix motif (prism_spiral) merges the spiral-bead string.
- **Transition**: the XP level-up is the smallest "level complete" beat, so
  it borrows the S9 dissolve-to-sigil language at pickup scale — decision was
  HOOK (not a new state): `player.level_up()` → `main.on_level_up(lvl)`
  (presentation-only, never touches sim/pause) → level-up sfx +
  `world3d.levelup_bloom` + `hud.level_pulse()`. `sigil_bloom` gained
  `scl`/`dur` params; ceremonies carry them (default 1.0 / CER_DUR).
  HUD pulse = 3 staggered expanding rings in ship hue + 6 spinning gold
  spokes, 0.9 s, drawn under the panels, anchored at `player.position`
  (HUD coords == arena coords; the HUD stretches over the 1:1 world render).
- **Tests**: `tests/_test_s10.gd` 18/18 — merge purity (counts/offset/xf),
  all 8 motif meshes + fallback, nova≠hydra vertex counts, per-wid cache +
  hit reuse, bloom scl/dur storage + early retire, level-up wiring, bare-
  player no-op. Sweep incl. sigil_motifs + r8_bosses: 18 suites, all exit 0.
- Gotchas hit (same family as before): `Dictionary.get` takes ONE arg —
  `n.get("wid", "")` on a Node is a parse error; guard with `"wid" in n`.
  SceneTree `process_frame` passes ZERO args in 4.7 — `func _on_frame()`.

## NEW IDEA — parked 2026-12-12 (user request) — SHIPPED as S10 (above)
- **Transition layer effects per level completion**: a distinct visual/audio
  transition when a level/wave completes (e.g. iris wipe, dissolve-to-sigil,
  or geometry unfold). Scope TBD — decide whether it hooks the existing
  wave-complete flow in main.gd or becomes its own transition state/mode.
- Related parked idea (a5f230d): sigil types tied to boss weapon drops —
  natural fit if the completion transition is sigil-themed.

## P8 — DONE (2026-12-12): 3-D performance pass
- **Audit findings**: particle pools (PM_DISC_MAX 2048 / PM_RING_MAX 160) and
  flash lights already pooled; stars are built ONCE (STAR_N=160 x 5 palettes,
  now named `Stars%d` for testability). The one real cost: every
  `register_entity` rebuilt a solid ArrayMesh AND an edge-cage ArrayMesh from
  Fx3d vertex data — two builds + surface uploads per spawn.
- **Fix**: shared mesh cache in world3d.gd — `_solid_mesh()` (cache wrapper,
  keyed by kind; drops also key by drop type) over `_solid_mesh_build()`, and
  cage construction extracted into `_cage_mesh(kind, n)` with `_cage_cache`.
  Safe because per-entity look rides `material_override` + `mi.scale` (both
  per-MeshInstance); cage tint is a per-kind constant; the only per-entity
  material mutation (bulwark shield-ring flare) rides the UNcached
  `_edge_cage` path, one mesh+material per bulwark.
- **Numbers** (harness tests/_perf_p8.gd, round-robin 3-pass, RTX 3090,
  full output tests/out/perf_p8_meshcache.txt):
  - Spawn churn: **0.25 → 0.071 ms/spawn** (~3.5x; a 10-enemy wave was a
    ~2.5 ms one-time spike, now ~0.7 ms).
  - 720p stress (46 ents + ~1400-1850 parts): 7.41 ms avg (135 fps);
    1440p: 7.39 ms — resolution scaling flat.
  - Particles-off: 2.87 / 2.56 ms → particles are the only scaling wall
    (per-particle Node2D + GDScript loop is CPU-bound; GPU nearly idle).
    Data-oriented particle refactor NOT worth it at current counts (hundreds).
  - Realistic combat level (~700 parts): 4.77 / 4.10 ms = 200-250 fps.
  - Glow-off / stars-off: within noise of baseline — P6's rim glow and the
    starfield cost nothing measurable, even at 1440p.
- **Verification**: 8-test headless sweep (highscore, settings, mods, combo,
  behaviors, archetypes, pacing, weapons) all exit=0, zero FAIL lines
  (tests/out/sweep_p8/). Windowed captures _cap_p3_{dive,pulse,ring}.png
  re-taken — entities/cages render identically with shared meshes.
- **Harness caveats to remember**: `--headless` discards MultiMesh readbacks
  (old note, still true); replenish timing makes pass-0 ent counts lag
  (~46 target); ObjectDB leak warnings at exit are pre-existing harness noise.
- **Full-sweep note (2026-12-12)**: the 14-test sweep finishes in <1 min, no
  need for long waits. Two gotchas fixed/learned: `_test_fuel.gd` still
  asserted 3 boss weapons (pre-R8) — updated to 8, now exit=0;
  `_test_driver.gd` is NOT a `-s` test — run it via the scene runner
  `--headless --path . res://tests/_driver_run.tscn` (exit=0, T1-T6 ALL DONE).

## THIS SESSION'S STATE (2026-12-12, all committed, tree clean)
- P5 done (d67a92a): pickup sizes re-derived in SCREEN px, hover hierarchy.
- P6 done (4215b42): floor-cam juice pass — dash lean, hit-stop fov kick,
  kill-driven rim heat; tests/_test_p6_juice.gd 8/8 PASS.
- P7 decided (d9b08b6): 2-D path KEPT as escape hatch; G:\ backups untouched.
- Full headless suite last swept green after P4; P6 test green since.

## P7 — DECIDED (2026-12-12): 2-D path stays, as a deliberate escape hatch
- `p1_3d` toggle (main.gd:100) is KEPT, not deleted. Rationale: a future
  level design may genuinely be 2-D (or at least one 2-D level in the game),
  and the branch is tiny — only two touch points: bt_quad texture selection
  (main.gd:455, main.gd:1774) + world3d.mode_3d.
- Pre-3-D-conversion backups live in `G:\wave-game\` — leave that alone, it
  is the reference for resurrecting/augmenting the 2-D path later.
- If a 2-D level is ever scoped: run it as a per-level mode_3d=false instead
  of a global flag, and expect the bt_vp (background 2-D viewport) path to
  need re-testing — it hasn't been exercised since the P1 conversion.

## P6 — DONE (2026-12-12): floor-cam juice pass (committed 4215b42, test 8/8)
- Camera lean on dash (set_dash channel -> world3d), hit-stop fov kick that
  decays to rest, rim glow heat that rises on kills (boss-scale kills flare
  harder) and cools back. All channels are driven from main.gd into world3d
  each frame; main._process recomputes dash_t from player.is_boosting.
- Test: tests/_test_p6_juice.gd — 8/8 PASS. GOTCHA: main._process stomps
  dash_t every frame, so the test calls main.set_process(false) and drives
  w.set_dash() directly instead of the player flag.
- GOTCHA (debug rig): a -s script that parse-fails leaves an empty window
  open forever — that was the frozen "game" seen in a P5 screenshot, not a
  game bug. Check the console output of -s runs.

## P5 — DONE (2026-12-12): pickups/drops read at the floor cam
- Sizes (registered px): shard 16->66, fuel 14->38, powerup 26->30, with a
  hover hierarchy via the `lift` channel in entity_visual(): shard hugs the
  floor, fuel cells breathe just above it, powerups ride higher.
- **RULE RE-DERIVED IN SCREEN PX**: the old ">=24px" was registered px, but
  the chaser (68 reg) measures only ~41 screen px at the floor cam — the
  factor is ~0.61 screen/reg there. Measuring via _cap_p5_drops.gd (AABB
  corners through cam.unproject_position) all drops now span >=24 screen px.
  NEW RULE: check SCREEN px via the capture harness, not the reg number.
- The reg-px values are floor-cam specific (PLANE_DIST 2.0 / fov 62); they
  encode the 0.61 factor implicitly.
- Harness: tests/_cap_p5_drops.gd (windowed, spawns chaser ref + the three
  drops, prints reg vs screen spans, saves _cap_p5_drops.png) +
  tests/_test_p5_drops_sim.gd (headless: step/expire/proxy checks, all PASS).
- Gotcha confirmed: a `-s` harness that fails to PARSE leaves Godot sitting
  in an empty window forever (that was the user's "frozen game" screenshot).
  Statically referencing game classes with autoload deps from a SceneTree
  script breaks parsing; use load("res://...") at runtime instead.

## P4 STARTED (2026-12-12) — orientation flip + boss lift + test fix
User playtest feedback drove three fixes (all verified, all committed together):
1. **Screen-x was mirrored**: cam sits at -Z looking toward +Z, so world +X
   projects to screen LEFT while arena_to_world mapped arena +x -> world +x.
   A/D felt backwards and the minimap disagreed with the 3-D view. Fixed by
   flipping x in `arena_to_world` (mode_3d), `screen_to_arena`, and the spark
   streak direction `d3`. Diagnostic in tests/_cap_p4_boss.gd: arena right
   half now unprojects to screen right; round-trip err ~1e-4.
1b. **Ship nose was still mirrored** (user catch): entity_visual's aim basis
   `-facing-PI/2` assumed arena +x = world +X. Re-derived for the flipped
   floor: `Basis(Vector3.BACK, facing + PI/2)` puts the apex at screen right
   when facing right. All other entity_visual bases are spin-only, so only
   the player needed the change. Verified: tests/_cap_p4_nose.gd
   (apex screen-x 668 > hull 640).
1c. **Sigil flower was visually static** (user ask: rotate/slow-flip for a
   3-D read). Diagnosis: its only in-plane spin is invisible (7-fold
   symmetric pattern) and the tilt wobble (+-0.22 rad / ~1 min) was too slow.
   Fix in _update_sigils: flower plane now precesses about world Y at
   t*0.4 (~16 s/rev) atop a faster +-0.3 rad wobble. Verified:
   tests/_cap_flower.gd two-shot capture — flower normal moves 61 deg in
   3.2 s; shot A near face-on, shot B edge-on (_cap_p4_flower_a/b.png).
2. **Bosses sat too low**: shared FLOOR_LIFT 0.10 vs boss mesh half-extent
   0.72-0.96 world units (px 144-192, diameter-2 meshes) left them ~90%
   buried. Fix in the sync loop: boss-family kinds get
   `lift = maxf(lift, k * 0.8)` — bulk rides above the floor, bottom just
   embedded (matches the small-enemy dome look). Sigil rig now fully visible.
3. **_test_r8_bosses deadlocked after ALL checks passed** (pre-existing, NOT
   the flip): `phase = 30` early-returned at the top of `_on_frame`, so the
   match branch that arms the exit timer was unreachable, and the watchdog
   skipped phase 30 -> hang forever. Timer + summary print moved into the
   early-return guard; watchdog now covers all phases. Exits 0 in seconds.
P4 remainder: none blocking — proxy sizing already >=80px (boss_base uses
radius*1.2, radii 120-160) and sigils verified at floor cam via
_cap_p4_boss.png. Next: P5 (pickups/drops in 3-D, shards are the >=24px risk).

## The Sigil System (named 2026-12-12 — part of the boss system)
Every boss wears a **sigil rig**: a Node3D parented to its proxy carrying
three orbiting solids — ring1 (beaded torus, boss colour), ring2 (beaded
torus, complement hue, counter-rotating), and the **flower of life**.
It is state-driven, not decorative-only: `boss_visual()` feeds it the hp-ramp
-> telegraph -> hit-flash -> death colour language, glow, die progress, and
accumulated spins (s1/s2/sf — telegraph swells can never teleport the rings).
P4b: the flower's plane precesses about world Y (~16 s/rev) so the whole
assembly tumbles in readable 3-D; without that precession the flower looked
static because in-plane spin of a 7-fold-symmetric pattern is invisible.
Code: SIGIL SYSTEM banner + `_build_sigils`/`_update_sigils` in world3d.gd,
`boss_visual()` in boss_base.gd, spin accumulators in boss_base.
Extension hooks if asked for more: per-boss sigil variations = add keys to
the boss_visual() dict and read them in _update_sigils; the rig rides the
proxy transform for free (children).
FUTURE (user idea, 2026-12-12): **sigil types tied to boss weapon drops** —
different sigil geometries signal which weapon a boss drops, so the rig
becomes a farmable tell before the kill. Fits existing machinery:
sigil parts are parametric (_beaded_ring_data/_flower_data), boss_visual()
is the state channel, weapon hues exist in the fuel table (Game.BOSS_WEAPONS).
Design sketch: boss.weapon_id -> sigil motif mapping (ring count/shape/
flower petals), tint from the weapon's hue; keep it legible at 144-192px
proxies — silhouette differences, not colour alone.

## Where we are
Godot 4.7 game at c:\wave-game — fixed-step (1/60) arcade wave shooter.
**P1 (3-D floor) + P2 (3-D combat) are SHIPPED — the game plays.**
- P1: floor grid under a fixed angled cam (world3d.mode_3d), grade samples
  bg3d_vp, aim via camera-ray→floor (world3d.screen_to_arena). Toggle:
  `main.p1_3d := true` (false = legacy 2.5-D path, intact).
- P2: swept bolt collision (segment-sphere, hit_radius per kind), plane-locked
  particles, bullet altitude lift, homing trails redraw. Details: roadmap.md
  §P2 + §FORWARD ROADMAP (v16).
- P3: enemy mesh treatments SHIPPED — striker dive arcs (enter state with
  eased altitude lift toward hold spot), merkaba mine proximity pulse
  (PULSE_R=220, throb + warm tint), bulwark shield ring with hit flare.
  Verified: sim diagnostics green (_cap_p3_enemies.gd prints state/lift/dist)
  + in-play feel confirmed by user 2026-12-12. Captures: _cap_p3_{dive,
  pulse,ring}.png. Hard rule still in force: proxies ≥24px at floor cam
  (SESSION §sub-pixel).
- P4: SHIPPED (boss lift + sigil precession; see P4 section below).
- P5: SHIPPED (see P5 section above). **Next: P6** — floor-cam juice pass.

Sim stays 2-D internally (arena px, Node2D positions) so the deterministic test
harness works; rendering is all Node3D under world3d. world3d.sim_t is written by
main.step_game while mode_3d — world visuals are sim-locked, not wall-clock.

## Test suite status (all green, 2026-12-10)
- tests/_test_archetypes.gd — 23 checks, 15/15 consecutive clean runs
- tests/_test_behaviors.gd (ALL PASS), _test_mods.gd (FAILS: 0),
  _test_pacing.gd (PACING PASS), _test_chrono.gd OK, _test_r8_bosses.gd OK
- Capture tool: tests/_cap23_p1.gd (viewport shots → tests/out/)
- Godot console: C:/Tools/Godot_v4.7.2-stable_win64_console.exe --path c:/wave-game
- Boot smoke test (auto-exits): append `--headless --quit-after 300` (frames,
  NOT seconds; ~5s @60fps). Do NOT use a `QUIT_AFTER=` env var - nothing reads
  it; a plain `--headless --path .` run never exits and looks like a dead
  terminal (verified 2026-12-13).

## Flake autopsy (do not re-investigate — RESOLVED)
"V formation count got 6 want 5" (~21% of runs) was NOT a P1 bug. Ambient drip
spawns fire when a setpiece clears (spawn_timer advances during setpieces;
director_cd gates only the next setpiece). Gauntlet's drip-resume phase leaked a
stray chaser into swarm(). Fixed with clear_field() at each section boundary in
tests/_test_archetypes.gd. Lesson: section boundaries must clear_field().

## P2 — DONE (commit 14653f3): 3-D combat
- Swept collision: player bolts use an enemy-center-to-segment sphere test in
  main.gd (fast bolts at 140px/frame used to tunnel through hitboxes).
  hit_radius() added per enemy kind + shards. tests/_test_p2_combat.gd: 6/6.
- Particles: rings render flat on the arena plane, sparks on ballistic arcs.
- Bullet altitude: player bolts +0.05, orbs +0.025 above the floor layer.
- Homing lance / null void now queue_redraw() while steering so the 2-D trail
  tracks the turn (straight shots skip it — no per-frame redraw cost).

### THE BIG FINDING: sub-pixel proxies
A bullet "invisible" for hours was never a render-path bug — proxies existed,
were in-tree, correctly transformed, and projected to the right screen point.
The mesh was just ~10px world = 1-2 SCREEN px at the P1 floor camera distance.
RULE: any new entity proxy needs >=24px (charge/heavy >=40) at PLANE_DIST 2.0,
fov 62. Chasers read fine because they're 68px. Current sizes: default/hyper 44,
charge 52, lattice 48, lance/void 40, ebullet 36. Debug harness kept at
tests/_cap_p2_combat.gd (saves _cap_p2_*.png; window resized to 1280x720).

## P3 — DONE (2026-12-12): enemy mesh treatments
- Striker: prism proxy enters on a dive arc — `state=enter` eases altitude
  lift (0.15 → 0) toward hold_x, then behaves as before. prism_striker.gd.
- Mine: merkaba wireframe pulses when player is inside PULSE_R=220
  (scale throb + colour warms); dist diagnostics confirmed 140-155px in capture.
- Bulwark: shield ring mesh flare on hit. merkaba_mine.gd / world3d.gd.
- Test seam: world3d.particle_arc_lift(frac) extracted from _sync_particles
  so _test_p2_combat can verify the spark arc law headlessly.

## Next up (from roadmap P-phases)
P4 — bosses onto boss_base · P5 — pickups/particles/HUD

## R6.5 — DONE (2026-12-12): charge-shot FX
- Wind-up tell: `spawn_converge` motes stream into the nose orb every 4 ticks,
  whitening with charge; `flash_light` floor hum past 40%; pulse ring at full.
- Fire frame: `spawn_sparks_dir` directional cone (Particle.aim_dir; INF = unset)
  + white launch ring + gold cone projectile. Verified in captures.
- `tests/_cap27_chargefx.gd` — wind-up/fire capture harness (frame-traced).
- Commit 63f4107.

## Gotchas
- add_world() puts 2-D entities under bt_vp; add_world3d() under world3d. Meshes
  are proxies registered with world3d — do NOT move meshes; sim reads .position.
- place_at() / _spawn_of() contracts are test-critical — don't break.
- `grep -E FAIL` matches summary labels ("FAILS: 0") — count `**FAIL**` markers.
- check-only --script false-positives on autoloads (Identifier not found: Meta);
  full headless run is the only reliable parse check for main.gd.
- **HEADLESS DISCARDS MultiMeshInstance READBACKS**: this Godot 4.7.2 build
  returns zero transforms from get_instance_transform() after set_instance_
  transform() when running --headless (correct values windowed). Never assert
  on MultiMesh readback in headless tests — verify the math function directly
  (see particle_arc_lift pattern). This was the true cause of the old P2
  spark-arc test "failure" (it only ever passed windowed).
- Sandbox cwd differs from terminal tool cwd — use absolute paths in python tool.
- view_image only reads inside the chat sandbox dir: copy PNGs from c:\wave-game
  into the conversation sandbox before viewing.
- Particle tuning for floor mode: default `decay=8` shreds any `life_override`
  particle (20-life mote died in 3 ticks); disc `size` scales by FLOOR_S, so
  floor-plane motes need size ≈4, not 2.
- Motes converge on the CHARGE ORB (nose +26px ahead), not hull centre — don't
  misread their end positions as "not moving" (cost an hour of misdiagnosis;
  frame-trace with instance_id tagging before believing anything is broken).
- `tests/_cap27_chargefx.gd` pattern: tag particles via `set_meta`/instance_id
  to track one across frames; `p.size` is the cheapest filter for a spawn type.

## B8 — DONE (2026-12-12): run stats + achievements (the RECORD)
- `records.gd` — new `Rec` autoload, own file `user://records.save` (profile
  data, NOT slot data: loading/deleting slots never touches it). B7 discipline:
  ver stamp, junk-tolerant load, newer-game file freezes BOTH directions.
- Three explicit buckets, no mirroring: `stats` (lifetime), `peaks` (lifetime
  bests via `peak()`), `run` (this-run, cleared by `run_start()`).
- 15-achievement roster judged from ONE `_check()` scan; `src` picks the
  bucket ("life"/"peak"/"run"). `drain_unlocks()` feeds main's golden toasts.
- main.gd hooks: combo/score/wave peaks, per-type kills (`note_kill` maps
  script basenames via KILL_KEYS), shards/phases/charges, playtime (60 fixed
  steps = 1s), `run_start`/`run_end`, save on close/focus-out, title "record"
  option -> menu_mode dispatch with back handling.
- hud.gd: RECORD screen (achievement ladder + 11-row service record),
  game-over delta line `KILLS/WAVE/BEST CHAIN + ★N NEW`.
- Layout fixes found by capture: progress cells k-compacted past 10k
  (`_fmt_prog`); `* NEW HIGH SCORE *` moved 460->392 (collided with the
  essence rows) and PRESS-to-hangar restored outside the `if new_record` block.
- Tests: `tests/_test_records.gd` (50 checks, FAILS: 0 — unlock-once, run
  isolation, peak dual-write, round-trip, junk tolerance, freeze, kill_key);
  `_test_save_ver` + `_test_highscore` re-run green (they instantiate main.tscn
  so they double as the main.gd parse check). Captures: `_cap28_record.gd`,
  `_cap29_gameover.gd` (snapshots/restores user://*.save — _game_over writes
  the autosave).
- Gotchas re-confirmed: `-s` scripts can't resolve autoload identifiers at
  compile time — `root.get_node("Rec")`; game-over capture harness spams
  `player.invincible` nil errors because start_game was never called (harness
  artifact, not a game bug).

## B8 next-up
Ghost REPLAY (SMB-style ghost ships) needs a deterministic sim — B9 territory.
Queue: ~~level polish pass~~ DONE (L1, 3f8adc8) → next is M1 adaptive music
intensity (per ROADMAP; wants B2 volume controls first-ish).

## 2026-12-13 (late) — P1 floor skins + P1 sky dome/star shell (textures)

- Poly Haven CC0 1K maps (metal_plate, granite_tile: diff/nor_gl/rough) in
  `assets/textures/` + `CREDITS.txt`. Paths are FLAT: `metal_plate_diff_1k.jpg`
  (an early version assumed per-skin subdirs — loads silently returned null).
- `world3d.gd`:
  - `floor_skin` ("none" | "metal_plate" | "granite_tile"), default **granite_tile**,
    `FLOOR_SKIN` env var overrides (A/B via `tests/_cap24_tex.gd`). Skin block in
    `_build_p1_floor()`: tiled (every 256 arena px) photo albedo tinted
    `(0.38, 0.47, 0.72)`, plus nor/rough maps assigned. Rendered **UNSHADED on
    purpose** — the floor rig basis is a mirror (det -1) so lit shading was
    suspect; unshaded shows the albedo cleanly and matches the flat-neon look.
    Flip back to lit only after fixing the rig basis.
  - Root cause of "background missing since 3D": the arena cam looks DOWN at the
    floor, so the old −Z star cloud + nebula billboards were always out of frame.
    Fix: `_build_p1_sky()` = r=380 dome carrying the region's baked nebula
    (crossfades via `_apply()`), + spherical star shell r=340 on STAR_PAL quads
    (size 0.5–1.5). Dome must keep depth test **ON** (no `no_depth_test`): it is
    the farthest object, and with no_depth_test it painted OVER the stars
    whenever opaque sort placed it second. Stars correctly occluded by floor.
  - Gotcha: `render_priority` is on Material, NOT MeshInstance3D (script error).
- Capture harness `tests/_cap24_tex.gd` (FLOOR_SKIN env; writes `_cap24_*.png`).
  Verified: granite_tile reads best with the Tron palette; metal_plate is the
  grungier alt. Boot check clean (only known engine-exit RID/string noise).

# PART 3 — roadmap-old.md (v5-v16 era archives)

# Sacred Geometry — Development Roadmap — ARCHIVE (roadmap-old)

> Full history through 2026-12-10, kept verbatim. The live roadmap is `roadmap.md` (v11 slim). Sections here: 0-v10 handoff, 0-v9 census, 0-v8 playtest-round-4 plan, 0-v7 expansion matrix, 0-v6 3-D backlog, v5 backlog, system inventory, graphics/gameplay roadmaps, verify rules. Anything still OPEN was promoted into the slim roadmap; everything else here is history or superseded.

---

# Sacred Geometry — Development Roadmap (v5)

_Last updated: 2026-12-08 — v4: documents the **bullet-time / chrono post-processing system**
(shipped 2026-12-04 but absent from v3), corrects two stale claims about it, and records the
project's first git commit. v1 preserved in `ROADMAP_v1.md`._

How to read: **Maturity** = how fleshed out it is today (🟢 solid / 🟡 functional-but-thin / 🔴 thin).
**Impact** = how much it improves the game. **Effort** = S / M / L.

---

## 0-v10. Session handoff (2026-12-10, end of R6 + input-polish session)

### Shipped this session

**R6 — Mouse-navigable menus + custom cursor · ✅ DONE 2026-12-10** (spec was in §0-v8; all delivered):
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

### What's next (evaluation, 2026-12-10)

Remaining plan per §0-v8, in order:
1. **R2 — chrono toggle + bigger pool** (S/MED) — smallest open item, quick win. D2 numbers
   (180 pool / 20 drain / ~9s) need playtest sign-off.
2. **R1 — shield rework, Option A** (M/HIGH) — hold-projected shield, base 6 cap 9, drop level
   scaling. Binds through Controls (R7), unaffected by R6.
3. **R5a — weapon-selector fix** (M/HIGH) — equip actually takes effect on the live player.
4. **R4 — essence rebalance** (M/HIGH), then **R5b — table-driven boss-weapon fuel** (M/HIGH;
   D3 fuel-economy numbers open).
5. **R8 — boss overhaul + 5 new bosses** (L-XL, finale) — depends on R5a/R5b/R4.

No known bugs outstanding from the R6 session. The one deliberate gap: `_test_controls.gd`
may need new cases for `rebind_at`/`remove_binding` slot semantics (currently untested).

---

## 0-v9. System census + status snapshot (session handoff, 2026-12-09)

Complete list of every system, current state, what shipped recently, and what's planned.
**C** = effort (S/M/L) · **W** = weight/impact (HIGH/MED/LOW). Read §0-v8 before any code edits —
it holds the full plan, code findings F1–F7, and the decisions log (D1/D1b/D4/D5 decided).

### Core combat
| # | System | Files | State | Notes / planned |
|---|---|---|---|---|
| 1 | Player movement, facing, afterimages | `player.gd` | 🟢 | remap through Controls (R7) |
| 2 | Weapon system: 4 fire modes + charge shot | `main.gd`, `projectile.gd` | 🟢 | selector **broken** (F5); fix R5a, fuel R5b |
| 3 | Shield + recharge | `player.gd`, `meta.gd:258` | 🟡 | unbounded level scaling (F1); rework R1 (Option A, base 6) · M/HIGH |
| 4 | Stamina / boost (SHIFT) | `player.gd` | 🟢 | sprint nearly free — backlog |
| 5 | Chrono / bullet-time | `main.gd`, `bullet_time.gdshader` | 🟢 | hold-only, 100 pool (F2); toggle + bigger pool R2 · S/MED |
| 6 | XP / leveling (per run) | `player.gd` | 🟢 | shield no longer scales w/ level (R1) |
| 7 | Mods / equipment (12) | `game_constants.gd` | 🟢 | 5→12 tradeoff mods **DONE 2026-12-09**, tests 39/39 |
| 8 | Lives + continues + revives | `main.gd` | 🟢 | essence-bought continues = sink idea (R4) |
| 9 | Score + high score | `main.gd`, `hud.gd` | 🟢 | ~~corrupted save bug (F3)~~ **FIXED (R3, 2026-12-10)** — high score derived from slots + autosave |
| 10 | Difficulty E/N/H + Hyper + Overclock | `game_constants.gd` | 🟢 | essence overclock tokens = sink idea (R4) |

### Enemies & bosses
| # | System | Files | State | Notes / planned |
|---|---|---|---|---|
| 11 | 7 enemy types | `triangle_chaser.gd` etc. | 🟡 | no formations/dodging — backlog |
| 12 | Enemy bullets | `enemy_bullet.gd` | 🟢 | — |
| 13 | 3 bosses × 3 phases × 4 patterns | `boss*.gd` | 🟢 | fuel drops from boss kills (R5b); **+5 bosses + overhaul** planned (R8, L-XL) |
| 14 | Wave / spawn director + boss cadence | `main.gd` | 🟢 | **REWORKED 2026-12-09**: escort rule (after 3rd boss), first double-boss ~stage 10, double+escort after, bosses become standard enemies after 15 hits, wider points between bosses |

### Economy & progression
| # | System | Files | State | Notes / planned |
|---|---|---|---|---|
| 15 | Essence shards + gravity well | `essence_shard.gd`, `meta.gd:242` | 🟡 | abundant, catalog bought by ~wave 15 (F4); rebalance R4 · M/HIGH |
| 16 | Meta upgrades (12) + shop | `meta.gd` | 🟢 | ~3,840 ess total = too cheap (F4); squared costs + extended ranks in R4 |
| 17 | Powerup drops (8 types) | `powerup.gd` | 🟢 | no tiers/stacking — backlog |
| 18 | Save/load/autosave (3 slots) | `meta.gd` | 🟢 | boss-weapon fuel must persist (R5b) |

### Presentation
| # | System | Files | State | Notes / planned |
|---|---|---|---|---|
| 19 | Fx3d depth-aware renderer | `fx3d.gd` | 🟢 | — |
| 20 | Particles | `particle.gd` | 🟢 | — |
| 21 | Juice: shake/hit-stop/flash/banners | `main.gd` | 🟢 | — |
| 22 | Background 2.5D + NASA photo regions | `background.gd` | 🟢 | — |
| 23 | Post-processing + bullet-time grade | `main.gd`, `bullet_time.gdshader` | 🟢 | — |
| 24 | HUD + 8 screens | `hud.gd` | 🟢 | **R6 DONE 2026-12-10**: hit-region layer + hover-select on all menus, themed cyan cursor, click/wheel/RMB routing; OS cursor hidden everywhere (CONFINED in game, HIDDEN in menus) |
| 25 | SFX (procedural, 15+) | `sfx.gd` | 🟢 | — |
| 26 | Music | `music.gd` | 🔴 | static track, no intensity layers — biggest presentation gap, not in R1–R7 |

### Infrastructure
| # | System | Files | State | Notes / planned |
|---|---|---|---|---|
| 27 | Autoloads (Game, Meta, **Controls**) | `project.godot` | 🟢 | Controls autoload added in R7 (2026-12-10) |
| 28 | Headless capture test harness | `tests/` | 🟢 | R7 input refactor needs it re-run |
| 29 | Key/mouse remapping | `controls.gd`, settings CONTROLS page | 🟢 | **R7 (2026-12-10)**: 17-action table, capture mode, conflict auto-swap, `keybinds.json`; **+ slot-based secondary-binding editing added post-R6** (TAB/wheel cycles slot, ADD NEW appends, RMB clears targeted slot; press-only capture) |

### Shipped this session (2026-12-08/09), so far
- Combo multiplier + HUD combo row
- Mods 5 → 12 with real tradeoffs (`_test_mods.gd` 39/39)
- Boss cadence rework: escorts after 3rd boss, no-escort double boss ~stage 10, double+escort
  after, bosses join the standard spawn pool after 15 hits, slower boss pacing (points widened)
- Charge-shot boss damage −50%; v7 deep-evaluation matrix (§0-v7)

### Planned next (§0-v8, decisions D1/D1b/D4/D5 locked, D2/D3 open)
| Order | Item | C | W |
|---|---|---|---|
| 1 | ~~R3 high-score truth~~ **DONE 2026-12-10** — high score is now *derived* from save slots + autosave; legacy false `highscore.save` silently discarded; score clamped by `Game.SCORE_CAP`. No delete function (slots are never destroyed by this). | S | HIGH |
| 2 | ~~R7 Controls autoload + remap panel~~ **DONE 2026-12-10** — `controls.gd` autoload (17 actions, conflict-swap, `keybinds.json`), CONTROLS page in settings with capture mode, all ~30 hardcoded key sites in `player.gd`/`main.gd` routed through it, dynamic footer labels on 8 screens; `_test_controls.gd` 44/44 | L | HIGH |
| 3 | R2 chrono toggle (F) + pool ~180 / ~9 s | S | MED |
| 4 | R1 shield: hold-RMB projection (Option A), base 6, cap 9, no level scaling | M | HIGH |
| 5 | R5a weapon selector fix (live-player equip + behavior verify) | M | HIGH |
| 6 | R4 essence rebalance (income −30-40%, squared costs) + sinks | M | HIGH |
| 7 | R5b boss-weapon unique fuel (cells/charges/cores) | M | HIGH |
| 8 | ~~R6 mouse menus + crosshair cursor + scroll-wheel menu scrolling~~ **DONE 2026-12-10** — hit-region layer, themed cursor, click/wheel/RMB on all menus, slot-based secondary-binding editing in CONTROLS; see §0-v10 handoff | M | MED |
| 9 | R8 boss overhaul + 5 new bosses (each: unique weapon + own fuel, essence-buyable in hangar) | L-XL | HIGH |

**Current head of queue (2026-12-10):** R2 chrono toggle → R1 shield rework → R5a weapon
selector → R4 essence rebalance → R5b fuel → R8. Full reasoning in §0-v10.

---

## 0-v8. Playtest Round 4 — Feel & Systems Rework (R3/R6/R7 ✅ DONE 2026-12-10; R1/R2/R4/R5/R8 open)

Six work items from the 2026-12-09 playtest, grounded in code findings below, plus a new
controls-remapping foundation. Signed off — R3, R6 and R7 shipped 2026-12-10 (§0-v10); the
rest are queued in the work order below.

### Code findings that drive the plan (verified today)

| # | Finding | Where |
|---|---|---|
| F1 | Shield max scales unbounded with level: `3 + (level-1) + hull rank` → ~19 pips at LV14 and growing; passive recharge (1 pip / 240 frames, 120 w/ Aegis) makes it effectively never empty. | `meta.gd:258`, `player.gd:126-135` |
| F2 | Chrono is **hold-only** (`Input.is_key_pressed(KEY_F) or rmb_held`), meter max 100, drain 22/s → ~4.5 s of slow-mo. RMB is currently mirrored to chrono. | `main.gd:1779` |
| F3 | High score stored as a single raw `store_32` with **no validation**; the 808,923,956 showing at wave 24 is almost certainly a corrupted/legacy `highscore.save`, and there is no way to clear it in-game. | `hud.gd:1005-1016` |
| F4 | Whole upgrade catalog costs ≈ **3,840 essence** total (12 upgrades, `cost = base × (rank+1)`), while shard income scales `+10%/level` and attunement `+15%/rank` → income outruns costs; everything is bought by ~wave 12-15, then essence is meaningless. | `meta.gd:14-28`, `meta.gd:242-244` |
| F5 | Weapon menu writes `Meta.equipped_weapon`, but firing reads `player.equipped_weapon` which is only copied **at run start** (`meta.gd:283`). Equipping mid-run/hangar never reaches the live player; also needs a runtime check that `weapon_id` actually changes bullet behaviour. **This is the selector bug.** | `main.gd:1070-1072`, `main.gd:1354`, `main.gd:1428` |
| F6 | All input is ~30 hardcoded `KEY_*` sites across `player.gd`/`main.gd` (WASD, SHIFT, F, SPACE, ESC…). No `InputMap` actions, no remapping possible without editing code. | `player.gd:98-158`, `main.gd` |
| F7 | Menus are pure keyboard (`_handle_weapons_input`, `_handle_shop_input`, settings…); HUD is all custom `_draw()`, so there is no built-in click/hit-testing. Mouse is already tracked + `MOUSE_MODE_CONFINED` exists (`main.gd:1869`). | `main.gd:1024-1085`, `hud.gd` |

---

### R1 — Shield rework: small pool, active hold-button  ·  Effort M · Impact HIGH

- **Cap the pool** (D1b): base `shield_max = 6` — roughly half of what LV14 showed, but not a
  slash, since the hold mechanic already adds the challenge. Remove only the `+ (level-1)` level
  scaling (the unbounded part). HULL PLATING stays +1/rank (3 ranks → ceiling 9). `shield_bonus` kept.
- **Hold-button activation** (default **RMB**), Option A (decided, D1): holding RMB *projects*
  the bubble; hits taken *while projected* consume 1 pip + normal i-frames. Pips persist and
  recharge as today (slower while unprojected, so holding is a resource, not a freebie).
- Rebind RMB **away from chrono** (see R2), and route it through the new Controls system (R7).
- HUD: shield pips dim when not projected; add a small "HELD" glow state.

### R2 — Chrono: toggle instead of hold, bigger pool  ·  Effort S · Impact MED

- **F = toggle**: press once → chrono ON (drains), press again → OFF. Auto-OFF at 0. Use
  `just_pressed` edge detection (new Controls helper makes this trivial — R7).
- **Bigger meter** (absorbs the "budget" freed by shrinking the shield): base 100 → **~180**,
  drain 22 → ~20/s, recharge tuned so a full bar ≈ 9 s of slow-mo. Decision D2 for exact numbers.
- Remove the RMB mirror (`main.gd:1779`); F only (remappable).

### R3 — High score: make it real  ·  Effort S · Impact HIGH (trust)  ·  ✅ DONE 2026-12-10

**Shipped approach (supersedes the original plan — see D5):** the high score is not its own
save. It is **derived live** as the best `score` across the save slots + autosave. No save
games → high score 0. No separate file, no store_64, no migration, **no clear-save function**
(save games are never deleted by this work).

- `hud.load_high_score()` scans `Meta.slot_summary(1..3)` + `Meta.autosave_summary()` and takes
  the max; `save_high_score()` and the `user://highscore.save` read/write are **removed**.
- The legacy `user://highscore.save` (unvalidated 4-byte `store_32`, source of the false
  808,923,956) is **silently deleted on boot**.
- Re-derived on: boot, run death (after the autosave), and any slot save/delete from the
  hangar save/load screen.
- Score gains sanity-clamped: `score = mini(score, Game.SCORE_CAP)` in `register_kill()`;
  `Game.SCORE_CAP := 999999999`.
- Verified: `tests/_test_highscore.gd` **8/8 OK** (fresh→0, legacy file gone, slot write/delete
  re-derive correctly, autosave counts, clamp holds, no file ever written again); `_test_settings`,
  `_test_mods`, `_test_combo`, `_test_behaviors`, `_test_archetypes`, `_test_pacing` all still pass.

### R4 — Essence economy rebalance + new sinks  ·  Effort M · Impact HIGH

- **Income down**: shard value level-scaling `+10%/lvl` → `+5%/lvl` (or flat); enemy shard payouts
  trimmed ~30-40%; keep attunement meaningful but weaker (+10%/rank).
- **Costs up**: `cost = base × (rank+1)` → `base × (rank+1)²` and raise bases ~1.5×; total catalog
  → ~15-20k so late waves still have something to buy.
- **New sinks** (brainstorm, ranked):
  1. **Boss-weapon fuel** (R5) — recurring, keeps essence relevant forever.
  2. **Extended ranks** on existing upgrades (HULL 3→5, DAMAGE 4→6…) gated behind wave/level.
  3. **Game-over continues** purchasable with essence directly.
  4. **Consumables** bought in hangar: emergency shield cell, screen-clear charge (limited slots).
  5. **Cosmetics** (ship trail colours, death-burst palettes) — cheap to build, pure sink.
  6. **Overclock tokens**: spend essence to boost next run's difficulty mult for +essence gain.
  Recommendation: ship 1 + 2 + 3 now; 4-6 as follow-ups.

### R5 — Boss weapon selector: fix + unique fuel  ·  Effort M-L · Impact HIGH

- **Fix first**: menu equips must push into the *live* player (`player.equipped_weapon = Meta.…`
  immediately on equip, and on run start), and verify `weapon_id` actually alters bullet behaviour
  in `projectile.gd`/fire code — a runtime repro is step 1 before any balance work.
- **Fuel per boss weapon** (unique resource each):
  - TWIN FANG → **Fang Cells**, NOVA BURST → **Nova Charges**, HOMING LANCE → **Lance Cores**.
  - Earned: guaranteed drop burst from that boss's kill (+ small chance from elites).
  - Bought: shop rows per fuel type with essence (e.g. 10 units / 40 ess), scales with use.
  - Consumed: 1 fuel per volley fired; at 0 the weapon falls back to the default blaster
    (never a dead trigger). Persisted in meta save slots.
  - HUD: fuel counter next to the weapon name (◆ icon, dim at low, red flash at 0).
- Balance note: weapons keep their 2× boss bonus; fuel is what makes them costly to spam.

### R6 — Mouse-navigable menus + custom cursor  ·  Effort M · Impact MED  ·  ✅ DONE 2026-12-10

- Build a tiny **hit-region layer** in `hud.gd`: each menu registers clickable rects (rows, buttons)
  each frame it draws; `main.gd` maps mouse clicks → the same handlers the keyboard uses
  (click row = select & enter capture/confirm; second click or existing ENTER = confirm).
  Hover highlight uses the same `sel` styling.
- Covers: hangar list, weapons menu, upgrade shop, settings, pause, game-over/continue.
- **Custom cursor**: hide the system cursor in menus (`MOUSE_MODE_HIDDEN` — the game already
  toggles `CONFINED`/`VISIBLE` at `main.gd:1869`); HUD draws a themed cursor (the cyan aim
  crosshair motif, per D4) at the mouse position. In-game, the existing aim crosshair stays.
- **Mouse wheel**: `InputEventMouseButton` WHEEL_UP/DOWN scrolls the highlighted row up/down
  in **all menus** — hangar list, weapons, upgrade shop, settings (incl. the new CONTROLS
  page), pause, game-over. Same handler path as W/S keys, so it also covers R8's longer
  shop lists. Menus that overflow the screen height (shop grows with R4/R5) get the first
  real use for this.

#### R6 COMPLETION RECORD (2026-12-10) — shipped, see §0-v10 for the full write-up

Implementation diverged slightly from the plan above, in better ways:
- Hit-rect payloads are plain Dictionaries `{"list": ..., "index": ...}` (menu + row) or
  `{"act": ...}` (direct buttons); `main.gd` translates via `_list_index/_list_select/_list_confirm`.
- `hovered_row()` was not needed — hover already sets the selection, and clicks route through
  the registry directly.
- Click UX: first click selects the hovered row, second click confirms (keyboard flow parity);
  direct buttons (gameover/continue) fire on one click.
- Slot-based secondary-binding editing was added to CONTROLS (beyond spec) — see §0-v10.
- Cursor: menus `HIDDEN` + HUD cursor; gameplay `CONFINED` unconditionally (OS cursor never
  leaks into combat, even keyboard-launched runs).
- `--check-only --script` gives false "autoload not found" errors; verify with a full headless
  run (`--headless --path . --quit-after 5`) instead.


### R7 — Controls foundation: key/mouse remapping panel  ·  Effort L · Impact HIGH  ·  ✅ DONE 2026-12-10

Everything above that touches input lands on this system instead of hardcoded keys.

- New autoload **`controls.gd`** (sibling of Meta/Sfx):
  - `ACTION → { kind: KEY|MOUSE, code }` table; defaults = today's bindings
    (move_up=W, move_down=S, move_left=A, move_right=D, boost=SHIFT, shield=RMB (new),
    chrono=F, fire=SPACE/LMB, pause=P/ESC, …).
  - Helpers: `pressed(action)`, `just_pressed(action)`, `released(action)` — replaces all ~30
    hardcoded `Input.is_key_pressed(KEY_*)` sites in `player.gd`/`main.gd`.
  - Persist to `user://keybinds.json`; load on boot; conflicts auto-swap or reject.
  - Deliberately *not* Godot InputMap actions: we already hand-roll settings, JSON is
    simpler to migrate and matches the existing persistence pattern.
- **CONTROLS page in the settings overlay**: list of actions; select one → "PRESS A KEY OR
  CLICK A MOUSE BUTTON…" capture mode (ESC cancels, right-click clears to unbound);
  RESTORE DEFAULTS row; changes apply live.
- Order note: build R7 **before** R1/R2 so shield/chrono are bound through it from day one.

---

### R8 — Boss roster expansion: 5 new bosses + graphics/mechanics overhaul  ·  Effort L-XL · Impact HIGH  *(last in line, after R1-R7)*

Deliberately parked as the finale project: it depends on R5a/R5b (weapon selector + fuel),
R4 (essence sink), and R7 (bindings stay sane with more actions). Current template is
friendly: each boss is a Node2D with `phase` 1-3, `_enter_phase()`, and a per-phase
`PATTERNS` table (`boss.gd:91-150`) — new bosses clone that shape.

- **5 new boss types**, each: unique Fx3d geometry identity (the overhaul — new primitives,
  not reskins), 3 phases × 4 patterns, telegraphs, own arena tint/music cue, own elite form
  for the post-wave-15 standard-enemy pool.
- **Each drops a unique weapon** → wired into the fixed selector (R5a) with its **own fuel
  type** (R5b pattern): fuel only starts dropping from that boss's kills once its weapon
  is acquired; hangar shop gains essence→fuel rows per weapon.
- **Fuel plumbing is shared**: R5b must be built table-driven (fuel id → weapon id →
  drop source → shop price) so adding 5 more is data, not new code.
- **Mechanics overhaul scope**: shared boss base class (phase/pattern/telegraph/drops
  extracted from the 3 existing bosses) so the 8 bosses share one brain; per-boss
  behavior scripts only. Do this refactor as R8's first step.
- Suggested new-boss lineup (placeholder, rename freely): Fractal Hydra (splitting heads,
  chainsaw weapon), Lattice Titan (armor plates, must break phases), Vortex Prism (spins
  bullet vortices), Shard Choir (minion-singer, summons), Monolith Null (anti-chrono,
  drains your meter).
- Verification: extend `tests/` boss-pattern determinism; each new boss gets a capture
  screenshot like the existing `_cap*` workflow.

### Suggested work order

1. ~~**R3** high-score truth~~ ✅ DONE 2026-12-10
2. ~~**R7** controls foundation~~ ✅ DONE 2026-12-10 (+ slot-based secondary-binding editing)
3. **R2** chrono toggle + bigger meter  ← **HEAD OF QUEUE**
4. **R1** shield rework on the new bindings
5. **R5a** weapon-selector diagnosis + fix
6. **R4** essence rebalance (after R5's fuel sink exists, so essence has somewhere to go)
7. **R5b** fuel system — **built table-driven** so R8's 5 weapons are pure data
8. ~~**R6** mouse menus + custom cursor + scroll-wheel support~~ ✅ DONE 2026-12-10
9. **R8** boss overhaul + 5 new bosses (finale, largest single item)

### Decisions log (2026-12-09 playtest feedback)

- **D1 ✅ DECIDED — Option A**: hits taken while the shield is *projected* (RMB held) consume 1 pip
  + normal i-frames; pips persist and recharge. No "can't fire" tradeoff.
- **D1b ✅ Shield size — softened**: with Option A the pool is now a timing resource, so it does
  **not** get slashed to 3. Revised: base `shield_max = 6` (roughly halved from LV14's ~19,
  and capped instead of unbounded); remove only the `+ (level-1)` level scaling; HULL PLATING
  stays +1/rank (3 ranks → hard ceiling 9). Difficulty `shield_bonus` kept. Tune down further
  only if playtests still say "never runs out".
- **D4 ✅ DECIDED — cursor**: the cyan aim-crosshair motif (the in-game reticle), hidden system
  cursor in menus, HUD-drawn at mouse position.
- **D5 ✅ DECIDED — high score**: silently discard the old `user://highscore.save` file; fresh
  start shows 0. ~~New store_64 format, no migration.~~ **SUPERSEDED 2026-12-10 (R3 shipped):**
  the high score is not its own save at all — it is derived live as the best score across the
  save slots + autosave (no save games → 0). No store_64 file, no migration, no clear-save
  function needed. Legacy `highscore.save` is deleted on boot.
- **D2 ⏳ OPEN — numbers**: chrono pool/drain/recharge figures (proposed 180 / 20 per s / ~9 s
  full) and the essence cut (income −30-40%, squared cost scaling) still need a playtest pass or
  sign-off during implementation.
- **D3 ⏳ OPEN — fuel economy**: starting grant, boss drop-burst size, essence price per 10 units.
  To settle when R5b is built.

---

## 0-v7. v7 System Deep-Evaluation & Expansion Matrix (added 2026-12-09)

Full code-scrutinized audit of all 26 systems (not doc-based). Each entry: **state** (what the
code actually does + weaknesses found), **expansion ideas**, **C**omplexity (S/M/L), **I**mpact.
Ranked table at the bottom drives the work order.

### Scorecard

| System | Score | C | I | One-line verdict |
|---|---|---|---|---|
| Music (#25) | 2.5 | — | — | static track swaps, zero intensity reaction |
| Mods (#9) | 2.5 | S–M | **High** | 5 upside-only stat-sticks, no tradeoffs |
| Chrono | 3.5 | M | **High** | hold-only slow-mo; no burst, no bullet-speed control |
| Drops/Powerups (#15) | 4 | M | Med | 8 flat single-value types, no tiers/stacking |
| Stamina (#2) | 4 | S | Low–Med | sprint nearly free (drain 1.05 vs regen 0.6/frame) |
| Everything else | 4.5–5 | — | — | complete or near-complete; polish only |

### 🔴 Tier 1 — expansion candidates (do first)

**T1. Mods 5 → 12+ with tradeoffs** — C: **S–M** · I: **High** · ✅ **DONE 2026-12-09**
- *Done:* 7 tradeoff mods added (glass/heavy/chronovore/berserk/scavenger/scholar/runner), unlock
  ladder 7–13. `unlocked_mods()` and `level_up()` now derive from `MOD_UNLOCK` (one source of truth,
  no hardcoded id lists). New `player.dmg_mult()/speed_mult()/essence_mult()/drop_mult()` are the
  single home for loadout math; `Meta.recompute()` owns ceiling changes (glass/heavy shield,
  chronovore chrono); `main._apply_loadout_stats()` recomputes + clamps on every equip swap, which
  the old code never did (swapping a shield mod used to leave `shield_hp` above the new max).
  HUD wraps the unlocked list to two rows now that 12 names won't fit one line.
  Verified: `tests/_test_mods.gd` **39/39 OK**; `_test_pacing` PACING PASS, `_test_combo` 0 failures,
  `_test_behaviors` ALL PASS, headless scan exit 0.
  ~~`_test_settings.gd` reports 7 failures~~ **RESOLVED 2026-12-09** (settings test repair: one
  real regression — a lost `KEY_O` pause shortcut — plus six stale expectations and one headless
  capture crash). `_test_settings.gd` now passes **25/25, ALL PASS**.
- *Original state:* `MOD_NAME/DESC/UNLOCK` dicts + 3-slot loadout UI + unlock pips all done; content
  was 5 pure-upside stat-sticks (sharpshot/overdrive/aegis/afterburner/magnet). No cost side.
- *Deferred ideas (still open):* Slow Burn (+dmg, −fire rate — needs a fire-rate stat first, there
  isn't one); Magnetize (pickups only, no direct drops); combo-tied damage; synergy pairs that only
  fire when two specific mods are equipped together. Note berserk already covers the low-HP case.

**T2. Music intensity layers** — C: **M** (route a) / **L** (route b) · I: **High**
- *State:* `music.gd` = 48-line WAV loader. Content: 4 movements + 6 boss loops; dual-player
  crossfade + ducking exists (built for bosses). Score never reacts to danger short of track swaps.
- *Route a (staged):* render 2–3 intensity variants per movement via `gen_music.py` (add/perc-only
  stem-less renders), crossfade on danger state (low HP / high combo / boss-adjacent) using the
  existing dual-player machinery. C: M.
- *Route b (full):* true layered stems synced by loop position, per-stem volume by danger. Needs
  bar-accurate loop points + stem alignment — C: L, higher ceiling.
- Recommend **route a first**; it de-risks the pipeline for b.

**T3. Chrono tactical depth** — C: **M** · I: **High**
- *State:* hold F/RMB only; `time_scale 0.35` on the fixed-step accumulator; `chrono_boost 1.75`.
  No per-entity bullet speed, no spend-move, meter is binary (full/empty feel).
- *Ideas:* **chrono burst** (tap Q while active: radial time-shove, costs 30 meter, clears enemy
  bullets in radius — juice + tactical reset); **enemy bullet-speed mult** separate from
  `time_scale` (player bullets unaffected → dodging becomes offensive); **perfect-dodge window**
  (entering chrono as a bullet arrives grants slow-mo refund + combo tick); chrono-slow enemy
  *weak points* (telegraphed bosses flash during chrono → 2× dmg window).

### 🟡 Tier 2 — depth adds

**T4. Powerup tiers / rarity** — C: **M** · I: **Med**
- *State:* 8 types, flat single-value effects (verified in `powerup.gd` switch), per-enemy
  signature drops + difficulty-scaled chance. No stacking, no rarity.
- *Ideas:* rarity colors (common/rare/epic → ×2/×3/×5 value or bonus effect); stacking rules per
  type (speed stacks cap at +40%; shield drops convert to overshield above max); epic drops from
  bosses only, guaranteed with Harvest rank 3; HUD pickup toast showing tier.

**T5. Save schema versioning** — C: **S** · I: **Low** (risk reduction)
- *State:* `_capture`/`_apply` with NO version field; past bug class (boss pacing fields not
  persisted) shows silent schema drift is a real failure mode.
- *Ideas:* `"ver": N` in every save; `_apply` migration chain (ver 0 → current); refuse-to-load
  guard with a friendly message instead of silent half-load. Cheap insurance before adding any
  new persisted field (NG+, stats, achievements all need this first).

**T6. Audio volume sliders** — C: **S** · I: **Med** (completeness)
- *State:* `MUSIC_VOL` + −6dB sfx trim are hardcoded; `SETTINGS_OPTS` is graphics-only.
- *Ideas:* Music/SFX/Master sliders (0–100 → dB curve) in the settings overlay, persisted in
  `settings.json`, applied via `AudioServer.set_bus_volume_db` on the existing AudioBus layout.
  Natural companion to T2 (dynamic music needs user volume control anyway).

**T7. Enemy archetypes 7–9** — C: **S each** · I: **Med–High**
- *State:* 10 enemy types; G4.1 pattern proven (one script + one proxy kind + director pool row +
  set-piece rows + 17-check test template). Skitter/striker/bulwark cover dodge/strafe/tank.
- *Missing behavior verbs:* **orbiter** (circles the player at radius, spirals in — forces
  movement), **sniper** (off-screen lane warning line, fires fast single shot — rewards awareness),
  **splitter-mini** (dies into 3 weak homing shards — punishes single-target builds), **decoy**
  (spawns fake essence to bait the magnet path). Each reuses the established harness.

**T8. Set-piece vocabulary expansion** — C: **S–M** · I: **Med**
- *State:* director has 3 scripted pieces (gauntlet/swarm/nova storm); pool is otherwise rich.
- *Ideas:* **pincer** (two walls converge with a moving gap), **essence rain** (shard storm +
  light escort — economy moment), **duel** (single elite + orbiting adds, boss-like intimacy),
  **clockwork** (spinner + golem synchronized lanes). Each is a `[frame,kind,x,y]` row list —
  the `setpiece_script` format already supports arbitrary choreography.

### 🟢 Tier 3 — polish & breadth

**T9. Stamina rebalance** — C: **S** · I: **Low–Med**
- *State:* drain 1.05/frame vs regen +0.6/frame in the input branch — sprint is nearly free unless
  spamming (documented, knowingly deferred). *Ideas:* drain scales with speed-squared; regen only
  after 0.5s idle; boost becomes a burst-dash (stamina cost per dash) instead of hold.

**T10. NG+ / endless scaling** — C: **M** · I: **Med**
- *State:* difficulty mults exist in `game_constants.gd`; no post-clear loop. *Ideas:* wave 20+
  endless mode with escalating spawn floor + elite prefixes (armored/champion variants reusing
  existing HP/speed mults); NG+ keeps meta ranks but raises baseline; needs T5 (save versioning)
  first to persist `ng_plus` level.

**T11. Achievements / run stats** — C: **M** · I: **Low–Med**
- *State:* only high score persists. *Ideas:* stats store in `meta.gd` (kills by type, best combo,
  shards earned, bosses killed, runs); 10–15 achievements checked at event sites; gameover screen
  shows run deltas. Needs T5 first.

**T12. Colorblind palettes** — C: **S** · I: **Low**
- *State:* enemy danger colors (hot-orange chaser, crimson mine) + cyan player are the identity;
  no alternate palette. *Ideas:* 2–3 palette presets in settings swapping the enemy color consts;
  keep luminance separation (already good — warm vs cool).

**T13. SFX variation pools** — C: **S** · I: **Low–Med**
- *State:* 15+ procedural sounds, no variation — same kill sound every kill. *Ideas:* 2–3
  pitch/texture variants per boom/pickup (pitch_scale jitter already exists for combo — extend it
  as the cheap half; procedural re-seed is the full half).

**T14. Shield system depth** — C: **S–M** · I: **Med**
- *State:* recharge is frame-count (140/240 frames per point), recomputed per frame from
  `has_mod("aegis")`; invuln window exists. Solid but single-mechanic.
- *Ideas:* **overshield** powerup path (pairs with T4 stacking); **shield slam** (release at full
  shield = AoE burst, stamina cost — ties shield to offense); **last-stand** mod (survive 1 hit at
  1 HP once per wave — pairs with T1 tradeoffs).

### Maintenance flags (audit findings, not roadmap items yet)
1. `main.gd` 2,147 lines — director/music/input/effects/boss all inside. T1–T3 each add here.
   Suggest a **boundary refactor** (extract `spawn_director.gd`, `music_director.gd`) BEFORE T2,
   or accept continued growth with discipline.
2. ROADMAP drift: §G2.1–G2.7 checkboxes open but superseded by the shipped G3 sweep; §3a "still
   missing" is accurate. One tidy-up commit would make the doc trustworthy.
3. Save schema (T5) gates T10/T11 — do it before either.

### Ranked work order (complexity × impact)

| # | Item | C | I | Rationale |
|---|---|---|---|---|
| 1 | T1 Mods 5→12 w/ tradeoffs | S–M | High | cheapest High; data + effect sites only |
| 2 | T5 Save versioning | S | Low* | *gates T10/T11; cheap insurance now |
| 3 | T3 Chrono tactical depth | M | High | only combat system flagged shallow |
| 4 | T7 Enemy archetypes 7–9 | S each | Med–H | proven pattern, each self-contained |
| 5 | T2 Music intensity (route a) | M | High | needs main.gd boundary care |
| 6 | T6 Volume sliders | S | Med | pairs with T2 |
| 7 | T8 Set-piece vocabulary | S–M | Med | director format already supports it |
| 8 | T4 Powerup tiers | M | Med | |
| 9 | T9/T13/T12 polish trio | S each | L–M | batchable |
| 10 | T10 NG+/endless · T11 stats | M | Med | after T5 |

---

## 0-v6. v6 Backlog — 3-D Conversion & Presentation (added 2026-12-09)

Playtest round after the 3-D backdrop landed (full-bleed at any window size,
real parallax, region crossfades, 4 music movements). Ranked by order of attack.

| # | Status | Item | Effort | Notes |
|---|--------|------|--------|-------|
| 6a | ✅ done | **Grey boxes on launch screen** — the 3-D nebula billboards start with a plain grey base tint and only receive their baked photo inside `set_region()`; on the menu/hangar nothing called it yet, so two giant translucent grey quads sat behind the title. Fix: `_setup_world3d()` now seeds the current region immediately, and the billboards stay alpha-0 until a photo is assigned (with a 0→1 fade-in) | S | verified headless parse; visual check pending |
| 6b | ✅ done | **Living backdrop** — drift exists (camera sway + star parallax) but reads static between movements. Add: ship-velocity parallax lean, nebula slow swirl, warp-streak stars during chrono/boost, boss-approach dim + pull-in, wave-transition pulse through the star cloud | M | **DONE 2026-12-09**: all inside `world3d.gd` (reactive `_process`, `set_mood`, `pulse_stars`, alpha breathe) + main.gd hooks; verified via `_cap11.gd` menu swirl pair + boss-approach dim captures |
| 6c | ✅ done | **Epic boss music** — Super-Hexagon-intensity theme: per-boss leitmotif, phase-driven intensification (each boss phase strips in drums/bass/lead layers), fast crossfade on spawn & death, region movement resumes after. Generate via `tools/gen_music.py` → `assets/music/boss_*.wav`; wire a 5th player in `main.gd` (`set_boss_music()` / restore on kill) | M | **DONE 2026-12-09**: 6 loops rendered (`boss_{1..3}_{a,b}.wav`), dual-slot A/B players in main.gd, -7dB duck on spawn, 0.5s phase crossfade a↔b; crossfade verified live (`_cap11.gd` MUSIC/MUSIC2 prints) |
| 6d | ✅ done | **Boss rings v2** — the aegis rings still read as lines; make them orbit the boss in true 3-D with a chroma-aberration edge (RGB-split shader on the ring material) | M | **DONE 2026-12-09**: `Fx3d.orbit_ring()` 3-D orbiting rings (tilt + chroma fringe) in all 3 boss scripts; captures show rings passing in front of/behind the core |
| 6e | ✅ done | **Powerup geometry polish** — some pickup meshes still deform/spike on spin; clamp per-axis scale and re-verify tetra/octa/dodeca idle spins | S | **DONE 2026-12-09**: per-axis scale clamp + 1/60 spin fix; tetra/octa idle spins verified spike-free in capture |

### Phase G3 — Full 3-D conversion (the big one)

Goal: gameplay lives in the same true-3-D scene as the backdrop, not behind it.

| Slice | What moves | Strategy |
|-------|-----------|----------|
| ~~G3.1~~ | **Pipeline proof** — convert ONE enemy type (octa_dart) to a real `MeshInstance3D` inside `world3d`'s scene, with a projection helper mapping arena 2-D coords → 3-D space on the gameplay plane. Collisions stay 2-D | validates depth, lighting, bloom interop before mass conversion |
| ~~G3.2~~ | ~~Player ship + bosses~~ as 3-D meshes — **done 2026-12-09** (`e699048` + G3.3a `5c82294`: faceted per-face-normal solids, mouse aim, boss scale fix, all six enemy types converted) | reuses `_ship` meshes already in the repo |
| ~~G3.3~~ | Bullets, enemy fire, powerups, essence shards → 3-D proxies — **done 2026-12-09** (G3.3b: octa bullet heads, ebullet orbs, diamond shards, per-type drop solids + cages). Particles + WaveWall remain 2-D by design | keep the 2-D hitbox math untouched |
| ~~G3.4~~ | ~~Camera & light pass~~ — **done 2026-12-09** (camera tilt −11°+sway, glow/bloom env, 8-light OmniLight3D pool w/ per-event flash, radial-blur fake DoF on pause + boss-death pulse. NOTE: this build's Environment has no `dof_blur_*` props or `PointLight3D` — verified, DoF is a shader on the bg3d_rect surface) | `focus_blur.gdshader` + `world3d._flash_light` |
| ~~G3.5~~ | ~~Arena bounds visualized~~ — **done 2026-12-09** (grid/rim/brackets removed per the standing G2.0 "no lines" order; the edge is now a single additive gradient glow quad + the 2-D letterbox veils — LIGHT, not drawn lines). Also G3.6: `Vector3.FORWARD` is (0,0,−1), so the ship aim basis mirrored left↔right — switched to `Vector3.BACK`; snap harness pins the cursor for verification | `arena_glow.gdshader` + `player.entity_visual()` |

| ~~G3.7~~ | **Boss sigil rig → real 3-D** (beaded torus rings + flower-of-life), accumulated spin, aegis ico proxy — **done 2026-12-09** (`b62b0c0`) | `world3d.gd` boss proxies |
| ~~G3.8~~ | **Menu/flow split + ship-bay hangar** — **done 2026-12-09.** Title screen (`_draw_title_screen`, nebula backdrop) = NEW GAME / LOAD / HANGAR / difficulty / mode / overclock / settings. Hangar is now a dedicated ship-bay screen over procedurally generated bay art (`tools/make_hangar_bg.py`: one-point-perspective bay, left-wall viewport window to space, docking cradle with clamps + hazard chevrons, docked sierpinski wireframe ship, status lamps, CRT grain): EQUIPMENT sub-window (3 slots, moved out of pause), WEAPONS, UPGRADES, REFUND; `hangar_from_title` flag drives BACK vs RESUME/SAVE + safe H/ESC exit. Pause menu rebuilt as a real menu: RESUME / SAVE GAME / LOAD GAME / NEW GAME / OPTIONS | `main.gd` + `hud.gd` + `tools/make_hangar_bg.py` |

Order of attack: ~~6b → 6c → (6d/6e)~~ ~~G3.1~~ ~~G3.2~~ ~~G3.3~~ ~~G3.4~~ ~~G3.5~~ ~~G3.7~~ ~~G3.8~~ **all done 2026-12-09**
— motion + boss music + menu split were the highest impact-per-effort; G3 sweep is complete, next candidates are wave archetypes (P0 gameplay).

---

## 0. v5 Backlog — Playtest Requests (ranked by ease × impact)

Added 2026-12-08 from playtest feedback. **Tier 1 = do first.** Effort: S / M / L.

| # | Status | Idea | Effort | Impact | Notes |
|---|--------|------|--------|--------|-------|
| 0a | ✅ done | Boss-spawn skip bug: `score % 600 == 0` only fired on the *exact* frame score hit a multiple of 600; variable score chunks skipped windows, so bosses "never appeared" | S | critical | Replaced with `next_boss_score` threshold counter; verified score 655→1255 both spawn. HUD bar now shows the boss **name**, not generic "BOSS" |
| 1 | ✅ done | **Mouse capture** — **DONE 2026-12-08** | S | high | `MOUSE_MODE_CONFINED` while `state == "game" and mouse_seen`, else `VISIBLE` (`main.gd` `_process`). Alt-Tab / Win key break out at the OS level; focus-loss auto-pause via `NOTIFICATION_APPLICATION_FOCUS_OUT`. Verified live: `Input.mouse_mode == 3` in a running game |
| 2 | ✅ done | **Fullscreen without quality loss** — **DONE 2026-12-08** | S | high | F11 toggles; exclusive fullscreen = `window_set_flag(FULLSCREEN)` + keep size (no stretch mode → zero blur, pure re-raster). Window mode = `canvas_items`/`keep` letterbox scaling centered via `hud.position`/`cam.zoom`/`bt_vp.size`. `_mouse_to_world`/crosshair corrected for scale+offset. Verified 1600×900 window: bars + centered HUD, `screen_s=1.125` |
| 3 | ✅ done | **3D powerups** — **DONE 2026-12-08** | S–M | medium | Each drop is now a shaded Fx3d solid (tetra/octa/ico/dodeca/stellated/chroma-hue) spinning on the pickup axis + halo + label. 2D glyph code removed. Verified via 1600×900 capture |
| 4 | ✅ done | **Graphics settings menu** — **DONE 2026-12-08** | M | medium | SETTINGS row in hangar + `O` from pause; overlay (`state == "settings"`, `hud._draw_settings`) toggles bloom (glow env), screen shake (incl. clearing in-flight shake), particles (spawner gate), FPS cap (0/60/120/144 → `Engine.max_fps`), fullscreen (shares F11). Persists to `user://settings.json`, applied in `_ready` before `apply_display()`. 26/26 checks pass (`_test_settings.gd`) incl. JSON round-trip + 1600×900 captures |
| 5 | ✅ done | **Per-level backgrounds (nebula imagery)** — **DONE 2026-12-08** | M | high | 10 NASA/ESA public-domain photos (`assets/nebulae/`, CREDITS.txt) = one region per 2 waves, 20-wave cycle: Carina Reach → Eagle Depths → Orion Gate → Crab Field → Deep Field → Whirlpool Spiral → Helix Eye → Lagoon Shallows → Butterfly Strait → Trifid Crossing. Per-region palette tints gradient/sun/grid/washes; parallax drift + slow rotation; 2.6s crossfade + "ENTERING THE X" banner sub-line when a boss kill crosses the boundary; `NEBULA PHOTOS` toggle in graphics settings (settings.json). `_test_nebulae.gd` 29/29 checks + 4 real-render captures |
| 6 | ✅ | **Audio quality pass** | S–M | medium | DONE 2026-12-08 (`audio_bus.gd` + main.gd wiring + `_test_audio.gd`, 33 checks): Master = EQ10 (−2dB@31Hz, +1dB@16k) → Compressor (−12dB, 3:1) → Limiter (−1dB ceiling — clipping impossible); **Music** bus (EQ10 carve −6/−4/−3/−2dB @31–250Hz, top lift, −3dB trim) + **Sfx** bus (30Hz highpass, −1.5dB trim); music duck on crash/level_up/charge_shot; `max_polyphony` fix (shoot 4, enemy_shot/essence 3, boom/break/pickup 2) so rapid fire no longer cuts its own tail; setup idempotent |
| 7 | ⬜ | **MIDI-style music** | M–L | high | Godot has no native `.mid` playback: pre-render OGG loops offline (fluidsynth) or extend the procedural SFX engine into layered synth music; per-level tracks |
| 8 | ⬜ | **Map / progression system** | M | medium | Arena is single-screen — decide between a wave-progression track ("where am I in the run") vs an enemy/boss radar; scope TBD |

**Recommended order:** ~~1 → 2 → 3 → 4 (quick wins first)~~ ~~5 (nebula regions)~~ ~~6 (audio pass)~~ **done 2026-12-08**; **7–8 are the big swings** (7 = MIDI-style music now has clean buses + ducking to build on), 5 + 9 medium polish, 10+ deferred.

---

## 1. Complete system inventory (grounded in code)

### Core combat
| # | System | File(s) | Maturity | Notes |
|---|--------|---------|----------|-------|
| 1 | Player movement, facing, afterimage ghosts | `player.gd` | 🟢 | free 2D movement, render-only idle bob |
| 2 | **Weapon system: 4 fire modes + charge shot** | `main.gd`, `projectile.gd` | 🟢 | `_shoot_default` / `_shoot_twin_fang` / `_shoot_nova_burst` / `_shoot_homing_lance` + Mega-Man charge; `equip_index` cycler + dedicated weapons menu (`_handle_weapons_input`) |
| 3 | Shield + recharge | `player.gd` | 🟢 | layered HP, Aegis mod 2× recharge |
| 4 | Stamina / speed-boost (SHIFT) | `player.gd` | 🟢 | drain/regen, Afterburner mod |
| 5 | **Chrono / bullet-time** (hold F) | `main.gd`, `hud.gd`, `bullet_time.gdshader` | 🟢 | drain/recharge, 3 meta upgrades, movement boost. **World genuinely slows** — `time_scale` 0.35 scales the fixed-step accumulator, so every entity slows; player compensated by `chrono_boost` 1.75. Full Matrix/Max Payne grade (see §3a) |
| 6 | XP / leveling (per run) | `player.gd` | 🟢 | level-ups unlock mods + scale stats |
| 7 | Mods / equipment (3 slots) | `game_constants.gd` | 🟡 | only 5 mods; unlock-by-level |
| 8 | Lives + continues + revives | `main.gd` | 🟢 | base 3/3, continue prompt |
| 9 | Score + high score | `main.gd`, `hud.gd` | 🟢 | present; combo multiplier landed 2026-12-08 (see P0) |
| 10 | Difficulty (E/N/H) **+ Hyper mode** | `main.gd`, `game_constants.gd:64-99` | 🟢 | mults on HP/spawn/drop/essence/lives; **Hyper mode verified shipped 2026-12-04** — standard/hyper pace mults + hyper-only OVERCLOCK toggle, HUD menu entries, own E/N/H on top |

### Enemies & bosses
| # | System | File(s) | Maturity | Notes |
|---|--------|---------|----------|-------|
| 11 | 7 enemy types | `triangle_chaser.gd`, `merkaba_mine.gd`, `wave_wall.gd`, `dodeca_golem.gd`, `octa_dart.gd`, `star_nova.gd`, `ico_spinner.gd` | 🟡 | great Fx3d visuals; **golem splits into 2 OctaDarts on death**, merkaba mine has `generation`; still no formations/dodging |
| 12 | Enemy bullets | `enemy_bullet.gd` | 🟢 | — |
| 13 | **3 bosses, 3 phases each, 4 patterns each** | `boss.gd` (SOLSTICE), `boss_merkaba.gd`, `boss_aegis.gd` | 🟢 | **DONE — v1 roadmap's "boss is a stub" is stale.** Telegraphs, phase transitions, drops |
| 14 | Wave / spawn director | `main.gd` | ✅ | director runs 3 scripted set-pieces (wall gauntlet / swarm / nova storm) every ~18–28s at level 2+; ambient drip pauses during a piece |

### Economy & progression
| # | System | File(s) | Maturity | Notes |
|---|--------|---------|----------|-------|
| 15 | Essence shards + gravity well | `essence_shard.gd` | 🟢 | vacuum via Gravity Well upgrade |
| 16 | Meta upgrades (12) + shop | `meta.gd` (266L) | 🟢 | ranks, costs, autosave |
| 17 | Powerup drops (7 types, distinct glyphs) | `powerup.gd` | 🟢 | signature drop per enemy |
| 18 | Save / load / autosave (slots) | `meta.gd`, `hud.gd` | 🟢 | JSON, 3 slots + autosave on window close |

### Presentation
| # | System | File(s) | Maturity | Notes |
|---|--------|---------|----------|-------|
| 19 | **Fx3d depth-aware renderer** | `fx3d.gd` (~700L) | 🟢 | **REWRITTEN 2026-11-28**: perspective `_project_full`, `_faces_fill`/`_edges_draw` with z-range width+alpha, painter pass. Primitives: `tetra`, `merkaba`, `dart` (yaw/pitch/roll), `sierp`, `bubble`, `halo`, `poly`, `octa`, `ico`, `dodeca`, `stellated`, `star`, `chroma`/`sat` helpers |
| 20 | Particles (trails / rings / sparks) | `particle.gd` | 🟢 | — |
| 21 | Juice: shake / hit-stop / flash / banners | `main.gd` | 🟢 | solid; dynamic-bloom is the missing piece |
| 22 | Background 2.5D (gradient, nebulae, parallax starfield, synthwave grid, merkaba) + **10 NASA photo regions** | `background.gd`, `background_generator.gd` | 🟢 | **2026-12-08**: region palette tint, parallax photos, 2.6s crossfade, `NEBULA PHOTOS` toggle; reflections would extend it |
| 23 | Post-processing | `main.gd::_setup_post`, `bullet_time.gdshader` | 🟢 | bloom + **full bullet-time grade** (desat, cold push, radial smear, bloom, **radial CA** 2026-12-08). HUD adds scanlines/grain/vignette |
| 24 | HUD + 8 screens (menu, hangar, shop, save/load, pause, gameover, continue, banner) | `hud.gd` (554L) | 🟢 | complete |
| 25 | SFX (procedural, 15+) | `sfx.gd` (229L) | 🟢 | — |
| 26 | Music | `music.gd` (48L) | 🔴 | **thinnest system in the game**: loads one static `music.wav`; no intensity layers |

### Infrastructure
| # | System | File(s) | Maturity |
|---|--------|---------|----------|
| 27 | Autoloads (`Game`, `Meta`) | `project.godot` | 🟢 |
| 28 | Headless capture test harness | `_cap.gd` pattern in `SESSION.md` | 🟢 |

### Ship sprint (new in v3 — 2026-11-28, post-dates v2 notes)
| # | System | File(s) | Maturity | Notes |
|---|--------|---------|----------|-------|
| 29 | **Sierpiński pyramid ship** | `fx3d.gd::_sierp_recurse`, `player.gd::_draw` | 🟢 | apex locked to facing (`_caps.gd` validates 6 facings), spin scales with velocity + boost, cycling chroma hue, per-face shading |
| 30 | Sierpiński afterimage ghosts | `player.gd` | 🟢 | faint sierp pyramids (alpha ≤ 0.15) trail the ship while moving, cap 10 |
| 31 | Bubble shield + charge orb FX | `player.gd`, `fx3d.gd::bubble` | 🟢 | shield bubble pulses with shield HP; charge orb at apex w/ full-charge ring + progress arc |

**Read-out:** combat content (bosses, weapon family) is done, the Fx3d depth gap is closed, and the
post-processing gap is **mostly** closed (bullet-time grade, grain, scanlines — see §3a). What's thin:
**wave design (#14), enemy behavior depth (#11), mods (#7), music (#26)**. Chrono is no longer shallow —
the world genuinely slows via the scaled fixed-step accumulator; what's left is a distinct "chrono burst"
ability and a bullet-speed multiplier separate from the global `time_scale`.

---

## 2. Making it more 3-D — three paths

**Path A — Deepen the 2.5-D hologram (RECOMMENDED).**
The game already projects real 3-D (perspective divide in `Fx3d._project`) — it just throws the depth away.
Fixes, all inside `fx3d.gd` so **every ship, enemy and boss benefits at once**:
1. Use z for line width + brightness (near = thick/bright, far = thin/dim).
2. Painter's sort: draw edges far→near.
3. Translucent Lambert-shaded faces (triangulate, backface-cull) under the wireframe, single global light direction → true volumetric holograms.
4. Post-processing: film grain ✅ and scanlines ✅ landed with the bullet-time grade (§3a);
   **dynamic bloom pulse on hits is still open** (radial chromatic aberration landed 2026-12-08).

**Path B — Depth axis on the battlefield.**
Give enemies/shards/particles a z → parallax, scale, fade with depth; reflections on the synthwave grid; camera look-ahead + zoom pulse. The play field starts to feel like a stage with depth.

**Path C — True 3-D (big lift, decision point after A+B).**
Re-render the battlefield in a real 3-D scene: platonic solids are trivial to build as 3-D meshes, real `DirectionalLight3D`/`PointLight3D`, `GPUParticles3D`, tilted `Camera3D`. Keep all 2-D logic in `main.gd` (collision stays 2-D, map (x,y)→(x,0,y)); HUD stays a 2-D `CanvasLayer`. Or hybrid: a 3-D `SubViewport` environment layer behind the 2-D entities. Risk: dilutes the crisp neon identity unless styled with emission materials + glow.

**Recommendation: A → B now (small, safe, on-brand), then decide on C.**

---

## 3a. Bullet-time / chrono system (SHIPPED 2026-12-04 — previously undocumented)

The Matrix / Max Payne effect. Landed 2026-12-04 but v3 of this roadmap was written earlier the
same day and never recorded it. Grounded in code, verified 2026-12-08.

**Files:** `bullet_time.gdshader` (new), `main.gd`, `hud.gd`.

**How it works — the two-layer split (the important idea):**
1. The **world** (background, entities, particles, camera + bloom) is re-rendered into a
   `SubViewport` named `BulletTimeWorld` (`main.gd::_setup_bullet_time`, render layer `BT_LAYER := 1`).
2. A full-screen `TextureRect` (`bt_quad`) samples that viewport texture through a `ShaderMaterial`
   running `bullet_time.gdshader`.
3. The **HUD is drawn straight to the window, outside the viewport**, so it never gets desaturated —
   "the Max Payne rule": the world goes cold, the UI stays crisp and readable.

**Shader** (`bullet_time.gdshader`, `canvas_item`): radial blur sampled along the center→pixel axis
(up to 14 weighted taps, center taps count more), hard desaturation (`desat` default 0.82), cold
silver push, blue-shifted shadows, highlight bloom. Uniforms: `intensity`, `radial`, `samples`,
`desat`, `center`.

**Driving it** (`main.gd`):
- `chrono_blend` (0..1) is the master fade, smoothed with `lerpf(..., 1.0 - exp(-delta * 9.0))` and
  hard-clamped at 0 / 1 to avoid drift.
- `_update_bullet_time()` writes `intensity`, `radial` (0.035 × blend) and `center` each frame.
  **`center` tracks the player's position**, so the radial smear focuses on the ship.
  Skipped entirely when `blend <= 0` — no uniform writes on normal frames.
- `time_scale` → 0.35 while active, smoothed at `exp(-delta * 14.0)`.
- **The slow-mo is real, not cosmetic:** `acc = minf(acc + delta * time_scale, 0.25)` feeds the
  fixed-step `step_game()` loop, so *every* entity's motion slows. The player keeps up via
  `player.chrono_boost = 1.75` — that's what makes it feel like bullet-time rather than lag.
- Graceful degradation: if the shader is missing, `_setup_bullet_time` bails and `add_world()` falls
  back to `self`, so the game renders exactly as before. No crash path.

**HUD overlay** (`hud.gd::_draw_bullet_time`, gated on `"chrono_blend" in game`): cold grade wash
(`b * 0.16` alpha), drifting scanlines (`b * 0.30`), **96 radial speed lines** radiating from the
ship (`BT_SPEED_LINES`) with deterministic-but-jittered angles, and `BT_GRAIN := 220` grain.

**Still missing (the genuinely open part):** no *tactical* depth —
there's no dedicated "chrono burst" ability and no separate bullet-speed multiplier distinct from
the global `time_scale`.

---

## 3. Graphics roadmap (the focus of this session's ask)

### G0 — Quick wins (S effort, biggest visual payoff — do first)
- [x] **G0.1 Fx3d depth cues** — z-based width/alpha + painter's edge sort. 1 file, whole game upgrades. Impact: **very high**, Effort: **S** — **DONE 2026-11-28** (`fx3d.gd`: `_project_full` keeps z, `_edges_pass` sorts far→near + depth width/brightness)
- [x] **G0.2 Fx3d face shading** — shaded translucent faces + one global light dir. Impact: **very high**, Effort: **S–M** — **DONE 2026-11-28** (`fx3d.gd`: generic `_face_data` extraction + backface-cull + Lambert `_faces_pass`; all solids incl. merkaba/star; verified via `_3d_panel_*.png` + `_3d_game.png`)
- [x] **G0.3 Post-processing pass** — **DONE 2026-12-08** via the bullet-time system (§3a): desat + cold grade + radial smear + grain + scanlines + radial CA, plus bloom pulse on hit/boss/life-loss (`main.gd` `add_bloom_pulse` → world-viewport glow). Impact: med, Effort: **S**
- [x] **G0.4 Consistent lighting** — **DONE 2026-12-08**: `Fx3d.LIGHT_DIR` (already the single
  source for all four shaded paths) flipped upper-left → **upper-right** so entities agree with
  the background's right-side sun + warm horizon. Impact: med, Effort: **S**

### G1 — Depth & stage (M effort)
- [ ] **G1.1 Depth layers** — z on enemies/shards/particles → parallax + scale + fade. Impact: **high**, Effort: M
- [ ] **G1.2 Grid-floor reflections** — mirror entities below horizon with falloff. Impact: med–high, Effort: M
  - **G1.2-lite DONE 2026-12-09** (`background.gd`): the side-fan grid replaced with a true perspective floor — horizon at `HORIZON_FRAC`, vanishing point under the sun, longitudinal fan to the near edge, accelerating cross rungs, smooth per-vertex fog gradient, sun-glitter column. Base gradient gets 48px overscan + end caps (stay <60px or enemy spawn pop-ins show past the letterbox bars) so camera pan/roll never exposes bare edges.
- [x] **G1.3 Camera work** — **DONE 2026-12-09** (`main.gd` director block): eased look-ahead pan toward player travel (`cam_look`, ±16px), impact zoom-punch riding `add_shake` (`cam_zoom_pulse`, exp decay), chrono dolly-in (`cam_dolly` → 1.045), layered on the existing shake/roll. `_mouse_to_world` reads `cam.position`/`zoom` live so aim stays true. Verified: pan tracks travel, punch zoom 1.022 at impact, dolly eases 1.0→1.045.
- [x] **G1.4 3-D trails** — **DONE 2026-12-09**: `projectile.gd` keeps a world-space flight history and draws a tapering depth ribbon (older points shrink toward arena centre + lift, so trails arc back through depth); new `atmosphere.gd` adds radial warp streaks swept from the vanishing point while SHIFT-sprinting (eased `warp`, driven by `player.is_boosting`). Impact: med, Effort: M
- [x] **G1.5 Boss spectacle** — **DONE 2026-12-09** (`atmosphere.gd::_draw_spectacle` + `main.boss_flash` relay): 18-ray procedural god-ray fan + chromatic-ghost lens flare from the boss core, tinted per boss (gold/violet/emerald, +red in P3), eased intensity per state (0.85 entrance / 0.35 telegraph / 0.22 fight / 0.75 death throes), flash impulses on phase turns and kills; gated by the PARTICLES setting. Verified via `_cap5.gd` (`_g15_enter.png`, `_g15_phase.png`). Impact: med, Effort: S–M
  - **Veil half of item 3 DONE 2026-12-09** (`atmosphere.gd`, z_index 6 in the graded world): two slow drifting foreground nebula veils + a vignette wash that dim the starfield behind, giving camera-side parallax separation. Boss god-rays/flare still open.
- [x] **G1.6 Enemy/boss restyle carryover** — **DONE 2026-12-09**: new `fx3d.gd::sacred_ring` (STAR/HEXAGRAM/PENTAGRAM/FLOWER-of-life polylines, glow+core two-pass, chroma style). Bosses wear counter-rotating sigil rings — Solstice: 12-pt star + hexagram + rosette; Merkaba: twin hexagrams + rosette; Aegis: 10-pt star (icosahedron vertex count) + pentagram + rosette. Rings flare with telegraph, swell + burst outward on death. Gotcha found: `(ps as PackedVector2Array).append(...)` appends to a copy-on-write temp and vanishes — never cast Packed arrays. Verified via `_cap6.gd` (9 snaps, 0 errors). Impact: med–high, Effort: M

### G2 — True 3-D conversion (the current focus — user decision 2026-12-09)

> **Status: DECIDED — go real 3-D.** The fake-3D line systems are **removed** (G2.0 below).
> Godot is a first-class 3-D engine; the 2.5-D layer was an architectural choice, not a
> capability limit. The arena is a fixed play-plane, so this is the *easy* case: gameplay
> math stays 2-D, only the **rendering** becomes real 3-D under a `Camera3D`.

- [x] **G2.0 Strip the fake-3-D lines** — **DONE 2026-12-09** (`background.gd`): removed the
  perspective floor grid (`_draw_grid` + dead `grid_offset`), the background merkaba deco
  (`_draw_structure`) and the wireframe distant props (`_draw_distant` + `_init_distant`), and
  the star sparkle cross-lines (now halo-only). Backdrop is pure space (nebula/bokeh/stars) —
  verified via `_cap8.gd` (`_g20_menu.png` / `_g20_play.png`), 0 parse errors, 300→286 lines.
  *Left in place for now:* entity wireframes (player ship, enemies, aegis hex) — these are the
  current art and get replaced by real meshes in G2.3–G2.5.
- [ ] **G2.1 Camera3D + World3D shell** (M effort) — add a `Camera3D` looking down the fixed
  arena plane; keep `_mouse_to_world` mapping mouse→plane through the real camera. Port the
  G1.3 director (look-ahead pan, zoom-punch, chrono dolly) onto real camera transforms. This is
  the foundation every later slice hangs on.
- [ ] **G2.2 Real floor + sky** (M effort) — a textured/emissive plane mesh receding to a true
  vanishing point + a skybox/gradient environment, replacing the 2-D floor. Fog + depth-of-field
  come free from the 3-D renderer (no more y→scale + alpha-haze hacks).
- [ ] **G2.3 Ship as a mesh** (M effort) — replace the player's canvas polyline with a
  `MeshInstance3D` (real normals + material), lit by scene lights. Keeps 2-D collision/aim.
- [ ] **G2.4 Enemies & bosses as meshes** (L effort) — icosahedron/dodecahedron/custom meshes for
  ico_spinner, chasers, merkaba, aegis, solstice; the G1.6 sigil rings become emissive 3-D
  geometry. Wireframes retire as meshes land.
- [ ] **G2.5 Lighting, bloom & materials** (M effort) — real emissive materials + WorldEnvironment
  bloom/glow (replaces fake glow rings), per-region light rigs, optional real-time shadows.
- [ ] **G2.6 Particles, bullets & trails in 3-D** (M effort) — `GPUParticles3D` for the effect
  pool; bullets/trails as 3-D geometry (retires the G1.4 2-D depth ribbon + `fx3d.gd` projection).
- [ ] **G2.7 HUD/overlay reconciliation** (S–M) — canvas HUD stays on top (correct), but banner /
  vignette / flash layers must sit above the 3-D viewport cleanly.

**Sequencing rule:** each slice ships behind a verified windowed capture snap before the next
begins (the `_cap*.gd` pattern). No big-bang rewrites. If any slice looks worse than the
wireframe it replaces, revert that slice.

- [ ] ~~**G2.1 Path C true 3-D** (or hybrid SubViewport environment)~~ — **superseded** by G2.1–G2.7 above.

---

## 4. Gameplay roadmap (still open)

### P0 — Quick wins
- [x] **Combo / kill-streak** — **DONE 2026-12-08.** Chain kills inside a 2.5s window build a multiplier (2x/3x/4x/5x at 5/10/20/35 kills); taking a hit breaks the chain. Score = base × mult; SFX pitch climbs with the chain; HUD shows a color-ramping multiplier chip + draining window bar. Verified: `_test_combo.gd`, 22/22 checks, plus a real-render HUD capture. (`main.gd` + `hud.gd` + `sfx.gd`)
- [x] **Wave archetypes** (G3.9) — director injects WALL GAUNTLET (4 breach walls + dart runners), SWARM (V formations + dart lines), NOVA STORM (vanguard barrage + golem at lvl 4) every ~18–28s of ambient drip (level 2+), no back-to-back repeats, boss appearance aborts the piece. Verified `_test_archetypes.gd` 24/24.
- [x] **Enemy behavior depth** — DONE 2026-12-09 (G4.1): prism striker (hold-and-burst), tetra bulwark (slow tank), hex skitter (dodge) + skitter echelon in swarm, striker anchor in nova storm. `tests/_test_behaviors.gd` 17/17

### P1 — Depth
- [ ] **Mods 5 → 10+** with loadout tradeoffs. Impact: med, Effort: M
- [ ] **Powerup tiers / rarity colors** (stacking, scaling). Impact: med, Effort: M
- [ ] **Dynamic music** — intensity layers on danger/boss state (biggest gap in audio). Impact: med–high, Effort: L

### P2 — Breadth
- [ ] Settings menu — **partial**: graphics toggles shipped 2026-12-08 (v5 item 4: bloom/nebulae/shake/particles/fps/fullscreen); still open: volumes + colorblind palettes — Effort: S
- [ ] Achievements / run stats screen
- [ ] New game+ / endless scaling
- [ ] New enemy types (torus, stellated forms)

---

## 5. Explicit asks, answered

**Easiest to enhance (S effort):** ~~Fx3d depth cues (G0.1) · post-processing (G0.3)~~ (done) · ~~combo system~~ (done) · ~~settings menu~~ (done) · more mods.

**Most impact:** Fx3d depth + face shading (G0.1/G0.2 — every entity upgrades at once) · combo (game feel) · wave archetypes (gameplay variety) · dynamic music (atmosphere).

**Focus first (cheapest × highest impact, no file collisions):**
1. ~~**G0.1 + G0.2**~~ — **DONE 2026-11-28** (`fx3d.gd`).
2. ~~**Combo / kill-streak**~~ — **DONE 2026-12-08** (`main.gd` + `hud.gd` + `sfx.gd`).
2a. **Wave archetypes / enemy behavior depth** — `main.gd` spawn section. **← current top pick**
3. ~~**G0.4 + the CA half of G0.3**~~ — **DONE 2026-12-08** (CA in the bullet-time shader;
   light dir unified upper-right across entities + background). **G0 is complete.**
4. **Wave archetypes** — `main.gd` spawn section. **← current top pick**
5. **G1 batch** (depth layers, reflections, camera) — unblocked, G0 is verified.

Workstream note: G0.1/G0.2/G0.4 live in `fx3d.gd`; combo + wave archetypes live in `main.gd` — they can be done in parallel or interleaved without collisions.

## 6. Verify — how testing is done (read before writing any test)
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
   `_test_combo`, `_test_behaviors`, `_test_archetypes`, `_test_pacing` (+ `_test_nebulae`,
   `_test_audio` when touching those areas). All green = ship.

# PART 4 — ROADMAP_v1.md (earliest roadmap)

# Sacred Geometry — Development Roadmap

_Last updated: 2026-11-28_

How to read this: **Maturity** = how fleshed out it is today (🟢 solid / 🟡 functional-but-thin / 🔴 stub).
**Impact** = how much it improves the game. **Effort** = S / M / L. Priority tiers are at the bottom.

---

## 1. System maturity matrix

| # | System | Maturity | Impact | Effort | Notes (grounded in code) |
|---|--------|----------|--------|--------|--------------------------|
| 1 | Player movement + weapon spread | 🟢 | High | S | `player.gd` 255L; multi-level spread, charge shot |
| 2 | Charge shot (Mega Man style) | 🟢 | Med | S | held-charge heavy blast, works |
| 3 | Shield + recharge | 🟢 | High | S | layered HP, Aegis 2× recharge |
| 4 | Lives + continues | 🟢 | High | S | base 3/3, continues prompt, autosave |
| 5 | Stamina / speed-boost | 🟡 | Med | S | SHIFT boost + regen; thin |
| 6 | Chrono / slow-mo | 🟡 | Med | M | meter drain/recharge; 3 upgrades; no tactical uses yet |
| 7 | XP / leveling (run) | 🟢 | High | S | level-ups unlock mods + scale stats |
| 8 | Score + high score | 🟢 | Low | S | present |
| 9 | Essence shards (run currency) | 🟢 | Med | S | collected, Gravity Well vacuum |
| 10 | Meta upgrades (12) | 🟢 | High | S | `meta.gd` 237L; shop, ranks, costs |
| 11 | Mods / equipment (3 slots) | 🟡 | Med | M | only 5 mods; unlock-by-level |
| 12 | Difficulty (E/N/H) | 🟢 | Med | S | just added; mults on HP/spawn/drop/essence/lives |
| 13 | Drops (7 powerup types) | 🟢 | Med | S | signature drops per enemy |
| 14 | Enemies (6 types) | 🟡 | High | M | great visuals (Fx3d); **behavior is thin** — mostly drift+home |
| 15 | **Boss** | 🔴 | **High** | **M** | 118L pretty shape; **no attack patterns, no phases** — just drifts |
| 16 | Wave design / escalation | 🟡 | High | M | linear spawn interval; types unlock at L2/3/4; no archetypes |
| 17 | Save / load / autosave | 🟢 | Med | S | slots + autosave |
| 18 | Juice (shake/hit-stop/flash/particles/banners) | 🟢 | High | S | solid; could push further |
| 19 | Music (procedural) | 🟡 | Med | L | static; no intensity layers |
| 20 | SFX (procedural) | 🟢 | Med | S | works |
| 21 | Background parallax | 🟢 | Low | S | scroller |
| 22 | Screens / UI (hangar/continue/gameover/HUD) | 🟢 | Med | S | complete |

**Read-out:** the meta/progression/juice scaffolding is strong. The two 🔴/🟡 combat-content rows — **Boss** and **Enemy behavior** — plus **Wave design** are where the game will feel empty first.

---

## 2. Priority tiers

### P0 — Quick wins (do first: high impact, small effort)
- [ ] **Kill-streak / combo system** — chain kills for score multiplier + juice (flash, SFX pitch). S effort, big feel bump.
- [ ] **Enemy behavior variety** — add 2–3 movement archetypes (sine-weave, strafe-burst, slow tank) to existing types. M effort.
- [ ] **Wave archetypes** — 3 set-piece wave flavors (wall gauntlet / swarm / nova storm) instead of pure linear spawn. M effort.
- [ ] **Boss: minimum viable combat** — 1 radial bullet pattern + 1 aimed spread, telegraphed. This alone fixes the "boss does nothing" hole. M effort.

### P1 — Core investment (the meat)
- [ ] **Boss phases** — 2–3 phases with distinct patterns, enrage at low HP, phase-transition telegraph + hit-stop. L effort.
- [ ] **Boss variety** — 2nd/3rd boss with different geometry + patterns, cycled per wave. L effort.
- [ ] **Wave director** — scripted escalation: intensity curve, mini-bosses, drop surges, difficulty-aware pacing. M–L effort.
- [ ] **Enemy AI depth** — targeting, dodge, formation behavior; sacred-geometry attack shapes (bullet patterns that mirror the enemy's shape). M effort.

### P2 — Depth & breadth
- [ ] **More mods** — 5 → 10+ with meaningful loadout tradeoffs. M effort.
- [ ] **Powerup tiers / stacking** — weapon/shield/energy scale up; rarity colors. M effort.
- [ ] **Chrono tactical uses** — slow-mo affects bullet speed, dodge windows, a "chrono burst" ability. M effort.
- [ ] **Dynamic music** — intensity layers that add/subtract with danger + boss state. L effort.
- [ ] **More meta upgrades** — new branches (e.g., start with a mod, double-drops, chrono start). S–M effort.

### P3 — Stretch / nice-to-have
- [ ] New enemy types (more platonic forms: icosahedron swarm, torus, etc.)
- [ ] Achievements / run stats screen
- [ ] Settings menu (audio vol, screen-shake toggle, colorblind palettes)
- [ ] New game+ / endless mode scaling

---

## 3. Workstreams (attack in parallel where the file sets don't collide)

| Stream | Systems touched | Files | Can batch with |
|--------|-----------------|-------|---------------|
| **A. Combat content** | Boss, enemy AI, wave director | `boss.gd`, `*_enemy.gd`, `main.gd` (spawn) | — (own the combat core) |
| **B. Juice & feedback** | combos, SFX, particles, shake | `main.gd`, `sfx.gd`, `hud.gd` | A (different funcs) |
| **C. Progression depth** | mods, powerups, upgrades | `meta.gd`, `powerup.gd`, `player.gd`, `hud.gd` | B |
| **D. Audio & presentation** | dynamic music, background | `music.gd`, `background*.gd` | C |

Suggested order: **A → B → C → D**, but B/C/D edits are largely independent of A and can be interleaved between combat passes.

---

## 4. Suggested next 3 tasks (start here)
1. **Boss: minimum viable combat** (P0) — radial + aimed patterns. Biggest single feel fix.
2. **Combo / kill-streak** (P0) — cheap, high payoff, feeds the score + juice.
3. **Enemy behavior variety** (P0) — 2–3 new movement archetypes so the field stops feeling uniform.

Each is a self-contained, testable unit. After these three, the game should feel dramatically more alive before we invest in boss phases + wave director.

# PART 5 — dec7sess.md (December 7 session)

# DEC 7 SESSION — Applying ROADMAP 6b→6e
# Paste-ready implementation state for the NEXT agent. Everything below was
# fully researched from the actual code (c:\wave-game) on Dec 7; no re-derivation
# needed, just apply the edits verbatim (or near-verbatim) and run the checks.

## Project facts (verified)
- Godot 4.7.2 stable, Vulkan Forward+, RTX 3090. Arena 1280x720.
- `run_game.bat` launches `C:\tools\Godot_v4.7.2-stable_win64.exe --path .`
- Files: main.gd (~1722 ln), world3d.gd (180), powerup.gd (113), fx3d.gd (977),
  boss.gd / boss_merkaba.gd / boss_aegis.gd (all have `var game`, `_enter_phase(p)`,
  `state == "telegraph"`/"dying", `phase`, `active`, `boss_name`, `dying_timer`/`death_timer`).
- `tools/gen_music.py` renders the 4 movement wavs via numpy+wave; helpers:
  f_midi, place_l, pad_scaled, pluck, bell, bass, kick, hat, snare, siren, render(track_fn, loop_s, path).
  Add new track fns + `render(...)` calls under `if __name__ == "__main__":`.
- main.gd music: `music_tracks[]`, `set_movement(idx, fade)` crossfades music_player/_b
  (region music lives there — DON'T touch those players for boss music), `duck_music(depth,dur)`
  dips the MUSIC bus, MUSIC_VOL=-7.0, MUSIC_FADE=2.5. `AudioBus.MUSIC_BUS`.
- main.gd `_init_music_tracks()` at ~990; `sync_region()` at ~978.
- Boss trigger in main.gd ~1451: `match boss_count % 3:` 1=BOSS_SOLSTICE 2=BOSS_MERKABA _=BOSS_AEGIS,
  then `boss.game = self` (~1462), WARNING banner ~1472.
- Boss kill/cleanup ~1609-1641: `if not boss.active:` -> `boss.queue_free(); boss = null`,
  region crossfade + `set_movement(mov)` + `duck_music(-9.0, 2.4)` happen here (~1631-1641).
- Per-frame game logic block ~1330-1352 handles `chrono_blend` easing, `time_scale`, `acc`;
  fixed-step updates run in a loop after `acc` consumption. `world3d` is the Node3D backdrop
  (SubViewport layer, declared ~986, setup `_setup_world3d()` ~1026, `world3d.set_region()` calls
  at ~983 and ~1635). `player.is_boosting` (player.gd:39) and `player.vel` (player.gd:8) exist.
- fx3d.gd key statics: `sierp(c, center, size, spin, facing, hue, sat, val, width, glow, face_alpha=0.6,
  hue_step=0.11, depth=2)` (line 443), `color_hue` (511), `color_sat` (530), `chroma` (563),
  `dart_proj` convention: `z = maxf(rv.z + persp, 0.4); center + Vector2(rv.x, rv.y) * (size / z)`
  (292), `sacred_ring` (878), `_rotX/_rotY` helpers exist.
- powerup.gd: `update()` currently does `timer += 0.1` — BUG: update() runs on the fixed 1/60
  step so powerup time advances 6x real time (the "rotation spiking" bug).
- Capture harness pattern: _cap10.gd (extends SceneTree, opens 1920x1080, saves PNGs).
  Parse check: `C:\tools\Godot_v4.7.2-stable_win64.exe --path . --headless --quit` (watch stderr).

## APPLY ORDER: 6e -> 6b -> 6d -> 6c (music render last)

---
## 6e — Powerup geometry polish (powerup.gd only)
1. `timer += 0.1`  ->  `timer += 1.0 / 60.0`  (kills the 6x spin bug).
2. Slower spins + fix the sierpinski facing bug (apex was whipped by t*0.9 as FACING):
```gdscript
	match type:
		"weapon":
			Fx3d.dart(self, cc, 13.0, t * 1.05, sin(t * 0.7) * 0.35, 0.0, c, 1.6, 0.55)
		"shield":
			Fx3d.ico(self, cc, 9.5, t * 0.55, t * 0.8, 0.0, c, 1.5, 0.5, 0.0)
		"invincible":
			Fx3d.merkaba(self, cc, 12.0, t * 0.5, t * 0.72, t * 0.25, c, Color(1.0, 1.0, 1.0), 1.5, 0.55, 0.0)
		"speed":
			Fx3d.stellated(self, cc, 7.0, t * 0.42, t * 0.78, t * 0.3, c, 1.6, 0.6, 0.0)
		"xp":
			Fx3d.octa(self, cc, 12.0, t * 0.62, t * 0.9, 0.0, c, 1.6, 0.5, 0.0)
		"health":
			Fx3d.tetra(self, cc, 13.0, t * 0.52, t * 0.75, 0.0, c, 1.7, 0.5, 0.0)
		"energy":
			Fx3d.sierp(self, cc, 12.0, t * 0.38, PI / 2.0, Fx3d.color_hue(c), 0.55, 1.0, 1.3, 0.45, 0.55, 0.05, 1)
		"stamina":
			Fx3d.poly(self, _CUBE, cc, 10.0, t * 0.55, t * 0.85, t * 0.22, c, 1.6, 0.5, 0.0)
		_:
			Fx3d.octa(self, cc, 12.0, t * 0.6, t * 0.9, 0.0, c, 1.6, 0.5, 0.0)
```
Note: `persp = 0.0` = orthographic for the small solids -> the perspective denominator
can never blow up -> no deformation spikes ever. `dart` keeps its perspective (big shape).
sierp is already orthographic internally; its 5th arg is FACING (was wrongly t*0.9).

---
## 6b — Living backdrop (world3d.gd + main.gd hook)
world3d.gd — add members after `var t := 0.0`:
```gdscript
var vel := Vector2.ZERO      # ship velocity (main sets each frame)
var focus := 0.0             # 0..1 boss-approach dim/pull-in (eased)
var warp := 0.0              # 0..1 chrono/boost streak intensity (eased)
var sway := Vector2.ZERO     # eased parallax lean
var pulse := 0.0             # wave-transition pulse (decays)
```
Replace `_process` camera+nebula section with:
```gdscript
func _process(delta: float) -> void:
	t += delta
	# reactive easing toward main-driven targets
	sway = sway.lerp(-vel * 0.012, delta * 2.5)
	focus = lerpf(focus, _focus_t, delta * 1.6)
	warp = lerpf(warp, _warp_t, delta * 5.0)
	pulse = maxf(pulse - delta * 1.8, 0.0)
	# camera: drift + reactive lean + warp FOV kick + boss pull-in + transition pulse
	cam.position = Vector3(sin(t * 0.05) * 7.0 + sway.x, cos(t * 0.041) * 5.0 + sway.y,
			10.0 - warp * 2.2 - focus * 1.4 + pulse * 1.6)
	cam.fov = 70.0 + warp * 9.0 - focus * 5.0 + pulse * 5.0
	cam.rotation_degrees = Vector3(sin(t * 0.031) * 1.4, cos(t * 0.026) * 1.4,
			sin(t * 0.019) * 0.7 - sway.x * 0.04)
	nebs[0].rotate_z(delta * 0.020)    # was 0.008 — swirl you can actually see
	nebs[1].rotate_z(-delta * 0.030)   # was 0.013
	nebs[0].rotation = nebs[0].rotation   # (keep) 
	... (keep the xfade block verbatim) ...
	if region_idx >= 0:
		var breathe := 1.0 + 0.02 * sin(t * 0.23)
		for k in nebs.size():
			(nebs[k].material_override as StandardMaterial3D).albedo_color.a = \
				NEB_A[k] * xfade * (1.0 - focus * 0.45) * breathe
```
Also add eased target fields `_focus_t := 0.0`, `_warp_t := 0.0` (public setters set both):
```gdscript
func set_mood(ship_vel: Vector2, is_boss: bool, warp_t: float) -> void:
	vel = ship_vel
	_focus_t = 1.0 if is_boss else 0.0
	_warp_t = warp_t

func pulse_stars(amt: float = 1.0) -> void:
	pulse = amt
```
NOTE: the alpha line above REPLACES the old final alpha loop (`NEB_A[k] * xfade`).
main.gd — in the per-frame (NOT fixed-step) section, next to the chrono_blend easing
(~line 1346-1352, inside `_process`), add:
```gdscript
	if world3d != null:
		world3d.set_mood(player.vel if player else Vector2.ZERO, boss != null,
				maxf(chrono_blend, 1.0 if (player and player.is_boosting) else 0.0))
```
And on region change (both places that call `world3d.set_region(...)`, ~983 and ~1635)
add `world3d.pulse_stars(1.0)` right after. On boss WARNING banner (~1472) also
`world3d.pulse_stars(0.6)`.

---
## 6d — Orbiting 3-D chroma rings v2 (fx3d.gd + 3 boss scripts)
fx3d.gd — add new static (near sacred_ring, line ~878):
```gdscript
# True 3-D orbit ring: unit circle tilted about X by `tilt`, precessing about Y by
# `spin`, perspective-projected, segments depth-sorted far->near, per-segment hue
# stepping around the loop (chroma). Optional star modulation (points>2) for the
# aegis pentagonal vibe. Because it is depth-sorted it visibly passes in front of
# and behind whatever is drawn first — the "flat 2-D line" tell is gone.
static func orbit_ring(c: CanvasItem, center: Vector2, radius: float, spin: float,
		tilt: float, hue: float, sat: float, val: float, width: float, glow: float,
		segments: int = 48, points: int = 0, persp: float = 2.8) -> void:
	var pts: Array = []
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var r := radius
		if points > 2:
			# star modulation: radius dips toward the inner radius at half-steps
			var m := cos(float(points) * a * 0.5)
			r = radius * lerpf(0.82, 1.0, 0.5 + 0.5 * m)
		var v := Vector3(cos(a) * r, 0.0, sin(a) * r)          # ring in XZ plane
		v = _rotX(v, tilt)                                      # lean toward camera
		var cy := cos(spin)
		var sy := sin(spin)
		v = Vector3(v.x * cy - v.z * sy, v.y, v.x * sy + v.z * cy)  # precess about Y
		pts.append({"p": center + Vector2(v.x, v.y) * (persp / maxf(persp - v.z, 0.4)) * (radius / radius),
				"z": v.z, "i": i})
	# depth sort: far segments first so near ones paint over them
	var order := pts.duplicate()
	order.sort_custom(func(p, q): return float(p["z"]) < float(q["z"]))
	for seg in range(order.size()):
		var A := order[seg]
		var B := order[(seg + 1) % order.size()]
		var d := clampf(0.5 + float(A["z"]) / (radius * 2.0), 0.0, 1.0)  # 0 far -> 1 near
		var hcol := Color.from_hsv(fposmod(hue + float(A["i"]) / float(order.size()) * 0.18, 1.0), sat, val)
		var w := width * lerpf(0.55, 1.35, d)
		var gc := hcol
		gc.a = glow * lerpf(0.25, 0.75, d)
		c.draw_line(A["p"], B["p"], gc, w + 3.5)
		var mc := hcol
		mc.a = lerpf(0.35, 0.95, d)
		c.draw_line(A["p"], B["p"], mc, w)
```
(If `_rotX` is private/unavailable at that point, inline: `Vector3(v.x, v.y*cos - v.z*sin, v.y*sin + v.z*cos)`.)
Boss wiring — REPLACE the flat sacred_ring lines:
- boss.gd (_draw, the 3 `Fx3d.sacred_ring` lines ~235-237) → keep FLOWER as a small inner
  rosette, replace STAR+HEXAGRAM with:
```gdscript
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.22 * rx, t * 0.7, 1.1, hue, minf(0.85, sat * 1.2), 1.0, 1.6, ra, 56, 12)
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.0 * rx, -t * 0.95 + 1.2, -0.9, fposmod(hue + 0.45, 1.0), minf(0.8, sat * 1.1), 1.0, 1.3, ra * 0.9, 48, 6)
	Fx3d.sacred_ring(self, Vector2.ZERO, R * 0.74 * rx, t * 0.18, base_col, Fx3d.Sacred.FLOWER, 1.0, ra * 0.65)
```
- boss_merkaba.gd (~220-222) → replace twin hexagrams with two tilted orbit rings,
  keep the flower:
```gdscript
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.2 * mx, t * 0.85, 1.25, hue, minf(0.9, sat * 1.3), 1.0, 1.6, ma, 56, 6)
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.2 * mx, -t * 0.7 + 2.0, -1.15, fposmod(hue + 0.5, 1.0), minf(0.9, sat * 1.2), 1.0, 1.3, ma * 0.75, 56, 6)
	Fx3d.sacred_ring(self, Vector2.ZERO, R * 0.78 * mx, -t * 0.2, base_col, Fx3d.Sacred.FLOWER, 1.0, ma * 0.6)
```
- boss_aegis.gd (~236-238) → 10-point star-modulated orbit ring:
```gdscript
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.22 * ax, -t * 0.6, 1.15, hue, minf(0.85, sat * 1.2), 1.0, 1.6, aa, 60, 10)
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.0 * ax, t * 0.8, -1.0, fposmod(hue + 0.4, 1.0), minf(0.8, sat * 1.1), 1.0, 1.3, aa * 0.85, 52, 5)
	Fx3d.sacred_ring(self, Vector2.ZERO, R * 0.72 * ax, -t * 0.2, base_col, Fx3d.Sacred.FLOWER, 1.0, aa * 0.6)
```
Telegraph spin-up: multiply the spin argument by `(1.0 + telegraph_glow * 1.5)` style factor
(the glow vars already exist in each _draw). Hue argument = the `hue` var already computed
in each script.

---
## 6c — Epic per-boss music (tools/gen_music.py + main.gd)
gen_music.py — append 3 boss leitmotifs (SAME loop length per boss so phase crossfade
a->b is beat-clean). Design: phase-1 ("a") = driving bass + kick + hat only;
phase-2/3 ("b") = full kit + lead riff/arp + siren stabs. Bosses:
- Solstice: 138 BPM, D harmonic minor (D Eb F# G A Bb C), octatonic-ish lead plucks.
- Merkaba: 152 BPM, E Phrygian (E F G A B C D), 16th-note arp + siren sweeps.
- Aegis: 144 BPM, C minor pentatonic epic, half-time heavy kick/snare.
Each rendered twice: `boss_{1,2,3}_a.wav`, `boss_{1,2,3}_b.wav`, e.g.
`render(boss1_a, 8 * 4 * 60 / 138.0, r"C:\wave-game\assets\music\boss_1_a.wav")`.
Reuse existing helpers (bass, kick, hat, snare, pluck, bell, siren, pad_scaled).
Then run: `python tools/gen_music.py` (renders movements too — fine, they are identical
regenerations; or comment the 4 movement renders out to be safe).

main.gd — boss music manager (near set_movement ~1004). Uses TWO DEDICATED players so it
never fights the region crossfade:
```gdscript
var music_boss_a: AudioStreamPlayer
var music_boss_b: AudioStreamPlayer
var music_boss_active := 0     # 0 = a, 1 = b
var boss_music_idx := -1
var boss_tween: Tween

func _init_boss_music_players() -> void:
	music_boss_a = AudioStreamPlayer.new()
	music_boss_b = AudioStreamPlayer.new()
	for p in [music_boss_a, music_boss_b]:
		p.bus = AudioBus.MUSIC_BUS
		p.volume_db = -60.0
		add_child(p)

func start_boss_music(boss_idx: int) -> void:   # boss_idx 1..3
	if not music_on:
		return
	if boss_music_idx >= 0:
		stop_boss_music()
	boss_music_idx = boss_idx
	music_boss_active = 0
	var st: AudioStreamWAV = Music.load_wav("res://assets/music/boss_%d_a.wav" % boss_idx)
	if st == null:
		return
	music_boss_a.stream = st
	music_boss_a.play()
	music_boss_a.volume_db = -60.0
	music_boss_a.volume_db = MUSIC_VOL
	duck_music(-7.0, 1.2)

func boss_phase_music(phase: int) -> void:
	if boss_music_idx < 0:
		return
	var nxt := music_boss_b if music_boss_active == 0 else music_boss_a
	var cur := music_boss_a if music_boss_active == 0 else music_boss_b
	var st: AudioStreamWAV = Music.load_wav("res://assets/music/boss_%d_%s.wav" % [boss_music_idx, "b" if phase >= 2 else "a"])
	if st == null:
		return
	nxt.stream = st
	nxt.volume_db = -60.0
	nxt.play(0)
	if boss_tween != null and boss_tween.is_valid():
		boss_tween.kill()
	boss_tween = create_tween()
	boss_tween.set_parallel(true)
	boss_tween.tween_property(cur, "volume_db", -60.0, 0.5)
	boss_tween.tween_property(nxt, "volume_db", MUSIC_VOL, 0.5)
	music_boss_active = 1 - music_boss_active

func stop_boss_music() -> void:
	if boss_music_idx < 0:
		return
	boss_music_idx = -1
	if boss_tween != null and boss_tween.is_valid():
		boss_tween.kill()
	boss_tween = create_tween()
	boss_tween.set_parallel(true)
	boss_tween.tween_property(music_boss_a, "volume_db", -60.0, 1.2)
	boss_tween.tween_property(music_boss_b, "volume_db", -60.0, 1.2)
```
Hooks in main.gd:
1. `_ready` (next to music_player setup ~171-183): `_init_boss_music_players()`.
2. Boss trigger (~1470, after `play_sound("level_up")` / before WARNING banner):
   `start_boss_music(((boss_count - 1) % 3) + 1)`   # boss_count was just ++; match used boss_count % 3
3. Each boss `_enter_phase(p)` (boss.gd ~69, boss_merkaba.gd ~69, boss_aegis.gd ~71) —
   append inside, after phase logic:
```gdscript
	if game != null and game.has_method("boss_phase_music"):
		game.boss_phase_music(p)
```
4. Boss death (~1611, inside `if not boss.active:` before `boss.queue_free()`):
   `stop_boss_music()`  (region music un-ducks naturally via duck expiry; optionally
   add `duck_music(-3.0, 1.5)` for a swell-back).
5. `_end_game` / menu paths that stop region music (~676-680) should also stop boss:
   `if music_boss_a: music_boss_a.stop()` etc.

---
## Verification checklist (next agent)
1. Parse check: `C:\tools\Godot_v4.7.2-stable_win64.exe --path . --headless --quit 2> _err.txt` — must be empty.
2. Run `python tools/gen_music.py`, confirm 6 new wavs in assets/music/.
3. Capture: reuse _cap10.gd pattern (1920x1080) to grab menu + play + boss frames.
4. Check ROADMAP.md rows 6b-6e -> ✅ and update SESSION.md.
5. Manual-feel checks: powerup spins calm (no spikes); nebula swirl visible; boss rings pass
   in front/behind core; boss music ducks region music and intensifies on phase change.

## Notes / gotchas
- main.gd `_process` is render-rate; the fixed-step game loop is a separate accumulator
  (~1352). world3d hooks belong in `_process` (visual only).
- `boss_count` is already incremented BEFORE the match on boss identity: 1%3=solstice etc.
  For audio index use `((boss_count - 1) % 3) + 1` to match solstice=1.
- powerup `_draw()` bob `off := sin(timer) * 5.0` also calms down with the 1/60 fix.
- orbit_ring persp: `persp / maxf(persp - v.z, 0.4)` gives >1 scale near, <1 far (camera at +persp).
- `Music.load_wav` is static in music.gd.
- Do not reorder region crossfade block in world3d._process when editing.

## Part 3 — RESUME HERE detail pruned at session close (was SESSION.md lines 266-478, pre-b0acbe3)
_Pruned 2026-12-14 when SESSION.md was condensed; N8b/N9 shipped detail kept here for digs._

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

