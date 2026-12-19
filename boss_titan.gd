class_name BossTitan
extends BossBase

# R8 boss 5: LATTICE TITAN. Inverted-tetrahedron slab (steel blue), the
# roster's tank: biggest hitbox + HP pool, slowest drift, holds still while
# winding up (telegraph_bob false). Signature: lattice formations — vertical
# walls with one gap, grid rains, and corner-braced crosses. Drops the
# LATTICE BEAM. State machine / phases / colour language live in BossBase.

func _init() -> void:
	boss_name = "LATTICE TITAN"
	weapon_id = "lattice_beam"
	radius = 160.0
	proxy_kind = "titan"
	enter_x_off = 300.0
	enter_stop = 0.66
	entry_y_frac = 0.5
	trail_col = Color(0.6, 0.78, 1.0)
	trail_off = 60.0
	trail_sz = 2.6
	trail_lf = 26
	anchor_frac = 0.5
	bob_a = 46.0
	bob_b = 18.0
	drift_x = 0.05
	drift_clamp = 0.35
	telegraph_bob = false   # the slab holds perfectly still while winding up
	spin1_rate = 0.35
	spin2_rate = 0.25
	flower_rate = 0.08
	hit_flash_decay = 0.03
	tele_freq = 10.0
	enter_delay_fixed = 90
	spin_t_rate = 0.14
	glow_r = 18.0
	dot_r = 7.0

const PATTERNS := {
	1: ["lattice_wall", "brace_cross"],
	2: ["lattice_wall", "brace_cross", "grid_rain"],
	3: ["lattice_wall", "brace_cross", "grid_rain", "collapse_ring"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 40.0))   # BALANCE2: TTK-vs-player-damage   # the tank of the roster
	max_hp = hp

func hp_ramp() -> Array:
	# steel -> deep blue -> red
	return [Color(0.62, 0.76, 1.0), Color(0.35, 0.5, 0.95), Color(1.0, 0.15, 0.1)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "TITAN  PHASE  %d" % p, "sub": "THE LATTICE HOLDS",
			"col": Color(0.6, 0.78, 1.0), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(56, 120 - phase * 16)   # slowest cadence: the slab is heavy

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"lattice_wall":
			_fire_lattice_wall(g)
		"brace_cross":
			_fire_brace_cross(g)
		"grid_rain":
			_fire_grid_rain(g)
		"collapse_ring":
			_fire_collapse_ring(g)

# Vertical wall of orbs sweeping left with ONE gap row — find the gap.
func _fire_lattice_wall(g) -> void:
	var rows := 9
	var gap := randi() % rows
	var speed := (2.6 + phase * 0.3) * Game.total_mult("bullet_speed")
	for i in rows:
		if i == gap:
			continue
		var y := Game.HEIGHT * 0.12 + Game.HEIGHT * 0.76 * float(i) / float(rows - 1)
		g.spawn_enemy_bullet(Vector2(position.x + 90.0, y), Vector2(-speed, 0.0))

# Four cardinal + four diagonal beams, braced off the lattice corners.
func _fire_brace_cross(g) -> void:
	var speed := (3.6 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.1
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)

# Orbs rain from above across the arena width.
func _fire_grid_rain(g) -> void:
	var n := 6 + phase * 2
	var speed := (3.0 + phase * 0.4) * Game.total_mult("bullet_speed")
	for i in n:
		var x := Game.WIDTH * (0.08 + 0.84 * randf())
		g.spawn_enemy_bullet(Vector2(x, -30.0), Vector2(0.0, speed))

# Phase 3: slow outer ring + fast inner ring, golden-angle offset.
func _fire_collapse_ring(g) -> void:
	var speed := (2.0 + phase * 0.3) * Game.total_mult("bullet_speed")
	for i in 14:
		var a := TAU * float(i) / 14.0
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)
	for i in 8:
		var a2 := 0.618 * TAU * float(i) / 8.0
		g.spawn_enemy_bullet(position, Vector2.from_angle(a2) * speed * 1.5)

# G3.2 fallback: the inverted-tetra slab.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	var d: Dictionary = Fx3d.solid_data("tetra_down")
	Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
