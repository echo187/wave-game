class_name HexSkitter
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# G4.1 dodge archetype: the emerald cube drifts toward the player's line and
# slips sideways whenever a player bullet homes in on it. Can't hit it,
# can't stop it.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 2
var drop_type := "xp"
var drop_chance := 0.30
var shard_base := 4  # R4 trim (-33%): essence economy rebalance
var phase := 0.0
var base_y := 0.0
var dodge := Vector2.ZERO   # decaying slip impulse
var dodge_cd := 0.0
var dodges := 0             # test seam: successful slips this lifetime

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 2.5))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(80.0, Game.HEIGHT - 80.0))
	base_y = position.y
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "skitter", 36.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	return {"basis": Basis(Vector3.UP, t * 1.3) * Basis(Vector3.RIGHT, 0.4),
			"col": Color.from_hsv(0.45, 0.85, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	position.x -= 2.2 * sp
	position.x += dodge.x
	dodge.x *= 0.78
	phase += 0.05
	base_y = move_toward(base_y, target.y, 0.5)
	base_y += dodge.y
	dodge.y *= 0.78
	position.y = clampf(base_y + sin(phase) * 24.0, 24.0, Game.HEIGHT - 24.0)
	if dodge_cd > 0.0:
		dodge_cd -= 1.0
	elif game != null:
		for b in game.bullets:
			var to: Vector2 = position - b.position
			var dist: float = to.length()
			if dist < 110.0 and dist > 0.0 and b.vel.normalized().dot(to / dist) > 0.25:
				var perp: Vector2 = b.vel.orthogonal().normalized()
				var side := signf(perp.dot(to))
				if side == 0.0:
					side = 1.0
				dodge = perp * side * 14.0
				dodge_cd = 40.0
				dodges += 1
				break
	if position.x < -60.0:
		active = false

func _draw() -> void:
	# 3-D proxy owns the visual; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.45 + t * 0.06, 1.0)
	var sat := 0.85 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("hexa")
	Fx3d.chroma(self, Vector2.ZERO, 18.0, t * 1.3, 0.4, hue, sat, 1.0, 1.2, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 20.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 22.0
