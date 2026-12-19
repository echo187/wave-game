class_name StarNova
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

# A gold stellated-dodecahedron star. Drifts in slowly and fires aimed shots
# at the player. The first shooter in the game. Drops Weapon.
var active := true
var hit_flash := 0.0
var hp := 3
var drop_type := "weapon"
var drop_chance := 0.25
var shard_base := 3  # R4 trim (-40%): essence economy rebalance
var fire_timer := 50.0
var phase := 0.0
var base_y := 0.0

func _ready() -> void:
	position = Vector2(Game.WIDTH + 80.0, randf_range(120.0, Game.HEIGHT - 120.0))
	# G3.3: 3-D stellated-star proxy (px = 2x star_chroma radius 24)
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "nova", 48.0)
	base_y = position.y
	phase = randf() * TAU

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.13 + t * 0.05, 1.0)
	return {"basis": Basis(Vector3.UP, t * 0.4) * Basis(Vector3.RIGHT, -0.5),
			"col": Color.from_hsv(hue, 0.9, 1.0)}

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 4.0))   # BALANCE2: hits-to-kill model

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	position.x -= 1.3 * Game.total_mult("enemy_speed") * elite_speed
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
		if g != null and g.tactics != null:
			g.tactics.on_shot(self)   # N7: volley sync - squad-mate timers snap to this beat

func _draw() -> void:
	# G3.3: the 3-D proxy owns the visual now; 2-D star chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.13 + t * 0.05, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	Fx3d.star_chroma(self, Vector2.ZERO, 24.0, t * 0.4, -0.5, hue, sat, 1.0, 1.4, 0.18, 0.85)

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 30.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 32.0
