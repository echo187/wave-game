class_name EnemyBullet
extends Node2D

# A hostile shot fired by StarNova. Red-hot orb with a short trail.
var vel := Vector2.ZERO
var life := 240
var homing := 0.0  # steering strength toward the player, 0 = straight
var game  # G3.3b: back-ref to main, set at spawn; used to register the 3-D proxy

func update(target: Vector2 = Vector2.ZERO) -> void:
	if homing > 0.0 and target != Vector2.ZERO:
		var desired := (target - position).normalized() * vel.length()
		vel = vel.lerp(desired, homing)
	position += vel
	life -= 1

# G3.3b: 3-D handoff. The orb becomes a real spinning octa; 2-D keeps only the
# short trail line under it.
func _ready() -> void:
	if game != null and game.world3d != null:
		# P2: 12px was near-invisible at the floor camera distance; sized with
		# the player bolts (see Projectile.proxy_px) so volleys read as heads
		game.world3d.register_entity_as(self, "ebullet", 36.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	return {"basis": Basis(Vector3.UP, float(Time.get_ticks_msec()) / 1000.0 * 8.0),
			"col": Color(1.0, 0.25, 0.4)}

func _process(_delta: float) -> void:
	# Depth staging (G1.1): bullets shrink with distance like everything else.
	var s := Fx3d.stage(position.y).x
	scale = Vector2(s, s)
	queue_redraw()

func _draw() -> void:
	# G3.3b: the 3-D octa proxy owns the orb; 2-D keeps only the short trail
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		var tc := Color(1.0, 0.25, 0.4)
		tc.a = 0.35
		draw_line(Vector2.ZERO, -vel.normalized() * 14.0, tc, 7.0)
		return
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
