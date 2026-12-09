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
