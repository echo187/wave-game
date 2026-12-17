class_name EssenceShard
extends Node2D

# A floating essence drop from a defeated enemy. Drifts, bobs, fades after a
# while. The Magnet mod (applied by main.gd) pulls it in from farther away.
var value := 1
var active := true
# B3: decoy lure — looks identical, pays nothing, shimmers and pops on collect
var fake := false
var life := 600.0
var max_life := 600.0
var vel := Vector2.ZERO
var seed := 0.0
var game  # G3.3b: back-ref to main, set at spawn; used to register the 3-D proxy

func _ready() -> void:
	seed = randf() * TAU
	# G3.3b: 3-D handoff - the diamond becomes a real spinning bipyramid
	if game != null and game.world3d != null:
		# P5: >=24px floor-cam rule, measured in SCREEN px (not registered px).
		# F4: 66 -> 48 reg - at the floor cam that still reads ~24-27 screen px
		# wide (0.61 screen/reg * 1.5/3.46 normalisation), but the shard no
		# longer dominates the pickups (user playtest: "too big").
		game.world3d.register_entity_as(self, "shard", 48.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	# keeps the old 2-D language: spin, stage-scale depth, gentle bob
	var t := float(Time.get_ticks_msec()) / 1000.0
	var st := Fx3d.stage(position.y)
	return {"basis": Basis(Vector3.UP, t * 2.2 + seed),
			"col": Color(0.45, 0.9, 1.0),
			"scale": st.x,
			"off": Vector3(0.0, sin(t * 3.0 + seed) * 3.0, 0.0)}  # px

func update() -> void:
	life -= 1.0
	if life <= 0.0:
		active = false
		position += vel
		vel *= 0.94
	# Floor scroll (2026-12-14 user playtest): shards ride the floor left at the
	# same rate powerups do, instead of hovering in place while the world moves.
	position.x -= 2.6
	# Depth staging (G1.1): drops read far when they land high on the floor.
	var st := Fx3d.stage(position.y)
	scale = Vector2(st.x, st.x)
	modulate = Color(1.0, 1.0, 1.0, st.y)

func check_collect(p: Vector2, radius: float = 32.0) -> bool:
	if p.distance_to(position) < radius:
		active = false
		return true
	return false

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	# G3.3b: the 3-D diamond proxy owns the visual now
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	if life <= 0.0:
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	# fade in the last quarter of life
	var a := 1.0
	if life < max_life * 0.25:
		a = life / (max_life * 0.25)
	var bob := sin(t * 3.0 + seed) * 3.0
	var c := Color(0.45, 0.9, 1.0)
	# soft halo
	var g := c
	g.a = 0.22 * a
	draw_circle(Vector2(0, bob), 14.0, g)
	# diamond body (matches the sacred-geometry framing)
	var s := 7.0
	var cc := Vector2(0, bob)
	var pts := PackedVector2Array([
		cc + Vector2(0, -s), cc + Vector2(s * 0.7, 0),
		cc + Vector2(0, s), cc + Vector2(-s * 0.7, 0), cc + Vector2(0, -s)])
	var gc := c
	gc.a = 0.4 * a
	draw_polyline(pts, gc, 4.0)
	var bc := c
	bc.a = a
	draw_polyline(pts, bc, 1.6)
	# bright core, gentle pulse
	var core := Color(0.9, 1.0, 1.0)
	core.a = (0.6 + 0.4 * sin(t * 6.0 + seed)) * a
	draw_circle(cc, 2.4, core)
