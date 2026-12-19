class_name TriangleChaser
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

var active := true
var angle := 0.0
var hit_flash := 0.0
var hp := 1
var power := 1.0
# signature drop: fast enemy -> speed
var drop_type := "speed"
var drop_chance := 0.30
var shard_base := 2  # R4 trim (-33%): essence economy rebalance

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(90.0, Game.HEIGHT - 90.0))
	# G3.3: hand the visual to the 3-D proxy (tetra, same size language: px = 2x chroma radius)
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "chaser", 68.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

# spin/tilt/hue handed to the 3-D proxy each frame (same language as the old draw)
func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.07 + t * 0.05, 1.0)
	return {"basis": Basis(Vector3.UP, t * 0.5) * Basis(Vector3.RIGHT, -0.5),
			"col": Color.from_hsv(hue, 0.9, 1.0)}

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 1.0))   # BALANCE2: hits-to-kill model
	power = 1.0 + (lvl - 1) * 0.10

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	position.x -= 3.0 * power * Game.total_mult("enemy_speed") * elite_speed
	position.y += clampf((target.y - position.y) * 0.03, -2.6, 2.6) * power
	angle += 5.0
	if position.x < -60.0:
		active = false

func _draw() -> void:
	# G3.3: the 3-D proxy owns the visual now; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	# identity: hot-orange chaser (warm = threat; the cool cyan ship is the only calm thing)
	var hue := fposmod(0.07 + t * 0.05, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("tetra")
	Fx3d.chroma(self, Vector2.ZERO, 34.0, t * 0.5, -0.5, hue, sat, 1.0, 1.4, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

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
	return p.distance_to(position) < 30.0