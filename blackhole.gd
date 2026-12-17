# Singularity powerup (2026-12-14): unfolds a pocket black hole at the grab
# point. Self-driven (its own _physics_process, gated on the game's state) so
# the main tick only has to reap expired ones. Drag field 300px, grind core 64px.
class_name BlackHole
extends Node2D

const PULL_R := 300.0     # drag + bullet-vaporise radius
const CORE_R := 64.0      # enemies inside this get ground down
const PULL := 240.0       # px/s drag at the rim (scales up toward the core)
const LIFE := 7.0         # seconds before the hole collapses
# #36 (ROADMAP S2): infall audio cadence + cosmetic stretch cue range.
const INFALL_SFX_EVERY := 42   # fixed ticks (~0.7 s) between infall groans
const STRETCH_R := 180.0       # enemies inside this range draw stretched streaks

var game            # back-ref to main: state gate, arrays, fx helpers
var life := LIFE
var spin := 0.0
var _tick := 0
var active := true
# #36: 0 = use Meta.hole_pull_mult (GRAVITON LENS rank); >0 = explicit scale
# (tests override this without touching the save/meta autoload).
var pull_scale := 0.0

# --- #36 (ROADMAP S2): pull-radius upgrade + infall/stretch helpers -----------
func pull_mult() -> float:
	if pull_scale > 0.0:
		return clampf(pull_scale, 0.5, 3.0)
	var meta = null
	if is_inside_tree():
		meta = get_node_or_null("/root/Meta")
	elif Engine.get_main_loop() != null and Engine.get_main_loop() is SceneTree:
		var r = (Engine.get_main_loop() as SceneTree).root
		if r != null:
			meta = r.get_node_or_null("Meta")
	if meta != null:
		var m = meta.get("hole_pull_mult")
		if m != null:
			return clampf(float(m), 0.5, 3.0)
	return 1.0

# Effective drag / vaporise radius after the GRAVITON LENS meta ranks.
func pull_r() -> float:
	return PULL_R * pull_mult()

# Infall groan cadence: unfolds at tick 1, then every INFALL_SFX_EVERY ticks.
func should_play_infall(tick: int) -> bool:
	return tick > 1 and tick % INFALL_SFX_EVERY == 0

# Cosmetic elongation cue for entities near the hole: 0 at STRETCH_R -> 1.
func stretch_amount(dist: float) -> float:
	if dist <= 0.0 or dist > STRETCH_R:
		return 0.0
	return clampf(1.0 - dist / STRETCH_R, 0.0, 1.0)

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
	# #36 infall audio: one groan on unfold, then a slow pulse while it feeds
	if (_tick == 1 or should_play_infall(_tick)) and game.has_method("play_sound"):
		game.play_sound("hole_infall")
	queue_redraw()
	var pr := pull_r()
	# 1) vaporise enemy fire that drifts into the drag field
	for eb in game.enemy_bullets.duplicate():
		if is_instance_valid(eb) and position.distance_to(eb.position) < pr:
			game.spawn_sparks(eb.position, Color(0.7, 0.45, 1.0), 2)
			eb.queue_free()
			game.enemy_bullets.erase(eb)
	# 2) drag enemies inward; grind anything that crosses the core
	for e in game.enemies.duplicate():
		if e is WaveWall or not e.has_method("check_hit"):
			continue
		var to_c: Vector2 = position - e.position
		var d := to_c.length()
		if d < 1.0 or d > pr:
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
		if db < 1.0 or db > pr:
			continue
		bs.position += to_b / db * 70.0 * delta
		if _tick % 6 == 0:
			bs.check_hit(bs.position)

func _draw() -> void:
	# fade in/out so the hole unfolds and collapses smoothly
	var fade := clampf(minf(life, LIFE - life) / 0.8, 0.0, 1.0)
	var pulse := 1.0 + 0.05 * sin(spin * 2.4)
	var pr := pull_r()
	# faint drag-field shimmer
	draw_circle(Vector2.ZERO, pr * fade, Color(0.30, 0.16, 0.70, 0.05 * fade))
	# #36 infall motes: short radial ticks streaming inward near the rim
	for k in 12:
		var ang := TAU * float(k) / 12.0 + spin * 0.4
		var ph := fposmod(spin * 0.9 + float(k) * 0.137, 1.0)
		var rr := (CORE_R + 18.0 + (pr - CORE_R - 18.0) * (1.0 - ph)) * fade
		var dir := Vector2.from_angle(ang)
		var len := 8.0 + 10.0 * ph
		draw_line(dir * rr, dir * (rr + len), Color(0.72, 0.48, 1.0, 0.45 * fade * ph), 2.0)
	# #36 entity stretch cue: pulled ships near the rim show radial streaks
	if game != null and game.get("enemies") != null:
		for e in game.enemies:
			if not is_instance_valid(e) or e.get("position") == null:
				continue
			var rel: Vector2 = e.position - position
			var d := rel.length()
			var st := stretch_amount(d)
			if st <= 0.0:
				continue
			var inward := -rel / maxf(d, 1.0)
			var side := inward.orthogonal()
			var elen := 10.0 + 20.0 * st
			var sc := Color(0.74, 0.5, 1.0, 0.5 * st * fade)
			draw_line(rel - inward * elen, rel + inward * elen, sc, 2.0)
			draw_line(rel - side * (5.0 - 3.0 * st), rel + side * (5.0 - 3.0 * st), Color(sc.r, sc.g, sc.b, sc.a * 0.6), 1.5)
		# bosses stretch too (a bigger, brighter streak)
		for bs in [game.boss, game.boss2]:
			if bs == null or not is_instance_valid(bs) or bs.get("position") == null:
				continue
			var brel: Vector2 = bs.position - position
			var bd := brel.length()
			var bst := stretch_amount(bd)
			if bst <= 0.0:
				continue
			var bin := -brel / maxf(bd, 1.0)
			var bsc := Color(0.8, 0.55, 1.0, 0.45 * bst * fade)
			draw_line(brel - bin * (18.0 + 26.0 * bst), brel + bin * (18.0 + 26.0 * bst), bsc, 3.0)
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
