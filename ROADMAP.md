# Sacred Geometry — Development Roadmap (v5)

_Last updated: 2026-12-08 — v4: documents the **bullet-time / chrono post-processing system**
(shipped 2026-12-04 but absent from v3), corrects two stale claims about it, and records the
project's first git commit. v1 preserved in `ROADMAP_v1.md`._

How to read: **Maturity** = how fleshed out it is today (🟢 solid / 🟡 functional-but-thin / 🔴 thin).
**Impact** = how much it improves the game. **Effort** = S / M / L.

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

## 6. Verify (unchanged pattern)
Headless capture per `SESSION.md` (`_cap.gd` + `--script`), PNG ≈190KB+ = real render. All scripts parse clean before a capture run.
