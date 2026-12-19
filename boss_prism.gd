class_name BossPrism
extends BossBase

# R8 boss 6: VORTEX PRISM. Octahedron (magenta), the roster's spinner:
# fastest counter-rotating rings and refracting spiral patterns whose arm
# angle advances with every cast. Drops the PRISM SPIRAL. State machine /
# phases / colour language live in BossBase.

func _init() -> void:
	boss_name = "VORTEX PRISM"
	weapon_id = "prism_spiral"
	radius = 120.0
	proxy_kind = "prism"
	enter_x_off = 230.0
	enter_stop = 0.7
	entry_y_frac = 0.44
	trail_col = Color(1.0, 0.35, 0.85)
	trail_off = 48.0
	trail_sz = 2.2
	trail_lf = 22
	anchor_frac = 0.44
	bob_a = 95.0
	bob_b = 30.0
	drift_x = 0.12
	spin1_rate = 1.4     # fastest spinner in the roster
	spin2_rate = -1.6
	flower_rate = 0.5
	hit_flash_decay = 0.05
	tele_freq = 22.0
	ring_fx = true
	enter_delay_fixed = 60
	spin_t_rate = 0.4
	glow_r = 14.0
	dot_r = 5.0

# Spiral arms rotate one golden step per cast — stored on the boss, not time.
var arm_phase := 0.0

const PATTERNS := {
	1: ["spiral_arms", "prism_fan"],
	2: ["spiral_arms", "prism_fan", "vortex_twin"],
	3: ["spiral_arms", "prism_fan", "vortex_twin", "photon_storm"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 28.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

func hp_ramp() -> Array:
	# magenta -> violet -> red
	return [Color(1.0, 0.35, 0.85), Color(0.7, 0.25, 1.0), Color(1.0, 0.15, 0.1)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "PRISM  PHASE  %d" % p, "sub": "EVERY ANGLE REFRACTS",
			"col": Color(1.0, 0.35, 0.85), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(38, 96 - phase * 14)

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"spiral_arms":
			_fire_spiral_arms(g)
		"prism_fan":
			_fire_prism_fan(g, target)
		"vortex_twin":
			_fire_vortex_twin(g)
		"photon_storm":
			_fire_photon_storm(g, target)

# Three arms of 4 refracting bolts; the whole spiral steps one golden angle
# per cast, so consecutive casts sweep across the arena.
func _fire_spiral_arms(g) -> void:
	var speed := (2.8 + phase * 0.4) * Game.total_mult("bullet_speed")
	for arm in 3:
		for k in 4:
			var a := arm_phase + TAU * float(arm) / 3.0 + float(k) * 0.14
			g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed * (0.85 + 0.15 * float(k)))
	arm_phase = fposmod(arm_phase + 0.618 * TAU / 3.0, TAU)

# Aimed 7-fan, the refraction spread.
func _fire_prism_fan(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var speed := (3.2 + phase * 0.45) * Game.total_mult("bullet_speed")
	for i in 7:
		var a := base_a + (float(i) - 3.0) * 0.15
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)

# Counter-rotating twin rings — the vortex signature.
func _fire_vortex_twin(g) -> void:
	var n := 10 + phase * 2
	var speed := (2.4 + phase * 0.35) * Game.total_mult("bullet_speed")
	for i in n:
		var a := TAU * float(i) / float(n)
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)
		g.spawn_enemy_bullet(position, Vector2.from_angle(-a + 0.3) * speed * 0.8)

# Phase 3: scattered photon field plus four aimed seekers.
func _fire_photon_storm(g, target: Vector2) -> void:
	var speed := (3.0 + phase * 0.4) * Game.total_mult("bullet_speed")
	for i in 12:
		var a := randf() * TAU
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)
	var base_a := (target - position).angle()
	for off in [-0.5, -0.17, 0.17, 0.5]:
		g.spawn_enemy_bullet(position, Vector2.from_angle(base_a + off) * (2.0 + phase * 0.2) * Game.total_mult("bullet_speed"), 0.035, 300)

# G3.2 fallback: the octa core.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	var d: Dictionary = Fx3d.solid_data("octa")
	Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
