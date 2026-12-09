class_name EnemyBullet
extends Node2D

# A hostile shot fired by StarNova. Red-hot orb with a short trail.
var vel := Vector2.ZERO
var life := 240
var homing := 0.0  # steering strength toward the player, 0 = straight

func update(target: Vector2 = Vector2.ZERO) -> void:
	if homing > 0.0 and target != Vector2.ZERO:
		var desired := (target - position).normalized() * vel.length()
		vel = vel.lerp(desired, homing)
	position += vel
	life -= 1

func _process(_delta: float) -> void:
	# Depth staging (G1.1): bullets shrink with distance like everything else.
	var s := Fx3d.stage(position.y).x
	scale = Vector2(s, s)
	queue_redraw()

func _draw() -> void:
	var c := Color(1.0, 0.25, 0.4)
	var back := -vel.normalized() * 14.0
	var g := c
	g.a = 0.35
	draw_line(Vector2.ZERO, back, g, 7.0)
	var m := c
	m.a = 0.75
	draw_line(Vector2.ZERO, back, m, 3.0)
	draw_line(Vector2.ZERO, back, c, 1.5)
	draw_circle(Vector2.ZERO, 4.5, c.lerp(Color.WHITE, 0.5))
	var halo := c
	halo.a = 0.30
	draw_circle(Vector2.ZERO, 8.0, halo)
