# Sacred Geometry — Development Roadmap (v18 — 2026-12-14, adds §3b brainstorm backlog)

> **START HERE (next session):** SESSION.md (RESUME HERE), then §2 evaluation matrix,
> §3 quick-win shortlist, §3b brainstorm backlog (N1–N10). Plan: walk systems 1–37 one
> at a time, polish + enhance each; then work §3b phases A→B→C.

How to read: **C/E** = effort (S/M/L) · **I/W** = impact (H/M/L/HIGH/MED/LOW) · 🟢 solid / 🟡 thin / 🔴 gap.
**This file is the live roadmap** (~10 KB — safe to read whole). All superseded sections,
handoffs and earlier roadmap versions live in `docs/HISTORY.md` (history digs only).

---

## 1. System census (1–37) — current state (2026-12-14)

### Tier 0 — Foundation (5)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 1 | Autoloads (Game, Meta, Controls) | `project.godot` | 🟢 | R7 added Controls |
| 2 | Save/load/autosave (3 slots + autosave) | `meta.gd` | 🟢 | **B7**: `SAVE_VER` stamping, `_migrate()` chain, too-new refusal (no half-loads), corruption messaging. **#2 (2026-12-16)**: last-good backup copy (`<file>.bak`, kept before overwriting a readable save); a corrupt main falls back to the backup (toast + `(BACKUP)` slot tag), too-new stays refused, delete removes both (`_test_savebackup.gd`) |
| 3 | Key/mouse remapping | `controls.gd`, `keybinds.json` | 🟢 | R7: 17-action table, capture mode, conflict auto-swap, slot-based secondary binds (TAB/wheel/ADD NEW/RMB-clear). **#3+#6 (2026-12-16)**: gamepad bindings — `K_PAD` buttons + `K_AXIS` stick/trigger directions, pad defaults appended as alternates (stick move, RT fire, LT shield, A confirm/thruster, B back, START pause...), pad events in menus/cards/capture, keybinds v5 migration (`_test_gamepad.gd`) |
| 4 | Settings (graphics + audio) | `main.gd`, settings.json | 🟢 | bloom/shake/particles/nebula/FPS-limit/fullscreen + **B2 volume sliders** (master/music/sfx, quadratic taper `_vol_db()`, wraps to mute, persisted) |
| 5 | Headless test harnesses | `tests/` | 🟢 | 77 `-s` suites + `_test_driver.gd` probe (78 files) + windowed capture scripts (`docs/CAPTURE_HARNESSES.md`); single sweep runner `py tools/sweep.py` (per-suite timeout + summary, ~3 min); known rare flake: `_test_shield` deflect |

### Tier 1 — Player & core combat (9)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 6 | Movement, dash, facing, afterimages | `player.gd` | 🟢 | remapped via Controls; gamepad left stick + d-pad move (#3+#6); sprint nearly free (backlog) |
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
| 16 | Bosses ×8 (3 phases × 4 patterns) | `boss_base.gd`, `boss_*.gd` | 🟢 | R8: 3 legacy + hydra/titan/prism/choir/monolith; fuel drops; `_test_r8_bosses.gd`. **#16 (2026-12-16)**: NG+ boss affixes — from NG+1 every spawned boss rolls 1–3 affixes (`Game.BOSS_AFFIXES`: FRENZY faster attacks, ARMORED −30% damage taken, VITAL +35% hp, HASTE shorter wind-up), shown in the entrance banner + boss bar (`_test_bossaffixes.gd`) |
| 17 | Wave/spawn director + boss cadence | `main.gd`, `background.gd` | 🟢 | escort rule, double-boss ~stage 10; **L1**: `REGION_BIAS` 0.7–1.45× ambient-pool multipliers per region (locked kinds unaffected); `_sync_region()` shared by primary+duo boss paths |
| 18 | Set-piece vocabulary ×10 | `spawn_director.gd`, `main.gd` | 🟢 | **B4+B4b**: pincer, clockwork (L4+ gated), essence rain (2× shards), duel (solo elite challenger); tempo: post-piece cooldown shrinks 60 steps/level past L2 (floor ≈13 s). **#18 (2026-12-16)**: +`ambush_warp` (two interior warp rings + chaser pincer, violet landing flash), +`mini_rush` (19 fast ships in 136 frames), +`cache_vault` (L4+; bulwark doors + golem core always drop) |
| 19 | Enemy bullets | `enemy_bullet.gd` | 🟢 | **2026-12-16**: enemy shots are shootable — a player bolt that sweeps into one pops it (charge/pierce bolts keep flying; `_test_shootbullets.gd`) |

