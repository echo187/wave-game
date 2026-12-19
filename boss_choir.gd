class_name BossChoir
extends BossBase

# R8 boss 7: SHARD CHOIR. Stellated star (pale violet), the roster's
# floatiest mover — it drifts on a wide slow arc and chimes level_up on
# every phase turn (levelup_on_phase). Signature: concentric bell rings and
# staggered shard volleys. Drops the SHARD CHORUS. State machine / phases /
# colour language live in BossBase.

func _init() -> void:
	boss_name = "SHARD CHOIR"
	weapon_id = "shard_chorus"
	radius = 125.0
	proxy_kind = "choir"
	enter_x_off = 250.0
	enter_stop = 0.68
	entry_y_frac = 0.4
	trail_col = Color(0.8, 0.7, 1.0)
	trail_off = 50.0
	trail_sz = 2.0
	trail_lf = 24
	anchor_frac = 0.4
	bob_a = 130.0      # floatiest arc in the roster
	bob_b = 40.0
	drift_x = 0.08
	spin1_rate = 0.55
	spin2_rate = 0.75
	flower_rate = 0.35
	hit_flash_decay = 0.045
	tele_freq = 18.0
	ring_fx = true
	levelup_on_phase = true   # the choir CHIMES on phase turns
	enter_delay_fixed = 75
	spin_t_rate = 0.33
	glow_r = 15.0
	dot_r = 5.5

const PATTERNS := {
	1: ["bell_rings", "note_sweep"],
	2: ["bell_rings", "note_sweep", "resonance"],
	3: ["bell_rings", "note_sweep", "resonance", "shard_fall"],
}

func patterns_for(p: int) -> Array:
	return PATTERNS.get(p, PATTERNS[1])

func setup(lvl: int) -> void:
	hp = int(ceil((14.0 + lvl * 2.0) * 32.0))   # BALANCE2: TTK-vs-player-damage
	max_hp = hp

func hp_ramp() -> Array:
	# pale violet -> deep violet -> red
	return [Color(0.8, 0.7, 1.0), Color(0.55, 0.35, 0.95), Color(1.0, 0.15, 0.1)]

func phase_banner(p: int) -> Dictionary:
	return {"title": "CHOIR  PHASE  %d" % p, "sub": "THE STARS SING TOGETHER",
			"col": Color(0.8, 0.7, 1.0), "dur": 1.6}

func post_attack_cd() -> int:
	return maxi(42, 102 - phase * 15)

func _execute_pattern(target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"bell_rings":
			_fire_bell_rings(g)
		"note_sweep":
			_fire_note_sweep(g, target)
		"resonance":
			_fire_resonance(g, target)
		"shard_fall":
			_fire_shard_fall(g)

# Three concentric rings at staggered speeds — bells of one chord, one
# radius apart instead of one beat apart (instant, but reads as stagger).
func _fire_bell_rings(g) -> void:
	var n := 10 + phase * 2
	var base_speed := (2.0 + phase * 0.3) * Game.total_mult("bullet_speed")
	for ring in 3:
		var s := base_speed * (1.0 + 0.35 * float(ring))
		for i in n:
			var a := TAU * float(i) / float(n) + float(ring) * 0.2
			g.spawn_enemy_bullet(position, Vector2.from_angle(a) * s)

# A 9-note arc swept around the player's bearing.
func _fire_note_sweep(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var speed := (3.0 + phase * 0.4) * Game.total_mult("bullet_speed")
	for i in 9:
		var a := base_a - 0.6 + 1.2 * float(i) / 8.0
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)

# Slow ringing wall + fast aimed two-note stab — the resonance.
func _fire_resonance(g, target: Vector2) -> void:
	var n := 16
	var speed := (1.9 + phase * 0.25) * Game.total_mult("bullet_speed")
	for i in n:
		var a := TAU * float(i) / float(n)
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * speed)
	var base_a := (target - position).angle()
	var fast := (4.4 + phase * 0.5) * Game.total_mult("bullet_speed")
	for off in [-0.1, 0.1]:
		g.spawn_enemy_bullet(position, Vector2.from_angle(base_a + off) * fast)

# Phase 3: shards rain from above in violet.
func _fire_shard_fall(g) -> void:
	var n := 8 + phase * 2
	var speed := (3.2 + phase * 0.4) * Game.total_mult("bullet_speed")
	for i in n:
		var x := Game.WIDTH * (0.06 + 0.88 * randf())
		g.spawn_enemy_bullet(Vector2(x, -30.0), Vector2(0.0, speed))

# G3.2 fallback: the stellated star.
func _draw_solids(R: float, spin: float, hue: float, sat: float) -> void:
	Fx3d.star_chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.3, 0.8)
