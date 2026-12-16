# Wave Game — Agent Guide

Godot 4.7 fixed-step (1/60) arcade wave shooter. Sim is 2-D internally (arena px, Node2D positions); rendering is Node3D under `world3d` when `main.p1_3d := true`. The deterministic headless test harness depends on the 2-D sim — never break that.

## File roles (load in this order)
1. **SESSION.md** — rolling state. Read FIRST after any context reset; update it at the END of every work session (what shipped, what's next, gotchas, test status).
2. **ROADMAP.md** — census (1–37) + per-system evaluation matrix (§2) + quick-win shortlist (§3) + verify how-to (§4). ~10 KB, safe to read whole.
3. `docs/HISTORY.md` — consolidated archive (old roadmaps, pre-slim SESSION, dec7sess); only for history digs.

## Hard rules (learned the expensive way — do not re-litigate)
- Entity proxies ≥24px at the floor cam (charge/heavy ≥40px) or they are invisible (sub-pixel rule, P2).
- Do NOT move entity meshes — the sim reads `.position`. `add_world()` = 2-D under `bt_vp`; `add_world3d()` = under `world3d`.
- `place_at()` / `_spawn_of()` contracts are test-critical.
- Test results: count `**FAIL**` markers — `grep -E FAIL` also matches the "FAILS: 0" summary labels.
- `check-only --script` false-positives on autoloads; a full headless run is the only reliable parse check for `main.gd`.

## Run it
- Console: `C:/Tools/Godot_v4.7.2-stable_win64_console.exe --path c:/wave-game`
- Tests: `tests/` (headless, deterministic). Capture tool: `tests/_cap23_p1.gd` → `tests/out/`.

## Live Godot Editor & Runtime Control
- Use `C:\Tools\gdmcp\gdmcp.exe` (or `gdmcp` once PATH refreshes) via the terminal tool against the Godot MCP server on port `9080`.
- Run `gdmcp --json doctor` to check editor and runtime connection state.
- For static editor scenes, use `gdmcp --json scenes tree --depth 4`.
- When the game is running (`runtime_running: true`), inspect dynamically spawned nodes using `gdmcp --json runtime tree --depth 3` instead of only the static scene tree.
- Discover extra tools on demand with `gdmcp --json tools search "<query>"` and `gdmcp --json tools schema <tool_name>` rather than loading all schemas.
