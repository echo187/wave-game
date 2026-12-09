class_name IcoSpinner
extends Node2D

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

# A violet icosahedron that weaves in a wide sine. Medium HP, drops Speed.
var active := true
var hit_flash := 0.0
var hp := 2
var drop_type := "speed"
var drop_chance := 0.25
var shard_base := 3
var phase := 0.0
var base_y := 0.0

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(100.0, Game.HEIGHT - 100.0))
	base_y = position.y
	phase = randf() * TAU

func setup(lvl: int) -> void:
	hp = 2 + (lvl - 1) / 3

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	position.x -= 2.2 * Game.total_mult("enemy_speed")
	phase += 0.07
	position.y = base_y + sin(phase) * 140.0
	if position.x < -60.0:
		active = false

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.75 + t * 0.05, 1.0)
	var sat := 0.85 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("ico")
	Fx3d.chroma(self, Vector2.ZERO, 26.0, t * 0.55, -0.5, hue, sat, 1.0, 1.3, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

func check_hit(b: Vector2) -> bool:
	if b.distance_to(position) < 28.0:
		hit_flash = 1.0
		hp -= 1
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 30.0
