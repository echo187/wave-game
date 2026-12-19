class_name Splitter
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B3 archetype 10a: the amber icosahedron. Slow, fat, and it bursts into three
# splinters on death. Killing it is only half the problem.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 3
var drop_type := "shield"
var drop_chance := 0.15
var shard_base := 3
var phase := 0.0
var base_y := 0.0

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 3.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(120.0, Game.HEIGHT - 120.0))
	base_y = position.y
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "splitter", 52.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	return {"basis": Basis(Vector3.UP, t * 0.8) * Basis(Vector3.RIGHT, t * 0.5),
			"col": Color.from_hsv(0.09, 0.85, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	position.x -= 1.6 * sp
	phase += 0.03
	base_y += sin(phase * 0.7) * 0.6
	position.y = clampf(base_y + sin(phase) * 30.0, 30.0, Game.HEIGHT - 30.0)
	if position.x < -80.0:
		active = false

func _draw() -> void:
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var sat := 0.85 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("ico")
	Fx3d.chroma(self, Vector2.ZERO, 22.0, t * 0.8, t * 0.5, 0.09, sat, 1.0, 1.2, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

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
