class_name OctaDart
extends Node2D

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

# A fast octahedron that darts across in a tight zigzag. Fragile, quick, drops XP.
var active := true
var hit_flash := 0.0
var hp := 1
var drop_type := "xp"
var drop_chance := 0.35
var shard_base := 2
var phase := 0.0
var base_y := 0.0

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(80.0, Game.HEIGHT - 80.0))
	base_y = position.y
	phase = randf() * TAU

func setup(lvl: int) -> void:
	hp = 1 + (lvl - 1) / 4

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	position.x -= 4.6 * Game.total_mult("enemy_speed")
	phase += 0.16
	position.y = base_y + sin(phase) * 70.0
	if position.x < -60.0:
		active = false

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.25 + t * 0.05, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("octa")
	Fx3d.chroma(self, Vector2.ZERO, 20.0, t * 0.7, -0.5, hue, sat, 1.0, 1.3, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

func check_hit(b: Vector2) -> bool:
	if b.distance_to(position) < 24.0:
		hit_flash = 1.0
		hp -= 1
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 26.0
