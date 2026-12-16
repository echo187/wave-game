# Capture harness registry (Tier 0 #5)

Windowed screenshot/visual tools live in `tests/_cap*.gd`. They are NOT part of the headless test sweep (they open a window and write PNGs to `tests/out/` or the project root; `CAP_SHOT` picks the shot where supported). Run one with: `Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_capXX_name.gd`.

| Script | Purpose / first comment |
|---|---|
| `_cap10.gd` | G2.1 capture harness: menu frame, then two play frames ~2s apart so the 3-D star-cloud drift/parallax is visible between them.  |
| `_cap11.gd` | 6b-6e verification capture: menu swirl pair, play drift pair, powerup solids (6e), boss orbit rings (6d), boss music A/B phase crossfade (6c).  |
| `_cap13.gd` | G3.2 triage: one of every enemy type at known spots + shards + drops, full entity/proxy census, snap. Run:  |
| `_cap14.gd` | G3.4 verification: field (bloom/tilt baseline) -> enemy-kill light -> pause defocus -> boss-death light + DoF pulse. Run:  |
| `_cap15.gd` | G3.5 verification: arena rim + grid + gradient veil on a non-arena-ratio window (1600x900 -> side veils visible), field + Solstice boss snaps. Run:  |
| `_cap16.gd` | G3.7 verification: all three bosses with the shared 3-D sigil rig. Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap16.gd  |
| `_cap17.gd` | G4 verification: ref-art HUD pass — title emblem + bracketed gameplay HUD. Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap17.gd  |
| `_cap18.gd` | Capture the hangar menu with the new retro bay backdrop. Run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap18.gd  |
| `_cap20.gd` | Menu-separation capture v2: title / hangar-from-title / mid-run hangar / loadout sub-window / pause menu.  |
| `_cap21.gd` | Wave-archetype captures: wall gauntlet / swarm / nova storm set-pieces. Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap21.gd  |
| `_cap22.gd` | G4a capture: verify the 3-D particle pools render dots/trails/sparks/rings. Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap22.gd  |
| `_cap23.gd` | Save/load tree capture: the new 7-row layout (3 saves x slot + own autosave, general as a top-level row). Windowed: Godot --path . -s tests/_cap23.gd  |
| `_cap23_p1.gd` | P1 capture: verify the true-3-D floor arena (slab + grid + rim + proxies) renders under the fixed angled camera, and mouse-ray aiming hits the floor.  |
| `_cap24.gd` | Autosave toast capture: small top-of-screen notice during gameplay.  |
| `_cap24_tex.gd` | P24 capture: floor PBR skin + P1 sky dome/star shell. Windowed run: FLOOR_SKIN=metal_plate C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap24_tex.g |
| `_cap25_dbg.gd` | capture script |
| `_cap25_nodrop.gd` | R6 phase-shift capture: phantoms flanking the ship, violet torus drop on the floor, HUD pips + toast. Windowed run:  |
| `_cap25_phase.gd` | R6 phase-shift capture: phantoms flanking the ship, violet torus drop on the floor, HUD pips + toast. Windowed run:  |
| `_cap25_phaseoff.gd` | R6 phase-shift capture: phantoms flanking the ship, violet torus drop on the floor, HUD pips + toast. Windowed run:  |
| `_cap27_chargefx.gd` | R6.5 charge-shot FX capture: wind-up motes + full-charge pulse, then the fire_charge launch flash. Windowed run:  |
| `_cap28_record.gd` | B8 RECORD screen capture: seeds fake lifetime stats (in memory only - the autoload's save_path is repointed to a temp file that gets deleted), opens  |
| `_cap29_gameover.gd` | B8 game-over screen capture: run deltas + "N NEW" + NEW HIGH SCORE row. _game_over writes the autosave, so all user://*.save files are snapshotted  |
| `_cap30_bg.gd` | P10 capture: LATE-frame check of background (dome+stars) vs floor apron. Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap30_bg.gd  |
| `_cap30_wing.gd` | Cap30 (2026-12-13): verify the extended deck (far/near extensions + side wings) fills the screen and the ship trapezoid clamp lets the player fly  |
| `_cap31_cut.gd` | Cap31 (2026-12-13 #3): verify the CUT deck (arena y 144..784 band, void above and below), the removed corner posts (no rim glow in 3-D), and the new  |
| `_cap32_dbg.gd` | capture script |
| `_cap32_wall.gd` | Cap32 (2026-12-13): hybrid play-bounds wall - faint static trapezoid line + flare on bump. 1) park ship pushing into the TOP-LEFT corner, shoot while the  |
| `_cap5.gd` | G1.5 boss-spectacle capture: force a Solstice boss, snap the entrance (god-rays rising at 0.85), then punch a phase-turn flash and re-snap.  |
| `_cap6.gd` | G1.6 sacred-ring capture: for each boss, force fight state and snap the sigil rings, force telegraph for the flare snap, then kill and snap the  |
| `_cap7.gd` | G1.1 depth-staging capture: print the stage curve, register two icos (horizon vs camera) + a shard row into the REAL game arrays so update()  |
| `_cap8.gd` | G2.0 verification: menu backdrop + gameplay frame after the fake-3D grid-line removal. No game-class refs at top level (SceneTree -s rule).  |
| `_cap9.gd` | G2-batch verification: 16:9 menu, powerup solids (spike clamp), boss sigils in 3-D. Windowed run: Godot --path . -s tests/_cap9.gd  |
| `_cap_b13.gd` | B13 capture: the run track in two states - mid-cycle with a charging boss bar, and late-run with the pulsing ASCEND READY cap.  |
| `_cap_b14.gd` | B14 capture: the two new enemy families side by side - halo (torus, hole reads at a glance) in both tumble phases, stella soft vs spiked.  |
| `_cap_b4b.gd` | B4b capture: the two new set pieces - DUEL (elite challenger mid-field) and ESSENCE RAIN (doubled-pay fodder waves). Windowed run; snaps while the  |
| `_cap_boss_entry.gd` | Boss-entrance transition capture: duo spawn lanes + smooth enemy dispersal. Windowed run. Snaps mid-transition (enemies gliding right, fading) and again  |
| `_cap_f4.gd` | F4 capture: cage floor-seating, bubble translucency, shard size, phantom volleys.  |
| `_cap_f5.gd` | F5 capture: measured floor seating (enemies + shards), cage hulls around solids, and the glass bubble shield.  |
| `_cap_flower.gd` | P4 capture: boss floor presence + x-orientation fix verification. Spawns a FULL-SIZE Titan (radius 160 -> 192px proxy) plus a right-side  |
| `_cap_fx.gd` | CAP: SINGULARITY + TUTORIAL CARD + WORMHOLE (2026-12-14). Windowed run: CAP_SHOT=tut  C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_fx.gd  |
| `_cap_p2_combat.gd` | P2 capture: combat in 3-D - bullets in flight (altitude + glow trails) and impact frames (ballistic spark arcs, floor-flat shockwave rings).  |
| `_cap_p3_enemies.gd` | P3 capture: enemy mesh treatments — striker dive arc (aerial lift while entering), mine proximity pulse (player closing in), bulwark shield rings  |
| `_cap_p4_boss.gd` | P4 capture: boss floor presence + x-orientation fix verification. Spawns a FULL-SIZE Titan (radius 160 -> 192px proxy) plus a right-side  |
| `_cap_p4_nose.gd` | P4 nose check: ship facing arena-right (facing=0) must show apex on screen RIGHT of the hull. Windowed: --path . -s tests/_cap_p4_nose.gd  |
| `_cap_p5_drops.gd` | P4 capture: boss floor presence + x-orientation fix verification. Spawns a FULL-SIZE Titan (radius 160 -> 192px proxy) plus a right-side  |
| `_cap_powjump.gd` | CAP: THRUSTER JUMP + POW! (2026-12-14). Windowed run: CAP_SHOT=jump C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_powjump.gd  |
| `_cap_r8_bosses.gd` | R8 capture: floor-cam verification for the five R8 bosses (hydra, titan, prism, choir, monolith) - P4 only ever eyeballed the Titan. Spawns each  |
| `_cap_shield.gd` | Capture: how do the player's shield/deflector/charge read in 3-D mode?  |
| `_cap_shop.gd` | CAP: SHOP SCROLL + NUKE ROW (2026-12-14). Windowed run: CAP_SHOT=top C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_shop.gd  |
| `_cap_sigils.gd` | S9 capture: all 8 sigil weapon-tells side by side + the wave-clear ceremony. Windowed run: C:/Tools/Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_cap |
| `_cap_tex1.gd` | Entity hull-detail capture (2026-12-14): mixed enemy line-up under the new surface skin. A/B: run once default, once with ENT_SKIN=none for the flat  |
| `_cap_wall2.gd` | Capture 2026-12-14: restyled wave wall - one continuous energy curtain with shot-open breaches. Verifies: no blue floor seams, slabs fused (no tile gaps),  |
| `_caps.gd` | Final check: (row 1) apex still tracks facing across 6 dirs WITH the tilt, (row 2) the 4 faces are clearly different colors.  |

Regenerate this table after adding or renaming a capture script.
