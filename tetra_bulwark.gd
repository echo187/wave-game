class_name TetraBulwark
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# G4.1 slow-tank archetype: a huge indigo dodecahedron that crawls toward the
# player's line. No shots — its threat is mass and soak; drops health.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 12
var drop_type := "health"
var drop_chance := 0.30
var shard_base := 4  # R4 trim (-33%): essence economy rebalance
var phase := 0.0
var base_y := 0.0

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 7.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 90.0, randf_range(120.0, Game.HEIGHT - 120.0))
	base_y = position.y
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "bulwark", 84.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	return {"basis": Basis(Vector3.UP, t * 0.15) * Basis(Vector3.RIGHT, -0.35),
			"col": Color(0.6, 0.78, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	position.x -= 0.55 * Game.total_mult("enemy_speed") * elite_speed
	phase += 0.02
	base_y = move_toward(base_y, target.y, 0.4)
	position.y = clampf(base_y + sin(phase) * 12.0, 40.0, Game.HEIGHT - 40.0)
	if position.x < -100.0:
		active = false

func _draw() -> void:
	# 3-D proxy owns the visual; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.6 + t * 0.02, 1.0)
	var sat := 0.5 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("dodeca")
	Fx3d.chroma(self, Vector2.ZERO, 42.0, t * 0.15, -0.35, hue, sat, 1.0, 1.6, 0.2, 0.85, d["verts"], d["faces"], d["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 44.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 46.0
