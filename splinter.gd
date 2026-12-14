class_name Splinter
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B3 archetype 10b: the shard-bites. One hitpoint, no drops, and they home —
# softly. Spawned by the splitter's death (main.gd), they burn out after a
# few seconds if nothing reaches the player.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 1
var drop_type := ""
var drop_chance := 0.0
var shard_base := 1
var vel := Vector2.ZERO
var life := 300
var spin := 0.0

func setup(_lvl: int) -> void:
	pass  # splinters don't scale — they're ammunition, not enemies

func _ready() -> void:
	if vel == Vector2.ZERO:
		vel = Vector2.from_angle(randf() * TAU) * 2.0
	spin = randf() * TAU
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "splinter", 22.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	return {"basis": Basis(Vector3.UP, t * 4.0 + spin),
			"col": Color.from_hsv(0.09, 0.9, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	life -= 1
	if life <= 0:
		active = false
		return
	# soft homing: steer toward the player, capped speed
	var want: Vector2 = (target - position).normalized() * 3.4
	vel = vel.lerp(want, 0.04) * Game.total_mult("enemy_speed") * elite_speed
	position += vel
	position.x = clampf(position.x, -40.0, Game.WIDTH + 40.0)
	position.y = clampf(position.y, 12.0, Game.HEIGHT - 12.0)

func _draw() -> void:
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("tetra")
	Fx3d.chroma(self, Vector2.ZERO, 9.0, t * 4.0, spin, 0.09, sat, 1.0, 1.2, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

func hit_radius() -> float:
	return 10.0

func check_hit(b: Vector2) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= 1
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 12.0
