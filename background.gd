class_name Background
extends Node2D
# Immersive 2.5D deep-space backdrop, drawn far-to-near:
#   1. Vertical space gradient (atmospheric depth)
#   2. Horizon sun glow
#   3. Nebula color washes
#   4. Depth starfield (parallax drift + twinkle + sparkle)
#   5. Perspective grid floor (synthwave depth cue)
#   6. Rotating merkaba (sacred geometry, 3D-projected)

var stars: Array = []
var nebulae: Array = []
var mverts: Array = []
var medges: Array = []
var distant: Array = []
var grid_offset := 0.0

const STAR_COUNT := 380
const HORIZON_FRAC := 0.42

# 3-stop vertical gradient: deep space -> indigo -> magenta horizon
const G_TOP := Color(0.015, 0.02, 0.07)
const G_MID := Color(0.05, 0.03, 0.13)
const G_HOR := Color(0.17, 0.05, 0.21)
const G_BOT := Color(0.09, 0.02, 0.10)

func _ready() -> void:
	z_index = -10
	_init_stars()
	_init_nebulae()
	_init_structure()
	_init_distant()

func _init_stars() -> void:
	var palette := [
		Color(0.85, 0.9, 1.0),
		Color(0.5, 0.85, 1.0),
		Color(1.0, 0.65, 0.95),
		Color(1.0, 0.9, 0.55),
		Color(1.0, 1.0, 1.0),
	]
	for i in STAR_COUNT:
		stars.append({
			"x": randf(),
			"y": randf(),
			"z": randf_range(0.15, 1.0),
			"tw": randf() * TAU,
			"col": palette[randi() % palette.size()],
		})

func _init_nebulae() -> void:
	var cols := [
		Color(0.32, 0.14, 0.55),
		Color(0.12, 0.32, 0.60),
		Color(0.50, 0.14, 0.45),
		Color(0.12, 0.48, 0.55),
		Color(0.40, 0.20, 0.60),
	]
	for i in cols.size():
		nebulae.append({
			"ang": randf() * TAU,
			"rad": randf_range(0.05, 0.34),
			"size": randf_range(300.0, 520.0),
			"col": cols[i],
			"spd": randf_range(0.015, 0.05) * (1.0 if i % 2 == 0 else -1.0),
		})

func _init_structure() -> void:
	# Merkaba = two interpenetrating tetrahedra (matches the MerkabaMine theme).
	var up := [Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)]
	var down := [Vector3(1, -1, 1), Vector3(1, 1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, 1)]
	mverts = up + down
	var edges := []
	for i in 4:
		for j in range(i + 1, 4):
			edges.append([i, j])
	for i in 4:
		for j in range(i + 1, 4):
			edges.append([i + 4, j + 4])
	medges = edges

func _init_distant() -> void:
	# a scatter of small far-off merkabas for depth (parallax per depth)
	var spots := [
		{"x": 0.16, "y": 0.30, "s": 24.0, "d": 0.5},
		{"x": 0.84, "y": 0.78, "s": 32.0, "d": 0.7},
		{"x": 0.06, "y": 0.68, "s": 20.0, "d": 0.4},
		{"x": 0.72, "y": 0.14, "s": 28.0, "d": 0.6},
		{"x": 0.45, "y": 0.90, "s": 22.0, "d": 0.45},
	]
	for sp in spots:
		distant.append(sp)

func _process(delta: float) -> void:
	grid_offset = fposmod(grid_offset + delta * 0.55, 1.0)
	queue_redraw()

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	_draw_base()
	_draw_sun(t)
	_draw_nebulae(t)
	_draw_stars(t)
	_draw_distant(t)
	_draw_grid(t)
	_draw_structure(t)

# --- subtle parallax: backdrop shifts slightly against the player (2.5D cue)
func _parallax() -> Vector2:
	var par := get_parent()
	if par:
		for c in par.get_children():
			if c is Player:
				return (c.position - Game.CENTER) * -0.012
	return Vector2.ZERO

func _draw_base() -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var cols := 48
	var cw := w / float(cols)
	for i in cols:
		var f := float(i) / float(cols)
		# dark on the left, warm glow toward the right — the scene key light lives on
		# this side (Fx3d.LIGHT_DIR x > 0; the sun is drawn at 0.86 * WIDTH)
		var c := G_TOP.lerp(G_HOR, f * f)
		c = c.lerp(Color(0.10, 0.03, 0.12), 0.30)
		draw_rect(Rect2(float(i) * cw, 0.0, cw + 0.5, h), c)

func _draw_sun(_t: float) -> void:
	var cx := float(Game.WIDTH) * 0.86
	var horizon := float(Game.HEIGHT) * HORIZON_FRAC
	var base := Color(1.0, 0.35, 0.65)
	var rings := 14
	var R := 260.0
	for k in range(rings, 0, -1):
		var f := float(k) / float(rings)
		var c: Color = base
		c.a = 0.11 * (1.0 - f) * (1.0 - f)
		draw_circle(Vector2(cx, horizon), R * f, c)

