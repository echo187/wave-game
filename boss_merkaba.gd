class_name BossMerkaba
extends BossBase

# Second boss: the Merkaba Warden. Two interlocking tetrahedra (a 3D Star of
# David), violet. Heavier on radial/spiral pressure than Solstice. Drops the
# NOVA BURST blaster (Mega Man style).
# The state machine / phases / colour language / world3d hookup live in
# BossBase (R8 step 1); this script is behaviour only: pattern table, four
# _fire_* patterns (own params), spin identity and the twin-tetra fallback.

func _init() -> void:
	boss_name = "MERKABA WARDEN"
	weapon_id = "nova_burst"
	radius = 130.0
	proxy_kind = "merkaba"
	enter_x_off = 240.0
	enter_stop = 0.70
	entry_y_frac = 0.5
	trail_col = Color(0.7, 0.3, 1.0)
	trail_off = 50.0
	trail_sz = 2.2
	trail_lf = 22
	anchor_frac = 0.5
	bob_a = 110.0
	bob_b = 25.0
	drift_x = 0.08
	ring2_spin = 2.0  # G3.7: keeps the old +2.0 rad phase offset between rings
	spin1_rate = 0.85
	spin2_rate = 0.7
	flower_rate = -0.2
	hit_flash_decay = 0.05
	tele_freq = 20.0
	ring_fx = true
	enter_delay_fixed = 60
	spin_t_rate = 0.24
	glow_r = 16.0
	dot_r = 6.0

const PATTERNS := {
	1: ["radial_burst", "spiral_stream"],
	2: ["radial_burst", "spiral_stream", "aimed_spread"],
	3: ["nova_storm", "spiral_stream", "aimed_spread"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 30.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

func hp_ramp() -> Array:
	# HP colour: violet -> magenta -> red
	return [Color(0.62, 0.35, 1.0), Color(0.85, 0.2, 0.9), Color(1.0, 0.15, 0.3)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "WARDEN  PHASE  %d" % p, "sub": "THE MERKABA TURNS",
			"col": Color(0.7, 0.4, 1.0), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(45, 105 - phase * 15)

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"radial_burst":
			_fire_radial_burst(g)
		"spiral_stream":
			_fire_spiral(g)
		"aimed_spread":
			_fire_aimed_spread(g, target)
		"nova_storm":
			_fire_nova_storm(g)

func _fire_radial_burst(g) -> void:
	var n := 12 + phase * 4
	var speed := (2.6 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in n:
		var a := TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

func _fire_spiral(g) -> void:
	var n := 10 + phase * 4
	var speed := (2.2 + phase * 0.4) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

func _fire_aimed_spread(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var n := 5 + phase * 2
	var spread := 0.5
	var speed := (3.6 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in n:
		var a := base_a + (float(i) - float(n - 1) / 2.0) * (spread / float(n))
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

func _fire_nova_storm(g) -> void:
	# three quick concentric rings with staggered rotation
	for burst in 3:
		var n := 8 + phase * 2
		var speed := (2.4 + phase * 0.4) * Game.total_mult("bullet_speed")
		var base_a := float(burst) * 0.35
		for i in n:
			var a := base_a + TAU * float(i) / float(n)
			var v := Vector2.from_angle(a) * speed
			g.spawn_enemy_bullet(position, v)

# G3.2 fallback: the star tetrahedron is TWO chroma solids (up + down,
# counter-hued) - the one boss whose no-world3d silhouette is a pair.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	var du: Dictionary = Fx3d.solid_data("tetra")
	var dd: Dictionary = Fx3d.solid_data("tetra_down")
	Fx3d.chroma(self, Vector2.ZERO, R * 0.62, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, du["verts"], du["faces"], du["edges"])
	Fx3d.chroma(self, Vector2.ZERO, R * 0.62, spin, -0.5, fposmod(hue + 0.5, 1.0), sat, 1.0, 2.0, 0.2, 0.8, dd["verts"], dd["faces"], dd["edges"])
