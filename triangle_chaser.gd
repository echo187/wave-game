class_name TriangleChaser
extends Node2D

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

var active := true
var angle := 0.0
var hit_flash := 0.0
var hp := 1
var power := 1.0
# signature drop: fast enemy -> speed
var drop_type := "speed"
var drop_chance := 0.30
var shard_base := 3

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(90.0, Game.HEIGHT - 90.0))

func setup(lvl: int) -> void:
	hp = 1 + (lvl - 1) / 3
	power = 1.0 + (lvl - 1) * 0.10

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	position.x -= 3.0 * power * Game.total_mult("enemy_speed")
	position.y += clampf((target.y - position.y) * 0.03, -2.6, 2.6) * power
	angle += 5.0
	if position.x < -60.0:
		active = false

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# identity: hot-orange chaser (warm = threat; the cool cyan ship is the only calm thing)
	var hue := fposmod(0.07 + t * 0.05, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("tetra")
	Fx3d.chroma(self, Vector2.ZERO, 34.0, t * 0.5, -0.5, hue, sat, 1.0, 1.4, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

func check_hit(b: Vector2) -> bool:
	if b.distance_to(position) < 30.0:
		hit_flash = 1.0
		hp -= 1
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 30.0