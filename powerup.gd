class_name PowerUp
extends Node2D

var type := "weapon"
var active := true
var timer := 0.0

func _ready() -> void:
	position = Vector2(Game.WIDTH + 40.0, randf_range(90.0, Game.HEIGHT - 90.0))

func _process(_delta: float) -> void:
	queue_redraw()

func update() -> void:
	timer += 0.1
	position.x -= 2.6
	if position.x < -40.0:
		active = false

func _color() -> Color:
	match type:
		"weapon":
			return Color(1.0, 1.0, 0.0)
		"shield":
			return Color(0.0, 0.5, 1.0)
		"invincible":
			return Color(1.0, 0.5, 1.0)
		"speed":
			return Color(0.3, 1.0, 0.5)
		"xp":
			return Color(0.3, 0.9, 1.0)
		"health":
			return Color(0.25, 1.0, 0.55)
		"energy":
			return Color(0.35, 0.75, 1.0)
		"stamina":
			return Color(1.0, 0.62, 0.2)
	return Color.WHITE

func _label() -> String:
	match type:
		"weapon":
			return "W"
		"shield":
			return "S"
		"invincible":
			return "I"
		"speed":
			return "B"
		"xp":
			return "X"
		"health":
			return "HP"
		"energy":
			return "EN"
		"stamina":
			return "ST"
	return "?"

func _draw() -> void:
	var offset := sin(timer) * 5.0
	var c := _color()
	# shared soft halo
	var g := c
	g.a = 0.22
	draw_circle(Vector2.ZERO, 22.0, g)
	# each type has its own glyph so it reads at a glance
	match type:
		"weapon":
			_draw_weapon(c, offset)
		"shield":
			_draw_shield(c, offset)
		"invincible":
			_draw_invincible(c, offset)
		"speed":
			_draw_speed(c, offset)
		"xp":
			_draw_xp(c, offset)
		"health":
			_draw_health(c, offset)
		"energy":
			_draw_energy(c, offset)
		"stamina":
			_draw_stamina(c, offset)
		_:
			_draw_shield(c, offset)
	# small label under the glyph
	var lc := Color.WHITE
	lc.a = 0.85
	draw_string(ThemeDB.fallback_font, Vector2(-5, 30.0), _label(),
			HORIZONTAL_ALIGNMENT_LEFT, 20, 11, lc)

func _stroke(c: Color, a: float) -> Color:
	var cc := c
	cc.a = a
	return cc

func _draw_weapon(c: Color, off: float) -> void:
	# double chevron pointing forward (fire!)
	for k in 2:
		var dx := float(k) * 9.0 - 7.0
		var a := Vector2(dx - 7.0, -11.0 + off)
		var b := Vector2(dx + 7.0, off)
		var d := Vector2(dx - 7.0, 11.0 + off)
		draw_line(a, b, _stroke(c, 0.4), 5.0)
		draw_line(b, d, _stroke(c, 0.4), 5.0)
		draw_line(a, b, c, 2.0)
		draw_line(b, d, c, 2.0)

func _draw_shield(c: Color, off: float) -> void:
	# hexagon: a wall of light
	var cc := Vector2(0, off)
	var pts := PackedVector2Array()
	for i in 6:
		var ang := deg_to_rad(float(i) * 60.0 - 90.0)
		pts.append(cc + Vector2.from_angle(ang) * 14.0)
	pts.append(pts[0])
	draw_polyline(pts, _stroke(c, 0.4), 5.0)
	draw_polyline(pts, c, 2.0)
	draw_circle(cc, 3.0, c)

func _draw_invincible(c: Color, off: float) -> void:
	# three rotating dashed rings: untouchable aura
	var cc := Vector2(0, off)
	var rot := timer * 3.0
	for i in 3:
		var r := 7.0 + float(i) * 4.5
		var a0 := rot + float(i) * 0.7
		draw_arc(cc, r, a0, a0 + TAU * 0.75, 32, _stroke(c, 0.4), 4.0)
		draw_arc(cc, r, a0, a0 + TAU * 0.75, 32, c, 1.5)

