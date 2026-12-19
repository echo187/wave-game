class_name DodecaGolem
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

# A slow crimson dodecahedron tank. High HP, drops Shield, and splits into
# two OctaDarts when destroyed.
var active := true
var hit_flash := 0.0
var hp := 6
var drop_type := "shield"
var drop_chance := 0.35
var shard_base := 4  # R4 trim (-33%): essence economy rebalance
var df := 1.0  # depth-staging scale (G1.1)

func _ready() -> void:
	position = Vector2(Game.WIDTH + 80.0, randf_range(140.0, Game.HEIGHT - 140.0))
	# G3.3: 3-D dodecahedron proxy (px = 2x chroma radius 42); kind "dodeca"
	# reuses the crimson-drift material + dodeca edge cage already in world3d
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "dodeca", 84.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.95 + t * 0.04, 1.0)
	return {"basis": Basis(Vector3.UP, t * 0.25) * Basis(Vector3.RIGHT, -0.45),
			"col": Color.from_hsv(hue, 0.9, 1.0)}

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 6.0))   # BALANCE2: hits-to-kill model

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.12, 0.0)
	queue_redraw()

func update() -> void:
	position.x -= 0.85 * Game.total_mult("enemy_speed") * elite_speed
	# Depth staging (G1.1): floor-anchored scale + horizon haze.
	var st := Fx3d.stage(position.y)
	df = st.x
	scale = Vector2(df, df)
	modulate = Color(1.0, 1.0, 1.0, st.y)
	if position.x < -80.0:
		active = false

func _draw() -> void:
	# G3.3: the 3-D proxy owns the visual now; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.95 + t * 0.04, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("dodeca")
	Fx3d.chroma(self, Vector2.ZERO, 42.0, t * 0.25, -0.45, hue, sat, 1.0, 1.5, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 36.0 * df

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 38.0 * df