### Tier 3 — Economy & progression (5)
| # | System | Files | State | Notes |
|---|---|---|---|---|
| 20 | Essence shards + gravity well | `essence_shard.gd`, `meta.gd` | 🟢 | R4 rebalance; **F5**: pickup 66→48 reg px |
| 21 | Powerup drops ×8 + rarity tiers | `powerup.gd` | 🟢 | **B1 (2026-12-13)**: tiers 0–3 (`TIER_MULT [1,2,3,5]`), `_roll_tier()` baseline 8% rare / 22% uncommon, epic caller-supplied (signature/resource 4%/elite 10%/main boss guaranteed ≥rank 3), per-type caps, tier-tinted proxy + pulsing ring + toast |
| 22 | Meta upgrades ×12 + shop | `meta.gd` | 🟢 | R4: squared costs, extended ranks, essence-continue sink |
| 23 | Score / high score / records | `main.gd`, `hud.gd`, `records.gd` | 🟢 | R3 corruption fix; **B8**: run stats + achievements |
| 24 | Difficulty E/N/H + Hyper + Overclock | `game_constants.gd` | 🟢 | **#24 (2026-12-16)**: Overclock tokens sink — ARSENAL buy (250 essence, cap 3), armed + spent at run start, stacks difficulty mults for +essence gain |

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
| 36 | Singularity black hole powerup | `blackhole.gd` (84 L, self-driven) | 🟢 | "hole" drop, pull r=300, collapses ~2.2 s, consumes ships+bullets; **unfolds AT THE SHIP** on grab (was at the drop point — died unused); flee-AI + hole/hole_collapse sfx |
| 37 | Tutorial hint system | `main.gd` TUT_CARDS, `hud.gd`, `meta.tut_seen` | 🟢 | one-time cards (thruster/weapon/energy/fuel/nuke/hole), world freezes while up, key-only dismiss + 0.8 s grace; **on/off is a first-card question at game start** + SETTINGS row; compact cards below the banner zone. **#37 polish v1 (2026-12-16)**: slide/fade in + fade out (`tut_anim`), `HINT n OF m` counter, keycap glyphs for `{action}` tokens, HINTS re-read screen on the title (`menu_mode "hints"`), queued cards wait for no boss/warp, re-trigger after 2 wipes on the same wave (`_test_tutorial.gd`) |

Superseded: the pre-2026-12-13 29-row census (kept in git history); ghost replay parked (needs deterministic sim, B9); parked ideas: level-completion transition, boss-weapon sigil drops; D2 live playtest sign-off open.

## 2. System evaluation & enhancement matrix (v17, 2026-12-14)

Walk 1–37 one at a time. **Complexity** = cost to safely *change* the system:
`S` = small/self-contained · `M` = multi-file or state-touching · `H` = big file
(main.gd 3,924 / world3d.gd 2,590 / hud.gd 1,774) or perf-sensitive.
Enhancements are tagged **[E = effort S/M/L · I = impact H/M/L]**; ★ = quick win.

