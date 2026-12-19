class_name IcoSpinner
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

# A violet icosahedron that weaves in a wide sine. Medium HP, drops Speed.
var active := true
var hit_flash := 0.0
var hp := 2
var drop_type := "speed"
var drop_chance := 0.25
var shard_base := 2  # R4 trim (-33%): essence economy rebalance
var phase := 0.0
var base_y := 0.0
var df := 1.0  # depth-staging scale (G1.1)

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(100.0, Game.HEIGHT - 100.0))
	# G3.3: 3-D icosahedron proxy (px = 2x chroma radius 26)
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "spinner", 52.0)
	base_y = position.y
	phase = randf() * TAU

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.75 + t * 0.05, 1.0)
	return {"basis": Basis(Vector3.UP, t * 0.55) * Basis(Vector3.RIGHT, -0.5),
			"col": Color.from_hsv(hue, 0.85, 1.0)}

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 2.5))   # BALANCE2: hits-to-kill model

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	position.x -= 2.2 * Game.total_mult("enemy_speed") * elite_speed
	phase += 0.07
	position.y = base_y + sin(phase) * 140.0
	# Depth staging (G1.1): ride the perspective floor — small + hazy near
	# the horizon, big + crisp near the camera; hitboxes scale to match.
	var st := Fx3d.stage(position.y)
	df = st.x
	scale = Vector2(df, df)
	modulate = Color(1.0, 1.0, 1.0, st.y)
	if position.x < -60.0:
		active = false

func _draw() -> void:
	# G3.3: the 3-D proxy owns the visual now; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.75 + t * 0.05, 1.0)
	var sat := 0.85 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("ico")
	Fx3d.chroma(self, Vector2.ZERO, 26.0, t * 0.55, -0.5, hue, sat, 1.0, 1.3, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 28.0 * df

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 30.0 * df
