extends SceneTree
# Final check: (row 1) apex still tracks facing across 6 dirs WITH the tilt,
# (row 2) the 4 faces are clearly different colors.

var f := 0

class ShipPanel:
	extends Node2D
	func _draw() -> void:
		var sat := 0.85
		var val := 0.82
		var step := 0.25
		# --- row 1: facing directions (apex must track, even with tilt) ---
		var dirs := [0.0, PI / 2.0, PI, -PI / 2.0, PI / 4.0, -PI * 0.75]
		var labels := ["E", "S", "W", "N", "45deg", "-135deg"]
		var hue := 0.55
		for i in 6:
			var p := Vector2(140.0 + i * 160.0, 170.0)
			var g1 := Color.from_hsv(hue, sat, val)
			g1.a = 0.16
			draw_circle(p, 40.0, g1)
			Fx3d.sierp(self, p, 36.0, 0.9, dirs[i], hue, sat, val, 1.2, 0.06, 1.0, step, 2)
			var ndir := Vector2.from_angle(dirs[i])
			var nose := p + ndir * (36.0 * 0.92)
			var cockpit := Color(1.0, 1.0, 1.0)
			cockpit.a = 0.9
			draw_circle(nose, 3.5, cockpit)
			var gl := Color.from_hsv(hue, sat, val)
			gl.a = 0.35
			draw_line(p, p + ndir * 54.0, gl, 1.0)
			var lc := Color(0.55, 0.6, 0.75)
			draw_string(ThemeDB.fallback_font, p + Vector2(-60.0, 74.0), "facing: " + labels[i], HORIZONTAL_ALIGNMENT_LEFT, 240, 13, lc)
		# --- row 2: zoomed, distinct face colors ---
		var hues := [0.0, 0.16, 0.55]
		var zl := ["base red", "base yellow", "base cyan"]
		for i in 3:
			var p := Vector2(240.0 + i * 340.0, 480.0)
			var h: float = hues[i]
			var g1 := Color.from_hsv(h, sat, val)
			g1.a = 0.16
			draw_circle(p, 130.0, g1)
			Fx3d.sierp(self, p, 110.0, 0.9, 0.0, h, sat, val, 1.2, 0.06, 1.0, step, 2)
			var nose := p + Vector2.RIGHT * (110.0 * 0.92)
			var cockpit := Color(1.0, 1.0, 1.0)
			cockpit.a = 0.9
			draw_circle(nose, 4.0, cockpit)
			var lc := Color(0.75, 0.8, 0.95)
			draw_string(ThemeDB.fallback_font, p + Vector2(-110.0, 160.0), zl[i] + " - faces distinct", HORIZONTAL_ALIGNMENT_LEFT, 400, 16, lc)
		var hc := Color(0.75, 0.8, 0.95)
		draw_string(ThemeDB.fallback_font, Vector2(100.0, 70.0), "ROW 1: apex still locked to facing (tilt is rigid, no drift)", HORIZONTAL_ALIGNMENT_LEFT, 1000, 18, hc)
		draw_string(ThemeDB.fallback_font, Vector2(100.0, 360.0), "ROW 2: each of the 4 faces a different color", HORIZONTAL_ALIGNMENT_LEFT, 1000, 18, hc)

func _snap(name: String) -> void:
	var img = root.get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://" + name)
		print("saved ", name)
	else:
		print("SNAP FAILED: null image")

func _initialize() -> void:
	var panel := ShipPanel.new()
	root.add_child(panel)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 12:
		_snap("_ship_final.png")
	if f >= 30:
		quit()