func _draw_nebulae(t: float) -> void:
	var cx := float(Game.WIDTH) * 0.5
	var cy := float(Game.HEIGHT) * 0.5
	var par := _parallax() * 0.6
	for n in nebulae:
		var a: float = float(n["ang"]) + t * float(n["spd"])
		var pos := Vector2(
			cx + cos(a) * float(n["rad"]) * float(Game.WIDTH),
			cy + sin(a) * float(n["rad"]) * float(Game.HEIGHT) * 0.7) + par
		var size: float = float(n["size"])
		var base: Color = n["col"]
		var rings := 12
		for k in range(rings, 0, -1):
			var f := float(k) / float(rings)
			var c: Color = base
			c.a = 0.22 * (1.0 - f) * (1.0 - f)
			draw_circle(pos, size * f, c)

func _draw_stars(t: float) -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var par := _parallax()
	for s in stars:
		var depth: float = s["z"]
		var speed := 30.0 + depth * 120.0
		var px := fposmod(float(s["x"]) * w - t * speed, w + 24.0) - 12.0 + par.x * depth
		var py := float(s["y"]) * h + par.y * depth
		var tw := 0.5 + 0.5 * sin(t * 3.0 + float(s["tw"]))
		var size := 0.6 + depth * 3.2
		var col: Color = s["col"]
		col.a = (0.45 + 0.55 * depth) * (0.5 + 0.5 * tw)
		if depth > 0.7:
			var glow: Color = col
			glow.a = col.a * 0.35
			draw_circle(Vector2(px, py), size * 3.2, glow)
			var sc: Color = col
			sc.a = col.a * 0.7
			var L := size * 4.5
			draw_line(Vector2(px - L, py), Vector2(px + L, py), sc, 1.0)
			draw_line(Vector2(px, py - L), Vector2(px, py + L), sc, 1.0)
		draw_circle(Vector2(px, py), size, col)

func _draw_grid(_t: float) -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var vp := Vector2(w * 0.86, h * HORIZON_FRAC)
	var grid_col := Color(0.2, 0.85, 1.0)
	# longitudinal lines fanning from the vanishing point to the left edge
	var cols_n := 9
	for k in range(-cols_n, cols_n + 1):
		var y_left := h * 0.5 + float(k) * (h / float(cols_n)) * 0.5
		var c: Color = grid_col
		c.a = 0.13
		draw_line(vp, Vector2(0.0, y_left), c, 1.0)
	# rungs scrolling toward the viewer (leftward) to sell forward motion
	var lines := 16
	for i in lines:
		var z := fposmod(float(i) + grid_offset * float(lines), float(lines))
		var f := z / float(lines)
		var x := vp.x - f * vp.x
		var spread := f * (h * 0.5)
		var c: Color = grid_col
		c.a = 0.05 + f * f * 0.35
		draw_line(Vector2(x, vp.y - spread), Vector2(x, vp.y + spread), c, 1.0)
	# horizon accent
	var hc := Color(1.0, 0.45, 0.9)
	hc.a = 0.5
	draw_line(Vector2(0.0, vp.y), Vector2(w, vp.y), hc, 2.0)

func _draw_distant(t: float) -> void:
	var par := _parallax()
	for d in distant:
		var depth: float = float(d["d"])
		var pos := Vector2(float(d["x"]) * float(Game.WIDTH), float(d["y"]) * float(Game.HEIGHT)) + par * depth * 2.5
		var hue := fposmod(t * 0.02 + float(d["x"]) * 0.7, 1.0)
		var col := Color.from_hsv(hue, 0.45, 0.75)
		Fx3d.merkaba(self, pos, float(d["s"]), t * 0.25 + float(d["y"]) * 7.0, t * 0.35, t * 0.12, col, col, 1.0, 0.055, 2.8, 0.10)

func _draw_structure(t: float) -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	# slow orbital drift so it feels alive, not fixed in place
	var drift := Vector2(cos(t * 0.10) * 46.0, sin(t * 0.13) * 34.0)
	var center := Vector2(w * 0.5, h * 0.5) + drift
	# breathing scale
	var breath := 1.0 + 0.09 * sin(t * 0.5)
	# tamed: smaller + dimmer so the ship stays the hero
	var base := 95.0 * breath
	# three-axis rotation for richer motion
	var ax := t * 0.35
	var ay := t * 0.55
	var az := t * 0.20
	# hue-cycling colors that slowly transition (the two tetrahedra stay offset)
	var hueA := fposmod(t * 0.03, 1.0)
	var hueB := fposmod(t * 0.03 + 0.5, 1.0)
	var colA := Color.from_hsv(hueA, 0.50, 0.80)
	var colB := Color.from_hsv(hueB, 0.50, 0.80)
	Fx3d.merkaba(self, center, base, ax, ay, az, colA, colB, 1.1, 0.07, 2.8, 0.12)

func _rot3(v: Vector3, ax: float, ay: float) -> Vector3:
	var cy := cos(ay)
	var sy := sin(ay)
	var x1 := v.x * cy - v.z * sy
	var z1 := v.x * sy + v.z * cy
	var y1 := v.y
	var cx := cos(ax)
	var sx := sin(ax)
	var y2 := y1 * cx - z1 * sx
	var z2 := y1 * sx + z1 * cx
	return Vector3(x1, y2, z2)
