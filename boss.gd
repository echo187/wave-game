class_name Boss
extends BossBase

# First boss: SOLSTICE. Dodecahedron — the golden core solid. Drops the
# TWIN FANG blaster (Mega Man style).
# R8 step 1: the state machine, phase turns, telegraph, hit/death, colour
# language and world3d proxy + sigil hookup all live in BossBase now; this
# script is behaviour only — the pattern table, its four fire functions, the
# phase-3 red tint, and its 3-D spin identity (entity_visual).

func _init() -> void:
	boss_name = "SOLSTICE"
	weapon_id = "twin_fang"
	radius = 120.0
	proxy_kind = "boss"
	enter_x_off = 220.0
	enter_stop = 0.72
	entry_y_frac = 0.42
	trail_col = Color(1.0, 0.7, 0.3)
	trail_off = 46.0
	trail_sz = 2.2
	trail_lf = 22
	anchor_frac = 0.42
	bob_a = 100.0
	bob_b = 30.0
	drift_x = 0.1
	drift_clamp = 0.3
	telegraph_bob = true
	tele_bob_amp = 40.0
	spin1_rate = 0.7
	spin2_rate = 0.95
	flower_rate = 0.18
	hit_flash_decay = 0.04
	tele_freq = 15.0
	phase3_tint = 0.3
	phase_shake_step = 5.0
	levelup_on_phase = true
	spin_t_rate = 0.24
	glow_r = 14.0
	dot_r = 5.0

const PATTERNS := {
	1: ["aimed_spread", "radial_burst"],
	2: ["aimed_spread", "radial_burst", "spiral_stream"],
	3: ["aimed_spread", "radial_burst", "spiral_stream", "bullet_curtain"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func phase_banner(p: int) -> Dictionary:
	var names := {1: "PHASE I", 2: "PHASE II", 3: "PHASE III - FURY"}
	var cols := {1: Color(1.0, 0.8, 0.2), 2: Color(1.0, 0.5, 0.2), 3: Color(1.0, 0.2, 0.2)}
	return {"title": "BOSS %s" % names.get(p, ""), "sub": "", "col": cols.get(p, Color.WHITE), "dur": 1.8}

func _execute_pattern(target: Vector2) -> void:
	var g = game
	match current_pattern:
		"aimed_spread":
			_fire_aimed_spread(g, target)
		"radial_burst":
			_fire_radial_burst(g)
		"spiral_stream":
			_fire_spiral(g)
		"bullet_curtain":
			_fire_curtain(g)

func _fire_aimed_spread(g, target: Vector2) -> void:
	var dir := (target - position).normalized()
	var n := 5 + phase * 2
	var spread := 0.25 + phase * 0.08
	for i in n:
		var t := float(i) / float(maxi(1, n - 1)) - 0.5
		var a := dir.angle() + t * spread * 2.0
		var v := Vector2.from_angle(a) * (3.5 + phase * 0.5) * Game.total_mult("bullet_speed")
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, v)

func _fire_radial_burst(g) -> void:
	var n := 10 + phase * 4
	var speed := (2.5 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in n:
		var a := TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, v)

func _fire_spiral(g) -> void:
	var n := 8 + phase * 4
	var speed := (2.0 + phase * 0.4) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, v)

func _fire_curtain(g) -> void:
	var gap_y := randf_range(120.0, Game.HEIGHT - 120.0)
	var gap_size := 100.0
	var speed := 3.0 * Game.total_mult("bullet_speed")
	for y in range(0, int(Game.HEIGHT), 45):
		if absf(float(y) - gap_y) < gap_size:
			continue
		var v := Vector2(-speed, 0)
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(Vector2(position.x - 80.0, float(y)), v)

# G3.2b: Solstice alone spins its 3-D proxy (the others ride the sigil rig).
func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var spin := deg_to_rad(angle) * 0.1 + t * 0.25
	var scl := 1.0
	if state == "dying":
		scl = 1.0 - (1.0 - float(dying_timer) / 60.0) * 0.5
	# scale is the death-shrink factor ONLY (see G3.2b history in handoff).
	return {"basis": Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, -0.5), "col": boss_col(), "scale": scl}
