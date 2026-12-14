class_name WaveWall
extends Node2D

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

# A vertical barrier that sweeps in from the right. Solid cells can be shot
# open; open cells are safe gaps. If a solid cell reaches the player, it hits.
var x := 0.0
var active := true
var cells: Array = []
var hit_flash := 0.0
# signature drop: shattering walls -> firepower (per cell, low chance)
var drop_type := "weapon"
var drop_chance := 0.12

const CELL_H := 40
const SPEED := 3.2

func _ready() -> void:
	x = Game.WIDTH + 120.0
	var n := int(Game.HEIGHT / CELL_H)
	for i in n:
		cells.append(randf() > 0.34)
	if cells.size() > 0 and cells.all(func(c): return c):
		cells[randi() % cells.size()] = false
	# 2026-12-13 #4: 3-D handoff - the barrier becomes real floor-standing
	# energy slabs (the node stays at the origin; the rig rides `x`). Without
	# this the wall was invisible-but-lethal in mode_3d: only the 2-D canvas
	# drew it, and the canvas is retired in 3-D.
	if game != null and game.world3d != null:
		game.world3d.wall_register(self)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.wall_unregister(self)

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.25, 0.0)
	queue_redraw()

func update() -> void:
	x -= SPEED * Game.total_mult("enemy_speed")
	if x < -60.0:
		active = false

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var red := Color(1.0, 0.196, 0.196)
	red = red.lerp(Color.WHITE, hit_flash * 0.6)
	# a bright pulse band travels down the barrier
	var pulse_y := fposmod(t * 260.0, float(Game.HEIGHT))
	for i in cells.size():
		var y0 := float(i) * CELL_H
		var y1 := y0 + CELL_H
		if not cells[i]:
			# gap: faint seam marks so the safe path reads clearly
			var gap := Color(0.4, 0.55, 0.75)
			gap.a = 0.16
			var mid := (y0 + y1) * 0.5
			draw_line(Vector2(x, y0 + 6.0), Vector2(x, mid - 5.0), gap, 1.0)
			draw_line(Vector2(x, mid + 5.0), Vector2(x, y1 - 6.0), gap, 1.0)
			continue
		# pulse highlight when the band sweeps over this cell
		var cell_c := (y0 + y1) * 0.5
		var pd := absf(cell_c - pulse_y)
		var pulse := 0.0
		if pd < 70.0:
			pulse = 1.0 - pd / 70.0
		var c := red
		c = c.lerp(Color.WHITE, pulse * 0.55)
		# dark backing gives the barrier body
		var dark := Color(0.25, 0.04, 0.08)
		dark.a = 0.9
		draw_line(Vector2(x, y0), Vector2(x, y1), dark, 14.0)
		# glow
		var glow := c
		glow.a = 0.35
		draw_line(Vector2(x, y0), Vector2(x, y1), glow, 9.0)
		# bright core
		draw_line(Vector2(x, y0), Vector2(x, y1), c, 3.5)
	# node diamonds where solid segments begin/end
	for i in cells.size():
		if not cells[i]:
			continue
		var y0 := float(i) * CELL_H
		var y1 := y0 + CELL_H
		var top_open: bool = i == 0 or not (cells[i - 1] as bool)
		var bot_open: bool = i == cells.size() - 1 or not (cells[i + 1] as bool)
		var nc := Color(1.0, 0.55, 0.55)
		if top_open:
			_node(Vector2(x, y0), nc)
		if bot_open:
			_node(Vector2(x, y1), nc)

func _node(p: Vector2, c: Color) -> void:
	var s := 7.0
	var a := Vector2(p.x, p.y - s)
	var b := Vector2(p.x + s, p.y)
	var cc := Vector2(p.x, p.y + s)
	var d := Vector2(p.x - s, p.y)
	var g := c
	g.a = 0.30
	draw_line(a, b, g, 4.5)
	draw_line(b, cc, g, 4.5)
	draw_line(cc, d, g, 4.5)
	draw_line(d, a, g, 4.5)
	draw_line(a, b, c, 1.5)
	draw_line(b, cc, c, 1.5)
	draw_line(cc, d, c, 1.5)
	draw_line(d, a, c, 1.5)
	var core := Color(1.0, 0.8, 0.8)
	core.a = 0.9
	draw_circle(p, 2.0, core)

func check_hit(b: Vector2) -> bool:
	if absf(b.x - x) < 26.0:
		var i := int(b.y / CELL_H)
		if i >= 0 and i < cells.size() and cells[i]:
			cells[i] = false
			hit_flash = 1.0
			return true
	return false

# Thruster slam breach (2026-12-14): shatters EVERY solid cell within r of
# the impact point (cx, cy) instead of the single-cell point test bullets
# use. The wall face rides `x`, so the seam's distance factors in. Returns
# how many cells came down (main mirrors the bullet-shatter rewards per cell).
func slam_breach(cx: float, cy: float, r: float) -> int:
	var n := 0
	var dx := x - cx
	for i in cells.size():
		if not cells[i]:
			continue
		var dy := (float(i) * CELL_H + CELL_H * 0.5) - cy
		if dx * dx + dy * dy <= r * r:
			cells[i] = false
			n += 1
	if n > 0:
		hit_flash = 1.0
	return n

func check_col(p: Vector2) -> bool:
	if absf(p.x - x) < 18.0:
		var i := int(p.y / CELL_H)
		if i >= 0 and i < cells.size() and cells[i]:
			return true
	return false