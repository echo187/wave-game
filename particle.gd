class_name Particle
extends Node2D

var vel := Vector2.ZERO
var life := 255
var max_life := 255
var decay := 8
var col := Color.WHITE
var size := 2.0
var as_trail := false
var as_ring := false
var as_spark := false
var life_override := 0
var game: Node = null   # set by main at spawn; gates the 2-D fallback draw
var aim_dir := Vector2.INF  # R6.5: directional cone for sparks (charge-shot muzzles);
# sparks/defaults otherwise fan out on a random angle in _ready. Vector2.INF = unset.
                        # (G4a: world3d packs particles into its 3-D pools)

func _ready() -> void:
	var a := randf() * TAU
	if as_ring:
		vel = Vector2.ZERO
		life = 26
		decay = 1
	elif as_spark:
		if aim_dir != Vector2.INF:
			vel = aim_dir.rotated(randf_range(-0.42, 0.42)) * randf_range(9.0, 17.0)
		else:
			vel = Vector2.from_angle(a) * randf_range(7.0, 13.0)
		life = 16
		decay = 1
	elif as_trail:
		vel = Vector2.from_angle(a) * randf_range(0.2, 1.1)
		life = 35
	else:
		if aim_dir != Vector2.INF:
			vel = aim_dir * randf_range(2.8, 4.2)
		else:
			vel = Vector2.from_angle(a) * randf_range(2.0, 6.0)
		life = 255
	if life_override > 0:
		life = life_override
	max_life = life

func update() -> void:
	position += vel
	if as_spark:
		vel *= 0.90
	elif not as_ring:
		vel *= 0.92
	life -= decay

func _draw() -> void:
	if life <= 0:
		return
	# G4a: when the world3d particle pools own the draw, the flat 2-D pass steps
	# aside (same fallback convention as the entity proxies).
	if game != null and game.world3d != null:
		return
	var f := clampf(float(life) / float(max_life), 0.0, 1.0)
	if as_ring:
		# expanding shockwave ring
		var r := size * (1.0 + (1.0 - f) * 5.0)
		var glow := col
		glow.a = f * 0.25
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, glow, 7.0)
		var core := col
		core.a = f * 0.85
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, core, 1.5 + f * 2.5)
		return
	if as_spark:
		# fast hit-spark streak
		var tail := -vel * 0.55
		var c := col
		c.a = f
		draw_line(Vector2.ZERO, tail, c, 1.5)
		var head := col.lerp(Color.WHITE, 0.5)
		head.a = f
		draw_circle(Vector2.ZERO, 1.6, head)
		return
	var r := size * (0.4 + f)
	# soft outer halo (bloom picks this up and makes it glow)
	var halo := col
	halo.a = f * 0.30
	draw_circle(Vector2.ZERO, r * 3.2, halo)
	# bright core
	var core := col
	core.a = f
	draw_circle(Vector2.ZERO, r, core)
