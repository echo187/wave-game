class_name BossHydra
extends BossBase

# R8 boss 4: FRACTAL HYDRA. Hexa core with three orbiting "head" emitters
# (lime). Signature: multi-origin volleys — patterns fire from offset head
# positions around the core, so the bullet field arrives from three angles
# at once. Drops the HYDRA VOLLEY blaster. State machine / phases / colour
# language / world3d hookup live in BossBase; this script is behaviour only.

func _init() -> void:
	boss_name = "FRACTAL HYDRA"
	weapon_id = "hydra_volley"
	radius = 130.0
	proxy_kind = "hydra"
	enter_x_off = 240.0
	enter_stop = 0.7
	entry_y_frac = 0.46
	trail_col = Color(0.7, 0.95, 0.25)
	trail_off = 50.0
	trail_sz = 2.2
	trail_lf = 22
	anchor_frac = 0.46
	bob_a = 80.0
	bob_b = 34.0
	drift_x = 0.13
	spin1_rate = 0.9
	spin2_rate = -0.7
	flower_rate = 0.3
	hit_flash_decay = 0.045
	tele_freq = 17.0
	ring_fx = true
	enter_delay_fixed = 70
	spin_t_rate = 0.3
	glow_r = 15.0
	dot_r = 5.5

# The three heads: fixed offsets from the core, rotating with the body angle
# so the volley origins sweep as the fight goes on.
const HEAD_OFFS := [
	Vector2(64.0, -40.0),
	Vector2(-64.0, 40.0),
	Vector2(0.0, -70.0),
]

const PATTERNS := {
	1: ["head_spit", "spore_aim"],
	2: ["head_spit", "spore_aim", "regrow_fan"],
	3: ["head_spit", "regrow_fan", "fractal_torrent", "spore_aim"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 32.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

func hp_ramp() -> Array:
	# chartreuse -> moss -> red
	return [Color(0.72, 0.95, 0.2), Color(0.25, 0.75, 0.5), Color(1.0, 0.15, 0.1)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "HYDRA  PHASE  %d" % p, "sub": "CUT ONE HEAD, TWO RETURN",
			"col": Color(0.7, 0.95, 0.25), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(44, 104 - phase * 15)

# Head origins for this frame: base offsets rotated by the slow body angle.
func _head_pos(i: int) -> Vector2:
	var off: Vector2 = HEAD_OFFS[i % HEAD_OFFS.size()]
	var a := angle * 0.02
	return position + off.rotated(a)

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"head_spit":
			_fire_head_spit(g, target)
		"spore_aim":
			_fire_spore_aim(g, target)
		"regrow_fan":
			_fire_regrow_fan(g)
		"fractal_torrent":
			_fire_fractal_torrent(g, target)

# Each head spits a 3-fang aimed burst — three volleys, three origins.
func _fire_head_spit(g, target: Vector2) -> void:
	var speed := (3.4 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in HEAD_OFFS.size():
		var hp_pos: Vector2 = _head_pos(i)
		var base_a := (target - hp_pos).angle()
		for k in 3:
			var a := base_a + (float(k) - 1.0) * 0.22
			g.spawn_enemy_bullet(hp_pos, Vector2.from_angle(a) * speed)

# Aimed 5-fan spores from the core.
func _fire_spore_aim(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var speed := (2.8 + phase * 0.4) * Game.total_mult("bullet_speed")
	for i in 5:
		var a := base_a + (float(i) - 2.0) * 0.18
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)

# Ring of 12 with a wide regrowth gap — the gap NARROWS each phase.
func _fire_regrow_fan(g) -> void:
	var n := 12
	var speed := (2.4 + phase * 0.35) * Game.total_mult("bullet_speed")
	var gap_a := randf() * TAU
	var gap_w := 0.85 - phase * 0.15
	for i in n:
		var a := TAU * float(i) / float(n) + angle * 0.05
		if absf(wrapf(a - gap_a, -PI, PI)) < gap_w:
			continue
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)

# Phase 3: full torrent — twin counter-spinning rings plus aimed head fangs.
func _fire_fractal_torrent(g, target: Vector2) -> void:
	var n := 14
	var speed := (2.2 + phase * 0.4) * Game.total_mult("bullet_speed")
	for ring in 2:
		var base_a := float(ring) * 0.314  # golden-ish offset between rings
		var s := speed * (1.0 if ring == 0 else 1.25)
		for i in n:
			var a := base_a + TAU * float(i) / float(n)
			g.spawn_enemy_bullet(position, Vector2.from_angle(a) * s)
	_fire_head_spit(g, target)

# G3.2 fallback: the hexa hive core.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	var d: Dictionary = Fx3d.solid_data("hexa")
	Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