### Tier 0 — Foundation
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 1 | Autoloads | S (global) | ~~save-watchdog / crash-safe restore~~ **DONE (2026-12-16)**: atomic saves (`.tmp` + rename, `Meta._write_atomic`), `Meta.boot_watchdog()` heals a corrupt main save from its backup + removes stale `.tmp` at launch · ~~autoload config validation at boot~~ **DONE**: `main.validate_autoloads()` checks Game/Meta/Controls tables at launch (`_test_bootcheck.gd`) |
| 2 | Save/load + migration | M | ~~rotating backup slot (last-good copy)~~ **DONE (2026-12-16)**: `.bak` copy before overwrite, corrupt-main fallback with toast + `(BACKUP)` tag, delete removes both (`_test_savebackup.gd`) · ~~corruption diff report on load~~ **DONE (2026-12-16)**: `Meta.diagnose_save()` structural findings + `Meta.last_load_report`, load toast "N ISSUE(S) REPAIRED" (`_test_bootcheck.gd`) |
| 3 | Remapping / controls | M | ~~gamepad bind pass~~ **DONE v1 (2026-12-16)**: pad buttons + axis directions in Controls, default pad map, capture accepts pad, v5 migration (`_test_gamepad.gd`) · ~~input-profile presets~~ **DONE (2026-12-16)**: `Controls.apply_preset()` mouse_kb / keyboard / pad (reorders bindings only, never drops one), SETTINGS row INPUT PROFILE, `profile` field in keybinds.json (`_test_profile.gd`) |
| 4 | Settings (graphics+audio) | M (UI in `settings_ui.gd`) | ~~extract settings UI into its own script~~ **DONE (2026-12-16)**: `settings_ui.gd` owns model + persistence + overlay drawing (main forwards the old property/method names) · ~~remember per-monitor fullscreen bounds~~ **DONE**: `monitor_bounds` in settings.json, restored when leaving fullscreen (`_test_windowbounds.gd`) |
| 5 | Test harnesses (71 suites + probe) | S | ~~single runner script w/ per-suite timeout + summary line~~ **DONE (2026-12-16)**: `tools/sweep.py` (`py tools/sweep.py [filter] [--timeout N] [--list]`) · ~~capture-harness registry doc~~ **DONE**: `docs/CAPTURE_HARNESSES.md` |

