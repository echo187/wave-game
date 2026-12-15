extends Node2D
var fr := 0

func _process(_dt: float) -> void:
	fr += 1
	queue_redraw()
	if fr == 40:
		get_viewport().get_texture().get_image().save_png("user://_ship_a.png")
	if fr == 120:
		get_viewport().get_texture().get_image().save_png("user://_ship_b.png")

func _draw() -> void:
	var ff := ThemeDB.fallback_font
	var sat := 0.85
	var val := 0.82
	var positions := [
		Vector2(140, 150), Vector2(400, 150), Vector2(660, 150),
		Vector2(140, 440), Vector2(400, 440), Vector2(660, 440),
	]
	var facing := 0.0
	var spin := 0.7  # fixed spin: apex still points along facing
	for i in 6:
		var p: Vector2 = positions[i]
		var hue := fposmod(float(i) * 0.09, 1.0)  # each frame = a step in the hue gradient
		# halo bubble (tinted to the hue)
		var g1 := Color.from_hsv(hue, sat, val)
		g1.a = 0.16
		draw_circle(p, 34.0, g1)
		# the ship (apex along facing, chroma faces)
		Fx3d.sierp(self, p, 30.0, spin, facing, hue, sat, val, 1.8, 0.30, 0.62, 0.11, 2)
		# cockpit dot at the apex
		var ndir := Vector2.from_angle(facing)
		var nose := p + ndir * (30.0 * 0.92)
		var cockpit := Color(1.0, 1.0, 1.0)
		cockpit.a = 0.9
		draw_circle(nose, 3.0, cockpit)
		# facing guide line (thin) so the direction is obvious
		var gl := Color.from_hsv(hue, sat, val)
		gl.a = 0.35
		draw_line(p, p + ndir * 46.0, gl, 1.0)
		# label
		var lc := Color(0.55, 0.6, 0.75)
		draw_string(ff, p + Vector2(-70.0, 62.0), "hue %d deg" % int(hue * 360.0), HORIZONTAL_ALIGNMENT_LEFT, 260, 13, lc)
