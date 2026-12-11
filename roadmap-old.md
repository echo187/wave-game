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
