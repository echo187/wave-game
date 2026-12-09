extends Node2D
var fr := 0
func _ready() -> void:
	set_process(true)
func _process(_dt: float) -> void:
	fr += 1
	queue_redraw()
	if fr == 40:
		get_viewport().get_texture().get_image().save_png("user://_p3d_a.png")
	if fr == 160:
		get_viewport().get_texture().get_image().save_png("user://_p3d_b.png")
func _draw() -> void:
	var t := float(fr) * 0.016
	var ff := ThemeDB.fallback_font
	var c0 := Color(0.0, 1.0, 1.0)
	var c1 := Color(1.0, 0.392, 1.0)
	var c2 := Color(1.0, 0.6, 0.1)
	var c3 := Color(0.6, 0.5, 1.0)
	var c4 := Color(0.2, 1.0, 0.5)
	var c5 := Color(1.0, 0.85, 0.2)
	var lc := Color(0.55, 0.6, 0.75)
	var pos2 := [
		Vector2(130, 150), Vector2(340, 150), Vector2(550, 150), Vector2(760, 150),
		Vector2(130, 400), Vector2(340, 400), Vector2(550, 400), Vector2(760, 400),
		Vector2(130, 650), Vector2(340, 650), Vector2(550, 650), Vector2(760, 650),
	]
	var labels := ["TETRA", "MERKABA", "OCTA", "ICO", "DODECA", "STELLATED", "DART right", "DART left", "DART up", "DART bank+", "DART bank-", "DART 3/4"]
	for i in 12:
		var p: Vector2 = pos2[i]
		match i:
			0:
				Fx3d.tetra(self, p, 42.0, t * 0.30, t * 0.45, t * 0.12, c0, 1.6, 0.20, false, 2.3, 0.30)
			1:
				var hA := c1
				hA.a = 0.9
				var hB := c1
				hB.a = 0.6
				Fx3d.merkaba(self, p, 36.0, t * 0.30, t * 0.42, t * 0.18, hA, hB, 1.5, 0.18, 2.3, 0.28)
			2:
				Fx3d.octa(self, p, 34.0, t * 0.55, t * 0.75, 0.0, c2, 1.5, 0.22, 2.3, 0.30)
			3:
				Fx3d.ico(self, p, 38.0, t * 0.40, t * 0.55, 0.0, c3, 1.5, 0.20, 2.3, 0.30)
			4:
				Fx3d.dodeca(self, p, 46.0, t * 0.18, t * 0.26, 0.0, c4, 1.8, 0.22, 3.0, 0.30)
			5:
				Fx3d.stellated(self, p, 30.0, t * 0.30, t * 0.42, 0.0, c5, 1.6, 0.25, 3.4, 0.32)
			6:
				Fx3d.dart(self, p, 42.0, PI / 2.0, 0.0, 0.0, c0, 2.0, 0.35, 2.4, 0.30)
			7:
				Fx3d.dart(self, p, 42.0, -PI / 2.0, 0.0, 0.0, c0, 2.0, 0.35, 2.4, 0.30)
			8:
				Fx3d.dart(self, p, 42.0, PI, 0.0, 0.0, c0, 2.0, 0.35, 2.4, 0.30)
			9:
				Fx3d.dart(self, p, 42.0, PI / 2.0, 0.7, 0.0, c0, 2.0, 0.35, 2.4, 0.30)
			10:
				Fx3d.dart(self, p, 42.0, PI / 2.0, -0.7, 0.0, c0, 2.0, 0.35, 2.4, 0.30)
			11:
				Fx3d.dart(self, p, 42.0, PI / 2.0 - 0.5, 0.25, 0.06 * sin(t * 0.9), c0, 2.0, 0.35, 2.4, 0.30)
		draw_string(ff, p + Vector2(-52.0, 66.0), labels[i], HORIZONTAL_ALIGNMENT_LEFT, 200, 13, lc)
