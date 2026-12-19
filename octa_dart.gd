class_name OctaDart
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

# A fast octahedron that darts across in a tight zigzag. Fragile, quick, drops XP.
var active := true
var hit_flash := 0.0
var hp := 1
var drop_type := "xp"
var drop_chance := 0.35
var shard_base := 1  # R4 trim (-50%): essence economy rebalance
var phase := 0.0
var base_y := 0.0

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 1.0))   # BALANCE2: hits-to-kill model

# G3.1 pipeline proof: this enemy's VISUALS are a real MeshInstance3D proxy in
# world3d's 3-D scene (depth, lighting, emission vs the backdrop); the 2-D
# _draw and all collision stay exactly as they were. register/unregister are
# called from _ready/_exit_tree so every spawn path wires itself up.
func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(80.0, Game.HEIGHT - 80.0))
	base_y = position.y
	phase = randf() * TAU
	if game != null and game.world3d != null:
		game.world3d.register_entity(self)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

# spin/tilt handed to the 3-D proxy each frame (same language as the old draw)
func dart_visual() -> Basis:
	var t := float(Time.get_ticks_msec()) / 1000.0
	return Basis(Vector3.UP, t * 0.7) * Basis(Vector3.RIGHT, -0.5)

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	position.x -= 4.6 * Game.total_mult("enemy_speed") * elite_speed
	phase += 0.16
	position.y = base_y + sin(phase) * 70.0
	if position.x < -60.0:
		active = false

func _draw() -> void:
	# G3.1: once the 3-D proxy owns this enemy, the 2-D chroma draw is retired
	# (collision/hit math stays 2-D exactly as before)
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.25 + t * 0.05, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("octa")
	Fx3d.chroma(self, Vector2.ZERO, 20.0, t * 0.7, -0.5, hue, sat, 1.0, 1.3, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 24.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 26.0
