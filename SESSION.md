# Wave Game — Session State
Last updated: 2026-12-12 EOD (post-P3 — enemy mesh treatments shipped). Read this first after a context reset.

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
- **Next: P4** — bosses onto boss_base.

Sim stays 2-D internally (arena px, Node2D positions) so the deterministic test
harness works; rendering is all Node3D under world3d. world3d.sim_t is written by
main.step_game while mode_3d — world visuals are sim-locked, not wall-clock.

## Test suite status (all green, 2026-12-10)
- tests/_test_archetypes.gd — 23 checks, 15/15 consecutive clean runs
- tests/_test_behaviors.gd (ALL PASS), _test_mods.gd (FAILS: 0),
  _test_pacing.gd (PACING PASS), _test_chrono.gd OK, _test_r8_bosses.gd OK
- Capture tool: tests/_cap23_p1.gd (viewport shots → tests/out/)
- Godot console: C:/Tools/Godot_v4.7.2-stable_win64_console.exe --path c:/wave-game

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
