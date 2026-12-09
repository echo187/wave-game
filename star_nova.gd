class_name StarNova
extends Node2D

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

# A gold stellated-dodecahedron star. Drifts in slowly and fires aimed shots
# at the player. The first shooter in the game. Drops Weapon.
var active := true
var hit_flash := 0.0
var hp := 3
var drop_type := "weapon"
var drop_chance := 0.25
var shard_base := 5
var fire_timer := 50.0
var phase := 0.0
var base_y := 0.0

func _ready() -> void:
	position = Vector2(Game.WIDTH + 80.0, randf_range(120.0, Game.HEIGHT - 120.0))
	base_y = position.y
	phase = randf() * TAU
	fire_timer = 40.0 + randf() * 40.0

func setup(lvl: int) -> void:
	hp = 3 + (lvl - 1) / 2

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	position.x -= 1.3 * Game.total_mult("enemy_speed")
	phase += 0.04
	position.y = base_y + sin(phase) * 40.0
	if position.x < -80.0:
		active = false
	# fire an aimed shot when on screen
	fire_timer -= 1.0
	if fire_timer <= 0.0 and position.x < Game.WIDTH - 60.0 and position.x > 100.0:
		var dir := (target - position).normalized()
		var g = game
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, dir * 5.2 * Game.total_mult("bullet_speed"))
			g.play_sound("enemy_shot")
		fire_timer = 80.0 + randf() * 40.0

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.13 + t * 0.05, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	Fx3d.star_chroma(self, Vector2.ZERO, 24.0, t * 0.4, -0.5, hue, sat, 1.0, 1.4, 0.18, 0.85)

func check_hit(b: Vector2) -> bool:
	if b.distance_to(position) < 30.0:
		hit_flash = 1.0
		hp -= 1
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 32.0
