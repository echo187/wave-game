# Singularity powerup (2026-12-14): unfolds a pocket black hole at the grab
# point. Self-driven (its own _physics_process, gated on the game's state) so
# the main tick only has to reap expired ones. Drag field 300px, grind core 64px.
class_name BlackHole
extends Node2D

const PULL_R := 300.0     # drag + bullet-vaporise radius
const CORE_R := 64.0      # enemies inside this get ground down
const PULL := 240.0       # px/s drag at the rim (scales up toward the core)
const LIFE := 7.0         # seconds before the hole collapses

var game            # back-ref to main: state gate, arrays, fx helpers
var life := LIFE
var spin := 0.0
var _tick := 0
var active := true

func _physics_process(delta: float) -> void:
	if game == null or game.state != "game":
		return
	_tick += 1
	life -= delta
	spin += delta
	if life <= 0.0:
		active = false
		queue_free()
		return
	queue_redraw()
	# 1) vaporise enemy fire that drifts into the drag field
	for eb in game.enemy_bullets.duplicate():
		if is_instance_valid(eb) and position.distance_to(eb.position) < PULL_R:
			game.spawn_sparks(eb.position, Color(0.7, 0.45, 1.0), 2)
			eb.queue_free()
			game.enemy_bullets.erase(eb)
	# 2) drag enemies inward; grind anything that crosses the core
	for e in game.enemies.duplicate():
		if e is WaveWall or not e.has_method("check_hit"):
			continue
		var to_c: Vector2 = position - e.position
		var d := to_c.length()
		if d < 1.0 or d > PULL_R:
			continue
		# #36 flee-AI: ships panic and swim outward against the flow — struggle
		# peaks near the core (net force stays inward, so everything still falls in)
		var panic := clampf((CORE_R * 3.0 - d) / (CORE_R * 2.0), 0.0, 1.0)
		e.position -= to_c / d * (PULL * 0.55 * panic) * delta
		# struggle wobble: a little tangential jitter so they look like they're fighting
		# 26 rad/s (~4 Hz): fast twitch that self-cancels over ~0.2 s windows, so the
		# net tangential drift stays small at ANY instance-id phase (was 11 rad/s,
		# which made the _test_blackhole <=5 px check phase-luck dependent)
		var wob := sin(spin * 26.0 + float(e.get_instance_id() % 97)) * 0.9 * panic
		e.position += to_c.orthogonal() / d * wob * 60.0 * delta
		e.position += to_c / d * (PULL * (1.2 - d / PULL_R)) * delta
		if d < CORE_R:
			var was: bool = e.active
			var guard := 0
			while e.active and guard < 3:
				e.check_hit(e.position)
				guard += 1
			if was and not e.active:
				game.register_kill(10, e.position, Color(0.7, 0.4, 1.0))
				game.spawn_ring(e.position, Color(0.6, 0.35, 1.0), 8.0)
				game.spawn_shards(e.position, 1, 1)
	# 3) bosses are dragged slowly and ground down every 6th tick
	for bs in [game.boss, game.boss2]:
		if bs == null or not is_instance_valid(bs) or not bs.has_method("check_hit"):
			continue
		var to_b: Vector2 = position - bs.position
		var db := to_b.length()
		if db < 1.0 or db > PULL_R:
			continue
		bs.position += to_b / db * 70.0 * delta
		if _tick % 6 == 0:
			bs.check_hit(bs.position)

func _draw() -> void:
	# fade in/out so the hole unfolds and collapses smoothly
	var fade := clampf(minf(life, LIFE - life) / 0.8, 0.0, 1.0)
	var pulse := 1.0 + 0.05 * sin(spin * 2.4)
	# faint drag-field shimmer
	draw_circle(Vector2.ZERO, PULL_R * fade, Color(0.30, 0.16, 0.70, 0.05 * fade))
	# accretion arcs spiralling in
	for k in 3:
		var a0 := spin * (1.3 + 0.35 * k) + TAU * k / 3.0
		var pts := PackedVector2Array()
		for s in 16:
			var ang := a0 + s * 0.15
			var rr := (CORE_R + 6.0 + s * 2.8) * pulse * fade
			pts.append(Vector2.from_angle(ang) * rr)
		draw_polyline(pts, Color(0.62, 0.38, 1.0, (0.75 - 0.08 * k) * fade), 3.0 - 0.7 * k, true)
	# event horizon: bright rim, then pure dark
	draw_circle(Vector2.ZERO, (CORE_R + 3.0) * fade, Color(0.75, 0.5, 1.0, 0.9 * fade))
	draw_circle(Vector2.ZERO, CORE_R * fade, Color(0.01, 0.0, 0.02))
	draw_circle(Vector2.ZERO, CORE_R * 0.55 * fade, Color(0.0, 0.0, 0.01))