func _draw_speed(c: Color, off: float) -> void:
	# lightning bolt
	var cc := Vector2(0, off)
	var p := PackedVector2Array([
		cc + Vector2(4, -14), cc + Vector2(-5, 2), cc + Vector2(1, 2),
		cc + Vector2(-4, 14), cc + Vector2(5, -2), cc + Vector2(-1, -2)])
	draw_polyline(p, _stroke(c, 0.4), 5.0)
	draw_polyline(p, c, 2.0)

func _draw_xp(c: Color, off: float) -> void:
	# seed: ring + core
	var cc := Vector2(0, off)
	draw_arc(cc, 12.0, 0.0, TAU, 36, _stroke(c, 0.4), 5.0)
	draw_arc(cc, 12.0, 0.0, TAU, 36, c, 2.0)
	draw_circle(cc, 4.0, c)

# --- sacred-geometry drops: platonic-solid wireframes ---
func _draw_health(c: Color, off: float) -> void:
	# tetrahedron: a triangle with its three edges meeting at the core
	var cc := Vector2(0, off)
	var r := 15.0
	var p0 := cc + Vector2.from_angle(-PI / 2.0) * r
	var p1 := cc + Vector2.from_angle(PI / 6.0) * r
	var p2 := cc + Vector2.from_angle(PI / 6.0 + PI) * r
	for i in 3:
		var a: Vector2 = [p0, p1, p2][i]
		var b: Vector2 = [p0, p1, p2][(i + 1) % 3]
		draw_line(a, b, _stroke(c, 0.45), 5.0)
		draw_line(a, b, c, 2.0)
	for p in [p0, p1, p2]:
		draw_line(cc, p, c, 1.4)
	draw_circle(cc, 3.0, c)

func _draw_energy(c: Color, off: float) -> void:
	# octahedron: a diamond with its equator seen edge-on (an X through the core)
	var cc := Vector2(0, off)
	var r := 15.0
	var p0 := cc + Vector2(0.0, -r)
	var p1 := cc + Vector2(r, 0.0)
	var p2 := cc + Vector2(0.0, r)
	var p3 := cc + Vector2(-r, 0.0)
	for i in 4:
		var a: Vector2 = [p0, p1, p2, p3][i]
		var b: Vector2 = [p0, p1, p2, p3][(i + 1) % 4]
		draw_line(a, b, _stroke(c, 0.45), 5.0)
		draw_line(a, b, c, 2.0)
	draw_line(p0, p2, c, 1.4)
	draw_line(p1, p3, c, 1.4)
	draw_circle(cc, 3.0, c)

func _draw_stamina(c: Color, off: float) -> void:
	# hexahedron (cube): front face + offset back face + connecting edges
	var cc := Vector2(0, off)
	var s := 10.0
	var o := Vector2(6.0, -6.0)
	var f0 := cc + Vector2(-s, -s)
	var f1 := cc + Vector2(s, -s)
	var f2 := cc + Vector2(s, s)
	var f3 := cc + Vector2(-s, s)
	var front := [f0, f1, f2, f3]
	var back := [f0 + o, f1 + o, f2 + o, f3 + o]
	for i in 4:
		draw_line(front[i], front[(i + 1) % 4], _stroke(c, 0.45), 5.0)
		draw_line(front[i], front[(i + 1) % 4], c, 2.0)
		draw_line(back[i], back[(i + 1) % 4], _stroke(c, 0.35), 2.0)
		draw_line(front[i], back[i], _stroke(c, 0.35), 2.0)
	draw_circle(cc, 2.5, c)

func check_collect(p: Vector2) -> bool:
	if p.distance_to(position) < 34.0:
		active = false
		return true
	return false