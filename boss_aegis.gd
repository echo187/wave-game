class_name BossAegis
extends BossBase

# Third boss: Aegis Prime. Icosahedron projection - pentagonal symmetry
# (10-pointed star, nested pentagons, counter-rotating pentagram), emerald.
# Signature: homing pressure + the figure-eight drift (the only boss that
# overrides _update_fight). Drops the HOMING LANCE blaster (Mega Man style).
# The state machine / phases / colour language / world3d hookup live in
# BossBase (R8 step 1); this script is behaviour only.

func _init() -> void:
	boss_name = "AEGIS PRIME"
	weapon_id = "homing_lance"
	radius = 140.0
	proxy_kind = "aegis"
	enter_x_off = 260.0
	enter_stop = 0.68
	entry_y_frac = 0.5
	trail_col = Color(0.2, 0.95, 0.6)
	trail_off = 54.0
	trail_sz = 2.4
	trail_lf = 24
	anchor_frac = 0.5
	drift_x = 0.09
	spin1_rate = -0.6  # G3.7: negative rate = counter-rotating rings
	spin2_rate = -0.8
	flower_rate = -0.2
	hit_flash_decay = 0.05
	tele_freq = 20.0
	ring_fx = true
	enter_delay_fixed = 60
	spin_t_rate = 0.28
	glow_r = 16.0
	dot_r = 6.0

const PATTERNS := {
	1: ["pent_wave", "aimed_lance"],
	2: ["pent_wave", "aimed_lance", "homing_swarm"],
	3: ["aegis_vortex", "homing_swarm", "aimed_lance"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 34.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

func hp_ramp() -> Array:
	# HP colour: emerald -> teal -> red
	return [Color(0.15, 0.9, 0.55), Color(0.1, 0.65, 0.75), Color(1.0, 0.15, 0.3)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "AEGIS  PHASE  %d" % p, "sub": "THE ICOSAHEDRON TURNS",
			"col": Color(0.2, 0.95, 0.6), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(42, 100 - phase * 14)

# The Aegis drifts a FIGURE-EIGHT (crosses the vertical centerline), not the
# base sine bob - the one movement override in the roster.
func _update_fight(target: Vector2) -> void:
	angle += 1.0
	var speed_mult := 1.0 + (phase - 1) * 0.4
	var t := float(Time.get_ticks_msec()) * 0.001 * speed_mult
	position.y = Game.HEIGHT * 0.5 + sin(t) * 120.0 + sin(t * 2.0) * 40.0 * (1.0 + (phase - 1) * 0.3)
	position.x -= drift_x * speed_mult * Game.total_mult("enemy_speed")
	_check_phase()
	attack_timer -= 1
	if attack_timer <= 0:
		_schedule_attack()

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"pent_wave":
			_fire_pent_wave(g)
		"aimed_lance":
			_fire_aimed_lance(g, target)
		"homing_swarm":
			_fire_homing_swarm(g)
		"aegis_vortex":
			_fire_aegis_vortex(g)

# Ring of 10 with a wide gap - the icosahedron's 10 vertices, one missing.
func _fire_pent_wave(g) -> void:
	var n := 10
	var speed := (2.6 + phase * 0.45) * Game.total_mult("bullet_speed")
	var gap_a := randf() * TAU
	var gap_w := 0.55 - phase * 0.05
	for i in n:
		var a := TAU * float(i) / float(n)
		var d := absf(wrapf(a - gap_a, -PI, PI))
		if d < gap_w:
			continue
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

# Three piercing lances aimed at the player, slight fan.
func _fire_aimed_lance(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var speed := (4.2 + phase * 0.6) * Game.total_mult("bullet_speed")
	for i in 3:
		var a := base_a + (float(i) - 1.0) * 0.16
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

# Homing orbs that curve toward the player.
func _fire_homing_swarm(g) -> void:
	var n := 3 + phase
	var speed := (2.2 + phase * 0.3) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v, 0.05 + phase * 0.012, 360)

# Phase 3: staggered counter-rotating rings - a vortex.
func _fire_aegis_vortex(g) -> void:
	for burst in 3:
		var n := 8 + phase * 2
		var speed := (2.3 + phase * 0.4) * Game.total_mult("bullet_speed")
		var base_a := float(burst) * 0.618
		for i in n:
			var a := base_a + TAU * float(i) / float(n)
			var v := Vector2.from_angle(a) * speed
			g.spawn_enemy_bullet(position, v)

# G3.2 fallback: the icosahedron shield dome.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	var d: Dictionary = Fx3d.solid_data("ico")
	Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
