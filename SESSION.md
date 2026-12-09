# Wave Game — Session Continuation File
_Last updated: 2026-11-27, System #1 (Hangar / meta-progression) done + verified_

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

## Next steps
1. **System #1 (Hangar) is DONE** — user playtests (does the shop feel good, is essence earning
   balanced, is Second Wind satisfying?). Then pick System #2.
2. **Tier 2 is DONE** (all six items). Fresh capture `_t2_game.png` (213KB, 0 errors) shows all
   five powerup glyphs + orange chaser/mine + new HUD + vignette in one frame. User playtests.
2. Then Tier 3 (whatever the user picks next).

## User preferences
- Tiered workflow: do a batch → test → re-evaluate with user → next batch.
- Cares about visual appeal and feel; game is a sacred-geometry-themed arena shooter
  (merkaba, wave walls, etc.).
- Casual tone ("lookin really good"); keep replies concise.
