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
