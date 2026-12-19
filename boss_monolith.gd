class_name BossMonolith
extends BossBase

# R8 boss 8: MONOLITH NULL. Upright tetra (void violet), the roster's
# finale: slow, deliberate, and the only boss with an extra red phase-3
# tint on top of the shared colour language. Signature: seeking void orbs
# and erasing walls with one moving gap. Drops the NULL VOID. State machine
# / phases / colour language live in BossBase.

func _init() -> void:
	boss_name = "MONOLITH NULL"
	weapon_id = "null_void"
	radius = 150.0
	proxy_kind = "monolith"
	enter_x_off = 320.0
	enter_stop = 0.64
	entry_y_frac = 0.5
	trail_col = Color(0.55, 0.3, 0.9)
	trail_off = 62.0
	trail_sz = 2.6
	trail_lf = 28
	anchor_frac = 0.5
	bob_a = 40.0
	bob_b = 14.0
	drift_x = 0.06
	drift_clamp = 0.3
	telegraph_bob = false   # it does not bob while winding up — it only waits
	spin1_rate = 0.3
	spin2_rate = -0.22
	flower_rate = 0.06
	phase3_tint = 0.4       # extra red lerp in phase 3, on top of the ramp
	hit_flash_decay = 0.03
	tele_freq = 8.0         # slow, ominous telegraph pulse
	ring_fx = true
	enter_delay_fixed = 100
	spin_t_rate = 0.1
	glow_r = 17.0
	dot_r = 6.5

const PATTERNS := {
	1: ["void_orbs", "erase_fan"],
	2: ["void_orbs", "erase_fan", "null_wall"],
	3: ["void_orbs", "erase_fan", "null_wall", "singularity"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 36.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

func hp_ramp() -> Array:
	# void violet -> deep indigo -> red
	return [Color(0.45, 0.3, 0.75), Color(0.3, 0.15, 0.5), Color(1.0, 0.15, 0.1)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "NULL  PHASE  %d" % p, "sub": "THE ERASURE DEEPENS",
			"col": Color(0.55, 0.3, 0.9), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(52, 112 - phase * 15)

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"void_orbs":
			_fire_void_orbs(g, target)
		"erase_fan":
			_fire_erase_fan(g, target)
		"null_wall":
			_fire_null_wall(g)
		"singularity":
			_fire_singularity(g, target)

# Slow seeking orbs — they curve, so strafing alone won't save you.
func _fire_void_orbs(g, target: Vector2) -> void:
	var n := 4 + phase
	var speed := (1.8 + phase * 0.25) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed, 0.045, 330)

# Wide, slow 9-fan aimed at the player — the erasure sweep.
func _fire_erase_fan(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var speed := (2.5 + phase * 0.35) * Game.total_mult("bullet_speed")
	for i in 9:
		var a := base_a - 0.75 + 1.5 * float(i) / 8.0
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)

# Wall with one gap that sits HIGHER each phase — the safe row climbs.
func _fire_null_wall(g) -> void:
	var rows := 10
	var gap := maxi(0, rows - 2 - phase * 2 + randi() % 2)
	var speed := (2.4 + phase * 0.3) * Game.total_mult("bullet_speed")
	for i in rows:
		if i == gap:
			continue
		var y := Game.HEIGHT * 0.1 + Game.HEIGHT * 0.8 * float(i) / float(rows - 1)
		g.spawn_enemy_bullet(Vector2(position.x + 100.0, y), Vector2(-speed, 0.0))

# Phase 3: dense slow ring of 20 + three fast homing cores.
func _fire_singularity(g, target: Vector2) -> void:
	var speed := (1.7 + phase * 0.2) * Game.total_mult("bullet_speed")
	for i in 20:
		var a := TAU * float(i) / 20.0
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)
	var base_a := (target - position).angle()
	for off in [-0.3, 0.0, 0.3]:
		g.spawn_enemy_bullet(position, Vector2.from_angle(base_a + off) * (4.2 + phase * 0.4) * Game.total_mult("bullet_speed"), 0.05, 260)

# G3.2 fallback: the upright tetra.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	var d: Dictionary = Fx3d.solid_data("tetra")
	Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
