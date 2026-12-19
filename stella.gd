class_name StellaWarden
extends Node2D

# B14 - STELLATED family: the stellated warden. A small stellated
# dodecahedron that runs a spike cycle: it hangs SOFT for most of the cycle
# (vulnerable, small contact hull), then locks its thorns out - bullets
# shatter off the spikes and the contact radius grows. Between volleys it
# also lobs a slow six-way radial ring, rotating with the spike clock.

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main

var active := true
var hit_flash := 0.0
var hp := 5
var drop_type := "stamina"
var drop_chance := 0.22
var shard_base := 4
var phase := 0.0
var base_y := 0.0
var spike_clock := 0.0   # frames since spawn; Game.stella_spiked() reads it
var fire_timer := 70.0

const SOFT_R := 28.0     # contact radius while soft
const SPIKED_R := 40.0   # thorns reach past the soft hull
const BURST_SPEED := 4.4 # deliberate: the radial ring is a dodge puzzle
const BURST_N := 6

func _ready() -> void:
	position = Vector2(Game.WIDTH + 80.0, randf_range(130.0, Game.HEIGHT - 130.0))
	# B14: 3-D stellated-dodeca proxy (spikes at the 12 face centres)
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "stella", 76.0)
	base_y = position.y
	phase = randf() * TAU
	spike_clock = randf() * Game.STELLA_PERIOD  # desync the packs

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func spiked() -> bool:
	return Game.stella_spiked(spike_clock)

func entity_visual() -> Dictionary:
	# Soft: slow lazy turn in the family violet. Spiked: fast spin, hull
	# swells with the thorns, colour runs hot toward the shard-red alarm.
	var t := float(Time.get_ticks_msec()) / 1000.0
	var sp := spiked()
	var col := Palette.hsv("stella", 0.83, 0.85, 1.0)
	if sp:
		col = col.lerp(Color(1.0, 0.35, 0.3), 0.55)
	return {"basis": Basis(Vector3.UP, t * (2.2 if sp else 0.5)) * Basis(Vector3.RIGHT, 0.6),
			"scale": 1.16 if sp else 1.0, "col": col}

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 6.0))   # BALANCE2: hits-to-kill model

func update(target: Vector2) -> void:
	spike_clock += 1.0
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	position.x -= 1.0 * Game.total_mult("enemy_speed") * elite_speed
	phase += 0.035
	position.y = base_y + sin(phase) * 36.0
	if position.x < -90.0:
		active = false
	# Volleys only while on screen; the ring's angle rides the spike clock so
	# the burst visibly correlates with the thorns locking out.
	fire_timer -= 1.0
	if fire_timer <= 0.0 and position.x < Game.WIDTH - 60.0 and position.x > 100.0:
		radial_burst()
		fire_timer = 90.0 + randf() * 50.0

func radial_burst() -> void:
	# Slow six-way thorn ring - no difficulty multipliers on purpose: the
	# pattern is the threat, and a fixed speed keeps it readable at NG+.
	var g = game
	if g == null or not g.has_method("spawn_enemy_bullet"):
		return
	var rot := TAU * (fposmod(spike_clock, Game.STELLA_PERIOD) / Game.STELLA_PERIOD)
	for k in BURST_N:
		var a := rot + TAU * float(k) / float(BURST_N)
		g.spawn_enemy_bullet(position, Vector2.from_angle(a) * BURST_SPEED)
	if g.has_method("play_sound"):
		g.play_sound("enemy_shot")

func _draw() -> void:
	# 2-D fallback only: soft = quiet ring outline, spiked = starburst spokes.
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var col := Palette.hsv("stella", 0.83, 0.85 * (1.0 - hit_flash), 1.0)
	if spiked():
		for k in 6:
			var a := TAU * float(k) / 6.0
			draw_line(Vector2.ZERO, Vector2.from_angle(a) * SPIKED_R, col, 3.0)
	else:
		draw_arc(Vector2.ZERO, SOFT_R, 0, TAU, 32, col, 2.5)

# P2 swept-collision sphere; check_hit() is the damage authority.
func hit_radius() -> float:
	return SPIKED_R if spiked() else SOFT_R

func check_hit(b: Vector2, dmg := 1) -> bool:
	var r: float = SPIKED_R if spiked() else SOFT_R
	if b.distance_to(position) < r:
		if spiked():
			hit_flash = 1.0   # thorns shatter the shot - feedback, no damage
			return false
		hit_flash = 1.0
		hp -= maxi(1, dmg)   # BALANCE2: was never decremented - unkillable
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	var r: float = SPIKED_R if spiked() else SOFT_R
	return p.distance_to(position) < r