### Tier 1 — Player & core combat
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 6 | Movement / dash | M–H (core feel) | ~~input buffering + coyote-time polish~~ **DONE (2026-12-16)**: thruster-chain input buffer (`thrust_buf`, `BUFFER_FRAMES` 9, main re-tries via `take_buffered_thrust()` + shared `_apply_thruster_event`) and coyote slam window (`coyote_t`, `COYOTE_FRAMES` 6 after touchdown; `try_slam` allows it); `_test_movefeel.gd` · ~~gamepad move (pairs #3)~~ **DONE v1 (2026-12-16)**: left stick + d-pad on the existing Controls actions · ~~8-way dash aim indicator~~ **DONE (2026-12-16)**: while boosting, 8 ticks ring the hull and the active move octant lights amber with an arrowhead (`player.octant_index`, `dash_indicator`, `_draw_dash_indicator`; visual only; controls PAGE boost blurb updated; `_test_dashaim.gd`) |
| 7 | Weapons (4 modes + charge) | H | ~~weapon mastery XP per run~~ **DONE (2026-12-16)**: per-run xp per weapon track (`blaster` + 8 boss weapons) from damage dealt -> rank 0–3 at 50/150/350 xp (`Game.MASTERY_XP`), +8% damage per rank on taps, charge shots and charge volleys, rank-up toast + chime, rides saves junk-tolerantly; `_test_mastery.gd` · ~~alt-fire variants (burst/charge mods)~~ **DONE (2026-12-16)**: two new level-up run buffs in `Game.LEVEL_BUFFS` (pool 6 -> 8) — BURST MOD (`burst`: every 3rd primary tap `roll_burst_tap()` fires a fan of 3 + stacks bolts, `BURST_SPREAD` 0.14, `hyper` at weapon lvl 3) and CHARGE MOD (`charge_mod`: `charge_speed_mult()` +25%/stack on primary charge + secondary meter); stacks survive recompute + rides saves; `_test_altfire.gd` · ~~per-weapon muzzle FX pass~~ **DONE (2026-12-16)**: `Game.MUZZLE_FX` table (blaster + 8 boss weapons: hue color, sparks, forward cone, ring radii, floor flash, shake, distinct per weapon) + `Game.muzzle_fx(id)` fallback; `main._muzzle_fx(wid, a, fx_scale)` used by `shoot()` (blaster, x1), `fire_secondary()` (weapon profile, x1), `fire_secondary_charge()` (x1.6) and `fire_charge()` (blaster x1.8); `_test_muzzlefx.gd` — **#7 CLOSED** |
| 8 | Dual shields | M | **perfect-deflect parry**: deflect inside the flash window reflects enemy bullets [M·H]★ · ~~shield-break slow-mo beat~~ **DONE (2026-12-16)**: hit that empties the last shield layer (AEGIS/overshield) or deflector burn-out to 0 -> `_shield_break_beat()` gives a free 0.45 s slow-mo beat at 0.35 world speed (`Game.BREAK_SLOWMO_DUR`/`BREAK_SLOWMO_SCALE`, `slowmo_target()`, bullet-time blend included, chrono meter untouched); `_test_shieldbreak.gd` — **#8 CLOSED** |
| 9 | Stamina | S | regen-rank meta upgrade (ties #22) [S·M] |
| 10 | Chrono bullet-time | M | kill-streak refunds drain [S·M] · time-trail visuals [S·L] |
| 11 | Phantom phase shift | M–H | near-miss phase meter (graze to bank charges) [M·M] · phantom volley aim upgrade [M·M] |
| 12 | XP / leveling | S | ~~**level-up choice card**~~ **DONE 2026-12-15**: pause + pick 1 of 3 run buffs (6-buff `LEVEL_BUFFS` pool, stacks, per-run, saved; `_test_levelup.gd`) [M·H]★ |
| 13 | Mods (12) | M (data-driven) | synergy tags + tooltip matrix [S·M] · rare 4th-slot mod drop [M·M] |
| 14 | Lives / continues | S–M | last-life adrenaline aura (slight slow + dmg boost) [M·M] |

### Tier 2 — Enemies & director
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 15 | Enemy archetypes ×10 | **S each** (70–135 L scripts, proven G4.1 pattern) | new archetypes: zigzagger / miner (lays mines) / shield-bearer [S·H]★ each · elite tinted variants w/ affix [M·H] |
| 16 | Bosses ×8 | M each (boss_base 311 + ~120/script) | ~~NG+ boss affixes~~ **DONE v1 (2026-12-16)**: 4 affixes in `Game.BOSS_AFFIXES` + `BossBase` hooks (frenzy/armored/vital/haste), count 1/2/3 by NG+ tier, banner + boss bar tags, `_test_bossaffixes.gd` · death cinematic beat (0.3 s slow-mo + shard burst) [S·M] · name-card on entrance [S·M] |
| 17 | Wave director | M (spawn_director 201 + main glue) | soft dynamic difficulty band (rubber-banding) [M·M] · pacing debug overlay [S·L] |
| 18 | Set pieces ×10 | S–M (table-driven rows) | ~~new pieces: ambush-warp / mini-rush / cache-vault~~ **DONE (2026-12-16)**: `ambush_warp` (L2+, interior warp rings + violet flash), `mini_rush` (L2+, short fast stream), `cache_vault` (L4+, guaranteed drops from bulwark doors + golem core); `_test_setpieces.gd` |
| 19 | Enemy bullets | S | reflectable bullets (pairs #8 parry) [M·H] · Hyper density patterns [M·M] |

### Tier 3 — Economy & progression
| # | System | Cx | Enhancements [E·I] |
|---|---|---|---|
| 20 | Essence shards | S (91 L) | magnet-radius meta rank [S·M] · pickup streak bonus [S·M] |
| 21 | Powerup drops ×9 | S–M (201 L, tiered) | new types: orbital drone / static field [S·M] each · tier visual variants [S·L] |
| 22 | Meta shop ×12 + ARSENAL | M (hud.gd) | rotating stock / sale rows [S–M·M–L] · slot-locker for favorite builds [M·M] |
| 23 | Score / records / stats | S (207 L) | end-of-run summary screen w/ sparkline [M·M] · PB toast [S·L] |
| 24 | Difficulty / Hyper / Overclock | M | ~~overclock essence sink~~ **DONE (2026-12-16)**: Overclock tokens (buy 250 essence, cap 3; each armed token +15% foe hp, +8% foe speed, +6% bullet speed, ×0.92 spawn interval, +5% player speed, +25% essence) · custom challenge rules [L·M] |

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
| 37 | Tutorial hints | M (hud draw + save) | ~~polish batch~~ **DONE v1 (2026-12-16)**: slide/fade in + fade out, `HINT n OF m` counter, keycap glyphs, HINTS re-read screen, queued cards wait out bosses/warps, re-trigger after 2 wipes on the same wave; toggle = first-card question + SETTINGS row (`_test_tutorial.gd`) |

## 3. Quick-win shortlist (cheap × high impact) — suggested walk order

1. ~~**#36 black hole**~~ — **DONE** (flee-struggle AI w/ wobble gating, hole/hole_collapse sfx, `_test_blackhole.gd` 14 checks, 023bb9b; later anchored at the ship, 38059a6)
2. ~~**#15 archetypes**~~ — **DONE** (MineMiner e610881, ShieldBearer + Zigzagger 8d43508)
3. ~~**#8 parry**~~ — **DONE** (RMB raise-flash 12-step window catches free + reflects, 6683064)
4. ~~**#12 level-up choice card**~~ — **DONE v1** (2026-12-15): pause + pick 1 of 3 run buffs (power/swift/aegis/chrono/stamina/vital; stack, per-run, rides saves; `_test_levelup.gd`, sweep 61/61) [M·H]
5. ~~**#24 overclock sink**~~ — **DONE** (2026-12-16): Overclock tokens bought in ARSENAL, armed + spent at next run start, stacking difficulty mults for +essence gain (closes the open-economy loop); `_test_overclock.gd`, sweep 62/62 [M·H]
6. ~~**#37 tutorial polish batch**~~ — **DONE v1** (2026-12-16): toggle = first-card question (deb8eb9/6d8fbb4); + slide/fade anims, `HINT n OF m` counter, keycap glyphs, HINTS re-read screen on the title, card pacing (waits out boss/warp), re-trigger after 2 wipes on the same wave; `_test_tutorial.gd`, sweep 68/68
7. ~~**#18 set pieces ×3**~~ — **DONE** (2026-12-16): `ambush_warp`, `mini_rush`, `cache_vault` added to `spawn_director.gd` tables/pool + `main._setpiece_spawn` hooks (warp ring flash, guaranteed vault drops); `_test_setpieces.gd`, sweep 63/63 [S·M–H]
8. ~~**#3+#6 gamepad**~~ — **DONE v1** (2026-12-16): pad bindings in Controls (`K_PAD`/`K_AXIS`), pad defaults (stick/d-pad move, RT fire, LT shield, RB secondary, LB boost, A thruster/confirm, B back, START pause, Y chrono, X phase, L3 nuke, SELECT options), pad events route through the shared `_dispatch_acts` (menus, pause, levelup, tutorial cards, capture), keybinds v5 migration; `_test_gamepad.gd`, sweep 65/65 [M·H]
9. ~~**#16 boss affixes (NG+)**~~ — **DONE v1** (2026-12-16): every NG+ boss rolls 1–3 affixes (NG+1–3: 1, NG+4–6: 2, NG+7+: 3) from FRENZY / ARMORED / VITAL / HASTE; tags in the entrance banner and boss bar; `_test_bossaffixes.gd`, sweep 66/66 [M·H]
10. ~~**#2 backup save slot**~~ — **DONE** (2026-12-16): every overwrite keeps the previous good save as `<file>.bak`; a corrupt main file loads the backup (toast + `(BACKUP)` slot tag), too-new saves stay refused, delete removes both; `_test_savebackup.gd`, sweep 67/67 [S·M]
11. ~~**N10 shield polish**~~ — **DONE** (translucent bubble + 2 rotating outline rings + hit pulse, `shield_pulse_t`)
12. ~~**N5 death FX**~~ — **DONE** (region-rolled: hull burst / singularity collapse rig + `Sfx.ship_death()`)
13. ~~**ALT+ENTER**~~ — **DONE** (fullscreen/windowed toggle before tutorial-card swallow, dd37c94)

### Still-open roadmap items (pre-v17)
- **G4** full 3-D conversion of everything · C L · W HIGH · open
- **D2** live playtest sign-off · open — first live windowed pass 2026-12-16, 8 findings F1–F8 logged in SESSION.md (SESSION LOG entry `D2`); fixes pending, then finish the walk (thruster hop, secondary fire, overclock buy, hull/loadout screens)
- Ghost replay — parked (needs deterministic sim)

## 3b. Brainstorm backlog — v18 (2026-12-14 night planning session)

User brainstorms, organized. **Not census rows yet** — they graduate into §1/§2 when
started. C = effort to change · I = impact. Design questions are listed on purpose —
answer them at implementation time, not now.

### Phase A — quick wins (slot in around the §3 walk)
| ID | Idea | Systems / files | C·I | Notes |
|---|---|---|---|---|
| ~~**N5**~~ **DONE** | **Death FX** — dying must read instantly: explosion burst + sound | #26/#27/#31 | **S·H**★ | Shipped: region roll (`death_is_singular`) — even = hull burst (`_death_blast`), odd = singularity collapse rig in world3d (`ship_collapse`, #36 visual language) → implosion burst. `Sfx.ship_death()` + duck. `_test_n5_n10.gd` |
| ~~**N10**~~ **DONE** | **Shield polish** — near-full-transparency shield, rotating outline only, pulse ripple on hit | #8, `player.gd`, world3d proxy | **S·M**★ | Shipped: `shield_pulse_t` on any take → 2-D ripple + rig scale/alpha/emission spike; bubble near-transparent, two precessing edge-cage rings carry the shape; deflector wall white-hot in the #8 parry window (`pw_heat`) |
| ~~**N8a**~~ **DONE** | **Sigil bloom scale-down** — player-facing sigil explosion is too big | `world3d.sigil_bloom()`, main.gd pickup/kill ceremonies | **S·M** | Shipped: levelup bloom 0.45/1.15 → 0.28/0.8 + `fast` flag (fades from 30%); wave-clear/boss ceremonies unchanged |

### Phase B — content expansion
| ID | Idea | Systems / files | C·I | Notes |
|---|---|---|---|---|
| **N1** | **Full musical score** — emotional multi-movement score (Moonlight-Sonata-class feel) that escalates with skill/level; need a library of MIDI samples to test against | #32/#33, `music.gd`, `assets/music/`, `tools/gen_music.py` | **L·H** | Pipeline exists (numpy event-grid composer + WAV stems + heat layers). Sub-steps: **(a) spike — DONE 2026-12-14** (`tools/midi2grid.py`: mido 1.3.3 parse → tempo-map tick→sec → pedal-merged notes → JSON grid `{t,d,p,v,c}` + additive-synth WAV preview; validated on Moonlight m1: 1144 notes / 362 s / 26–58 BPM rubato, render continuous, 3.8 s runtime; see SESSION.md for corpus+license caveats); (b) **score v1 for region 0 — RENDERED + INSTALLED 2026-12-14, pending user listen** (`tools/compose_region0.py`: 16-bar/38.4 s stereo four-act arrangement of the 100 BPM |Am–F–C–G| signature, loop-clean, archived original in `archive/music_v0_handmade_19s.wav`); (c) skill-adaptive intensity riding #33 heat; (d) boss themes v2. User estimate M·H — rated L·H at full scope |
| **N2** | **Boss↔enemy cycle** — every enemy can become a boss; beaten bosses return as enemies once bosses start appearing | #16/#17, `boss_base.gd`, `spawn_director.gd`, Meta flag | **M·H** | **v1 DONE (2026-12-14):** survivors promote — any enemy alive 18 s of fixed step time becomes a promoted elite (+60% max HP full heal, doubled shard drop, gold-ring ceremony, once-only latch via node meta); dead bosses fall into a `fallen_bosses` registry (Meta-persisted, junk-tolerant restore) and from level 6 the ambient spawner rolls 14% to revisit one as a "fallen" champion — full boss archetype, elite, gold crown ceremony, deduped. Director stays pure (B12 pattern): `fallen_ok`/`pick_fallen` (returns roster INDEX)/`should_promote`; `_test_n2.gd` 29 checks 0 FAILs. Deferred to v2: essence-feeding trigger, demoted-boss signature "tell" phase, world3d crown rig, revisit-converts-slot question |
| **N3** | **Living skies** — many new background types, and motion: nebulae drift/pulse instead of sitting static | #28, `world3d.gd` P1 sky | **M·H** | **v1 DONE (2026-12-14):** dome/star counter-rotation drift, dome breathing + pulse flare, 800-star twinkle window, SKY_FAMILY aurora curtains + pulsar beacon per region (`_test_n3.gd`). Remaining: crystal field / ion storm families |
| **N4** | **Arena motion + themes** — floor flows forward at wave-wall/enemy scroll speed; different arena texturing per level | #25/#26/#28, `world3d.gd` floor | **M·H** | **v1 DONE (2026-12-14):** deck uv-slides at wall speed (fed per FIXED step from `step_game` → chrono-coherent), eased + 6 px/s ambient; `FLOOR_THEMES` table gives each region one of the 3 CC0 skins tinted 35% toward col_b, swapped live in `_apply()`; `FLOOR_SKIN` override still wins. Deferred: new texture families beyond the 3 CC0 sets |
| **N8b** | **Per-boss sigil designs** — DONE v1: each boss gets its own `"core"` sacred-geometry centrepiece (golden spiral / Metatron's cube / hexagram / pentagram / nested cubes / triquetra / Big Dipper / void hex-frame) in the old flower slot; flower kept as fallback; rings + fuel glyph untouched | #16, `world3d.gd` (`_core_data` dispatcher + builders) | **M·M–H** | `tests/_test_n8b.gd` 22 checks; visual check signed off 2026-12-15 |
| **N9** | **Ship choice** — multiple fractal hulls, pick at run start | new hangar flow (#30), `world3d.gd`/`fx3d.gd` meshes, Meta field | **M·H** | **v1 DONE (2026-12-14):** 3 frames (LATTICE/MERKABA/THORN) via `Game.SHIP_HULLS` table; title-hangar HULLS picker (`menu_mode "hull"`); `Meta.ship_hull` rides saves (junk→default); `_ship_mesh(hull)` + hull-keyed mesh cache; `player.hull` stamped before `add_world` (mesh bakes at registration); 2-D fallback draws branch too. Cosmetic-only v1 — deferred: per-hull stats/traits, mid-run hull swap |

### Phase C — systems pass (deliberately AFTER content grows — user's call: balance/AI now would just get rebalanced again)
| ID | Idea | Systems / files | C·I | Notes |
|---|---|---|---|---|
| **N6** | **Weapon balance pass** — DONE v1: `tests/_test_n6.gd` fires the LIVE paths and renders the DPS/TTK table (docs/BALANCE.md); found 1 outlier (lattice_beam: 2nd-priciest cells, lowest dmg, no identity) → fixed via `BOSS_WPN_DMG` identity weights + piercing beam taps | #7, `game_constants.gd` | M·H | v1 pins in `_test_n6`; deeper pass = alt-fire variants per ROADMAP #7 future |
| **N7** | **Enemy AI enhancement** — DONE 2026-12-15: `EnemyTactics` brain (`enemy_tactics.gd`) — squadrons, flank lanes, focus-fire volleys, retreat-when-hurt; per-archetype hooks + N2 elite tier; `tests/_test_n7.gd` 32/32 | #15/#17/#19 | M·H | Builds on the B3/B15 archetype scripts; elite AI tiers ride N2 promotion |

**Progress as of session close (2026-12-14, ~49 commits):**
- **Phase A DONE** (N5, N10, N8a — ff03c84); §3 walk: #8 parry, #15 archetypes ×3, #36 hardening all DONE.
- **Phase B COMPLETE**: N1(a) spike (afab86d), N1(b) score v1 installed pending listen (5c2ce50),
  N2 cycle v1 (ab28b60), N3 skies v1 (d54299b), N4 arena v1 (60d356c), N8b sigil cores (1be01a8),
  N9 ship choice (9a76b75), **N6 weapon balance v1 (2b30518 — the first Phase C item, DONE)**.
- **Phase C COMPLETE**: N6 weapon balance v1 (2b30518) + **N7 enemy AI — `EnemyTactics` brain**
  (squadrons/flank lanes/focus-fire volleys/retreat, `_test_n7.gd` 32/32, 2c143de; fix wave +
  test sweep 00c27b8, housekeeping 34e98f5).
- **Playtest-fix wave (all user-reported, all shipped):** M1b wave ceremony + lobby music →
  nuke reworked into a KEY (N, rebindable; pow drops reload ARSENAL stock, abab917) → loot-sweep
  gap fixes (fuel cells + duo bounty ordering + warp-end insurance, b13c56e/12c6e71) → wormhole
  vacuum: loot streams into the ship during the fade (a5f46cd) → warp-leak fix + harness
  hardening (32116de: `_test_driver` now a SceneTree `-s` harness, scratch scripts →
  `tools/scratch/`, `tests/_test_lint.gd` guard) → ALT+ENTER (dd37c94) → singularity anchored
  at ship + shards ride floor scroll (38059a6) → ship reset gated to the blackout (88e6c96) →
  tutorial on/off: title row (6d8fbb4) then first-card question + compact cards (deb8eb9) →
  splinter NaN overflow fix (e5cd166 — multiplier compounded on persistent vel under
  hyper/overclock; now scales desired vel; `_test_splinter.gd` 7/7).
- **Harness rules learned:** every `tests/*.gd` must be `extends SceneTree` (plain `-s`, no
  dialogs — `_test_lint` enforces); `diff_name()` is UPPERCASE (never loop-compare against a
  lowercase literal — infinite silent hang); untyped array elements break `var d :=`.
- **Still owed to the user:** N1(b) region-0 score A/B listen + windowed look at the new #12
  level-up choice card, the #24 ARSENAL OVERCLOCK TOKEN row / in-flight OC×N tag, and the #18
  set pieces in flight (banners, warp flash, vault drops that are guaranteed).
- **Windowed visual pass — DONE 2026-12-15 (user signed off):** parry window, B15 kinds, N10
  rings, N5 deaths, N4 deck slide + skins, N2 crowns, N9 hulls in flight, N8b sigil cores,
  nuke white-flash feel, tutorial question-card sizing.
- **Open backlog after that:** deferred N-item v2s (per-hull stats, N2 feeding
  trigger/crown rig, N3 crystal+ion sky families, N4 new texture families); §3 walk items
  #gamepad/#16-affixes/#2-backup-slot; #37 tutorial polish remainder; D2 playtest
  sign-off; G4 full 3-D conversion (parked-long).

## 4. Verify — how testing is done (read before writing any test)
Headless capture per `SESSION.md` (`_cap.gd` + `--script`), PNG ≈190KB+ = real render. All scripts parse clean before a capture run.

**The rules (learned the hard way — every one of these cost a debugging cycle):**

1. **Runner:** `"C:/tools/Godot_v4.7.2-stable_win64.exe" --headless --path . -s tests/_test_x.gd`
   (run from the project dir; exit code 0 = pass). Tests live in `tests/`, named `_test_*.gd`,
   `extends SceneTree`, driven by `process_frame` + a frame counter, `quit(1 if fails > 0 else 0)`.
   Search with `grep` (Git Bash) or Python.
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
