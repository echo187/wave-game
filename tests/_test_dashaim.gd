extends SceneTree
# Tier 1 #6 (2026-12-16) — 8-way dash aim indicator (visual only).
#   - octant_index: 8 compass octants (0 = +x, clockwise), diagonals snap to
#     odd octants, near-angle wiggle snaps to the nearest, zero vector = -1
#   - dash_indicator: on only while boosting WITH a move direction; index +
#     unit direction follow move_dir; off otherwise
#   - it is presentation only: reading it changes no sim state
#   - wiring: update() records move_dir, _draw() calls the indicator, controls
#     PAGE boost blurb mentions the 8-way dash arrow

var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-22s want %-22s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func new_player():
	return load("res://player.gd").new()

func _initialize() -> void:
	run_checks()
	quit(1 if fails > 0 else 0)

func run_checks() -> void:
	var P: GDScript = load("res://player.gd")
	print("=== Tier 1 #6 8-way dash aim indicator ===")

	# --- octant mapping: cardinals + diagonals ---
	var want8 := [
		Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1),
		Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1),
	]
	for i in 8:
		check("octant %d" % i, P.octant_index(want8[i].normalized()), i)
	check("zero dir -> -1", P.octant_index(Vector2.ZERO), -1)
	# near-angle wiggle snaps to the nearest octant
	check("wiggle +0.15 rad stays octant 0", P.octant_index(Vector2.from_angle(0.15)), 0)
	check("angle 0.95 rad snaps to octant 1", P.octant_index(Vector2.from_angle(0.95)), 1)
	check("angle -0.1 rad snaps to octant 0", P.octant_index(Vector2.from_angle(-0.1)), 0)
	check("angle -0.7 rad wraps to octant 7", P.octant_index(Vector2.from_angle(-0.7)), 7)
	check("full circle angle wraps to 0", P.octant_index(Vector2.from_angle(TAU)), 0)

	# --- dash_indicator state ---
	var p = new_player()
	check("fresh player: off", p.dash_indicator()["on"], false)
	p.is_boosting = true
	check("boosting, no direction: off", p.dash_indicator()["on"], false)
	check("off index = -1", p.dash_indicator()["index"], -1)
	p.is_boosting = false
	p.move_dir = Vector2.RIGHT
	check("direction, not boosting: off", p.dash_indicator()["on"], false)
	p.is_boosting = true
	var ind: Dictionary = p.dash_indicator()
	check("boosting right: on", ind["on"], true)
	check("boosting right: index 0", ind["index"], 0)
	check("boosting right: dir +x", ind["dir"].is_equal_approx(Vector2(1, 0)), true)
	# diagonal up-right -> octant 7
	p.move_dir = Vector2(1, -1).normalized()
	ind = p.dash_indicator()
	check("diagonal up-right: index 7", ind["index"], 7)
	check("diagonal up-right: dir", ind["dir"].is_equal_approx(Vector2.from_angle(7.0 * TAU / 8.0)), true)
	# every octant reports on with its unit direction
	for i in 8:
		p.move_dir = Vector2.from_angle(float(i) * TAU / 8.0)
		var d: Dictionary = p.dash_indicator()
		check("octant %d on + dir" % i, d["on"] and int(d["index"]) == i and d["dir"].is_equal_approx(p.move_dir), true)

	# --- presentation only: no sim state touched ---
	p.position = Vector2(300, 300)
	p.vel = Vector2(12, -3)
	var vel0: Vector2 = p.vel
	var pos0: Vector2 = p.position
	var _a: Dictionary = p.dash_indicator()
	var _b: Dictionary = p.dash_indicator()
	check("vel untouched", p.vel == vel0, true)
	check("position untouched", p.position == pos0, true)
	check("stable across calls", _a["index"] == _b["index"], true)

	# --- wiring ---
	var src := FileAccess.get_file_as_string("res://player.gd")
	check("update records move_dir", src.contains("move_dir = input_dir.normalized()"), true)
	check("_draw calls the indicator", src.contains("_draw_dash_indicator(off, t)"), true)
	check("draw helper defined", src.contains("func _draw_dash_indicator"), true)
	check("indicator helper defined", src.contains("func dash_indicator() -> Dictionary:"), true)
	var C = root.get_node("Controls")
	var boost_row: Array = []
	for row in C.PAGE:
		if str(row[0]) == "boost":
			boost_row = row
	check("controls PAGE mentions 8-way dash arrow", str(boost_row[2]).find("8-way dash arrow") >= 0, true)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
