# Wave Game — Session State
Last updated: 2026-12-10 (post-P1 + flake fix). Read this first after any context reset.

## Where we are
Godot 4.7 game at c:\wave-game — fixed-step (1/60) arcade wave shooter.
**P1 (true-3-D phase 1) is SHIPPED**: arena renders as a real floor grid under a
fixed angled 3-D camera (world3d.mode_3d), bullets/canvas retired behind a
full-screen quad that samples bg3d_vp (chrono grade still works), aim via
camera-ray→floor projection (world3d.screen_to_arena). Toggle: `main.p1_3d := true`
(false = legacy 2.5-D path, still intact). Full details in roadmap.md "P1" section.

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

## Next up (from roadmap P-phases)
P2 — combat in 3-D (bullets as real 3-D, sphere-overlap hit tests)
P3 — enemies in 3-D · P4 — bosses onto boss_base · P5 — pickups/particles/HUD

## Gotchas
- add_world() puts 2-D entities under bt_vp; add_world3d() under world3d. Meshes
  are proxies registered with world3d — do NOT move meshes; sim reads .position.
- place_at() / _spawn_of() contracts are test-critical — don't break.
- `grep -E FAIL` matches summary labels ("FAILS: 0") — count `**FAIL**` markers.
- check-only --script false-positives on autoloads (Identifier not found: Meta);
  full headless run is the only reliable parse check for main.gd.
- Sandbox cwd differs from terminal tool cwd — use absolute paths in python tool.
