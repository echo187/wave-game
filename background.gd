class_name Background
extends Node2D
# Immersive 2.5D deep-space backdrop, drawn far-to-near:
#   1. Vertical space gradient (region-tinted palette)
#   2. Horizon sun glow (region-tinted)
#   3. NASA nebula photo layers (parallax + slow rotation, crossfaded per region)
#   4. Procedural nebula color washes (tinted toward the region palette)
#   5. Depth starfield (parallax drift + twinkle + sparkle)
#   6. Perspective grid floor (synthwave depth cue, region-tinted)
#   7. Rotating merkaba (sacred geometry, 3D-projected)
#
# REGIONS (ROADMAP item 5): the backdrop becomes a new "region" every
# WAVES_PER_REGION waves - photos crossfade and the whole palette (gradient,
# sun, grid, washes) glides to the new identity. Imagery is NASA/ESA public
# domain, pre-processed to 512px RGBA cloud sprites (soft radial alpha,
# star-suppressed) - see assets/nebulae/CREDITS.txt.

const REGIONS := [
	{"name": "CARINA REACH",      "tex": "res://assets/nebulae/carina.png",     "col_a": Color(1.00, 0.72, 0.35), "col_b": Color(0.30, 0.68, 0.80)},
	{"name": "EAGLE DEPTHS",      "tex": "res://assets/nebulae/eagle.png",      "col_a": Color(0.92, 0.45, 0.30), "col_b": Color(0.62, 0.28, 0.52)},
	{"name": "ORION GATE",        "tex": "res://assets/nebulae/orion.png",      "col_a": Color(0.95, 0.55, 0.30), "col_b": Color(0.32, 0.55, 0.92)},
	{"name": "CRAB FIELD",        "tex": "res://assets/nebulae/crab.png",       "col_a": Color(0.95, 0.78, 0.40), "col_b": Color(0.35, 0.78, 0.62)},
	{"name": "DEEP FIELD",        "tex": "res://assets/nebulae/deepfield.png",  "col_a": Color(0.88, 0.76, 0.55), "col_b": Color(0.55, 0.48, 0.88)},
	{"name": "WHIRLPOOL SPIRAL",  "tex": "res://assets/nebulae/whirlpool.png",  "col_a": Color(0.90, 0.80, 0.58), "col_b": Color(0.42, 0.56, 0.92)},
	{"name": "HELIX EYE",         "tex": "res://assets/nebulae/helix.png",      "col_a": Color(0.96, 0.60, 0.26), "col_b": Color(0.36, 0.56, 0.95)},
	{"name": "LAGOON SHALLOWS",   "tex": "res://assets/nebulae/lagoon.png",     "col_a": Color(0.92, 0.45, 0.35), "col_b": Color(0.35, 0.82, 0.60)},
	{"name": "BUTTERFLY STRAIT",  "tex": "res://assets/nebulae/butterfly.png",  "col_a": Color(0.40, 0.86, 0.86), "col_b": Color(0.95, 0.78, 0.40)},
	{"name": "TRIFID CROSSING",   "tex": "res://assets/nebulae/trifid.png",     "col_a": Color(0.90, 0.40, 0.45), "col_b": Color(0.42, 0.85, 0.50)},
]
const WAVES_PER_REGION := 2   # 10 regions x 2 waves = a 20-wave cycle
const FADE_TIME := 2.6        # seconds for a region crossfade

var photos: Array = []        # Texture2D per region, parallel to REGIONS
var region_idx := 0           # current region
var prev_idx := -1            # region fading out (-1 = none)
var fade := 1.0               # 0..1 crossfade progress toward region_idx
var photos_on := true         # settings gate (NEBULA PHOTOS toggle)
var stars: Array = []
var nebulae: Array = []
var mverts: Array = []
var medges: Array = []
var distant: Array = []
var grid_offset := 0.0

const STAR_COUNT := 380
const HORIZON_FRAC := 0.42

func _ready() -> void:
	z_index = -10
	_init_stars()
	_init_nebulae()
	_init_structure()
	_init_distant()
	for r in REGIONS:
		var tex: Texture2D = load(r["tex"])
		if tex == null:
			push_warning("nebula texture missing: " + str(r["tex"]))
		photos.append(tex)

func region_for_wave(wave: int) -> int:
	return int((wave - 1) / float(WAVES_PER_REGION)) % REGIONS.size()

func region_name(idx: int = -1) -> String:
	return str(REGIONS[clampi(idx if idx >= 0 else region_idx, 0, REGIONS.size() - 1)]["name"])

# instant = snap (menu / load / new run); otherwise crossfade over FADE_TIME.
func set_region(idx: int, instant: bool = false) -> void:
	idx = clampi(idx, 0, REGIONS.size() - 1)
	if idx == region_idx:
		return
	if instant:
		prev_idx = -1
		fade = 1.0
	else:
		prev_idx = region_idx
		fade = 0.0
	region_idx = idx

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
	if fade < 1.0:
		fade = minf(1.0, fade + delta / FADE_TIME)
		if fade >= 1.0:
			prev_idx = -1
	queue_redraw()

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var pal := _blended_palette()
	_draw_base(pal)
	_draw_sun(t, pal)
	_draw_photos(t)
	_draw_nebulae(t, pal)
	_draw_stars(t)
	_draw_distant(t)
	_draw_grid(t, pal)
	_draw_structure(t)

# --- subtle parallax: backdrop shifts slightly against the player (2.5D cue)
func _parallax() -> Vector2:
	var par := get_parent()
	if par:
		for c in par.get_children():
			if c is Player:
				return (c.position - Game.CENTER) * -0.012
	return Vector2.ZERO

# Backdrop palette derived from one region's two identity colors:
#   col_a = primary (sun, warm side), col_b = secondary (grid, cool washes).
func _palette(idx: int) -> Dictionary:
	var a: Color = REGIONS[idx]["col_a"]
	var b: Color = REGIONS[idx]["col_b"]
	var top := Color(0.015, 0.02, 0.07).lerp(b, 0.06)
	# scalar * Color scales alpha too -- pin derived colors back to opaque, the world
	# viewport is transparent and a <1.0-alpha gradient would show the clear color through
	var hor := a * 0.20 + b * 0.03
	var bot := a * 0.10 + b * 0.05
	hor.a = 1.0
	bot.a = 1.0
	return {
		"top": top,
		"mid": top.lerp(a, 0.10),
		"hor": hor,
		"bot": bot,
		"sun": a,
		"grid": b,
		"acc": a.lerp(b, 0.35),
	}

# Current palette, smoothly blended prev -> cur across the crossfade.
func _blended_palette() -> Dictionary:
	var cur := _palette(region_idx)
	if prev_idx < 0 or fade >= 1.0:
		return cur
	var prev := _palette(prev_idx)
	var k := fade * fade * (3.0 - 2.0 * fade)  # smoothstep
	var out := {}
	for key in cur:
		out[key] = (prev[key] as Color).lerp(cur[key] as Color, k)
	return out

func _draw_base(pal: Dictionary) -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var cols := 48
	var cw := w / float(cols)
	var top: Color = pal["top"]
	var hor: Color = pal["hor"]
	var M := 48.0  # overscan: camera look-ahead pan/roll must not expose bare edges
	for i in cols:
		var f := float(i) / float(cols)
		# dark on the left, warm glow toward the right - the scene key light lives
		# on this side (Fx3d.LIGHT_DIR x > 0; the sun is drawn at 0.86 * WIDTH)
		var c := top.lerp(hor, f * f)
		var hor_dark := hor * 0.6
		hor_dark.a = 1.0
		c = c.lerp(hor_dark, 0.30)
		draw_rect(Rect2(float(i) * cw, -M, cw + 0.5, h + M * 2.0), c)
		# end caps keep the pan clean; stay under 60 or enemy spawn pop-ins show
		if i == 0:
			draw_rect(Rect2(-M, -M, M, h + M * 2.0), c)
		if i == cols - 1:
			draw_rect(Rect2(w, -M, M, h + M * 2.0), c)

func _draw_sun(_t: float, pal: Dictionary) -> void:
	var cx := float(Game.WIDTH) * 0.86
	var horizon := float(Game.HEIGHT) * HORIZON_FRAC
	var base: Color = pal["sun"]
	var rings := 14
	var R := 260.0
	for k in range(rings, 0, -1):
		var f := float(k) / float(rings)
		var c: Color = base
		c.a = 0.11 * (1.0 - f) * (1.0 - f)
		draw_circle(Vector2(cx, horizon), R * f, c)

# --- NASA photo layers: a huge far cloud bed + a smaller counter-rotating wisp,
# both parallaxed and slowly drifting; two regions crossfade via alpha.
func _draw_photos(t: float) -> void:
	if not photos_on:
		return
	var par := _parallax()
	if prev_idx >= 0 and photos[prev_idx] != null:
		_draw_photo(prev_idx, t, par, 1.0 - fade)
	var a := fade if prev_idx >= 0 else 1.0
	if photos[region_idx] != null:
		_draw_photo(region_idx, t, par, a)

func _draw_photo(idx: int, t: float, par: Vector2, a: float) -> void:
	if a <= 0.01:
		return
	var tex: Texture2D = photos[idx]
	var far := Vector2(float(Game.WIDTH) * 0.42, float(Game.HEIGHT) * 0.44) + Vector2(sin(t * 0.050) * 26.0, cos(t * 0.041) * 20.0) + par * 0.35
	_blit(tex, far, 1500.0, t * 0.008, Color(1.0, 1.0, 1.0, a * 0.34))
	var near := Vector2(float(Game.WIDTH) * 0.30, float(Game.HEIGHT) * 0.22) + Vector2(cos(t * 0.036) * 18.0, sin(t * 0.047) * 14.0) + par * 0.85
	_blit(tex, near, 640.0, -t * 0.012 + 1.9, Color(1.0, 1.0, 1.0, a * 0.24))

func _blit(tex: Texture2D, pos: Vector2, size: float, rot: float, tint: Color) -> void:
	draw_set_transform(pos, rot, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size * 0.5, -size * 0.5, size, size), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_nebulae(t: float, pal: Dictionary) -> void:
	var cx := float(Game.WIDTH) * 0.5
	var cy := float(Game.HEIGHT) * 0.5
	var par := _parallax() * 0.6
	var ra: Color = pal["sun"]
	var rb: Color = pal["grid"]
	var i := 0
	for n in nebulae:
		var a: float = float(n["ang"]) + t * float(n["spd"])
		var px := cx + cos(a) * float(n["rad"]) * float(Game.WIDTH) + par.x
		var py := cy + sin(a) * float(n["rad"]) * float(Game.HEIGHT) * 0.7 + par.y
		var pos := Vector2(px, py)
		var size: float = float(n["size"])
		# washes keep their base hue but lean toward the region identity
		var base: Color = (n["col"] as Color).lerp(ra if i % 2 == 0 else rb, 0.45)
		var rings := 12
		for k in range(rings, 0, -1):
			var f := float(k) / float(rings)
			var c: Color = base
			c.a = 0.16 * (1.0 - f) * (1.0 - f)
			draw_circle(pos, size * f, c)
		i += 1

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

func _draw_grid(t: float, pal: Dictionary) -> void:
	# True perspective floor (G1.2-lite): a ground plane below the horizon with a
	# vanishing point under the sun - longitudinal lines fan to the near edge,
	# cross rungs accelerate toward the camera, fog + sun glitter sell the depth.
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var M := 48.0
	var vp := Vector2(w * 0.86, h * HORIZON_FRAC)
	var fh := h - vp.y
	var grid_col: Color = pal["grid"]
	# depth fog: smooth haze hugging the horizon (far end of the floor reads
	# denser) - thin gradient strips, per-vertex alpha so there are no hard edges
	var fog_bands := 10
	var fog_h := fh * 0.22
	for i in fog_bands:
		var y0 := vp.y + fog_h * float(i) / float(fog_bands)
		var y1 := vp.y + fog_h * float(i + 1) / float(fog_bands)
		var a0: float = 0.075 * pow(1.0 - float(i) / float(fog_bands), 2.0)
		var a1: float = 0.075 * pow(1.0 - float(i + 1) / float(fog_bands), 2.0)
		var t0 := PackedVector2Array([Vector2(-M, y0), Vector2(w + M, y0), Vector2(w + M, y1 + 1.0), Vector2(-M, y1 + 1.0)])
		var c0: Color = grid_col
		c0.a = a0
		var c1: Color = grid_col
		c1.a = a1
		var c0a := PackedColorArray([c0, c0, c1, c1])
		draw_polygon(t0, c0a)
	# longitudinal floor lines fanning from the vanishing point to the near edge
	var n := 26
	for i in n:
		var xb := lerpf(-M, w + M, float(i) / float(n - 1))
		var d := absf(xb - vp.x) / w
		if d < 0.035:
			continue
		var lc: Color = grid_col
		lc.a = 0.05 + 0.09 * minf(d * 1.7, 1.0)
		draw_line(vp, Vector2(xb, h + M), lc, 1.0)
	# cross rungs scrolling toward the viewer: spacing accelerates toward the
	# camera (true perspective), alpha + width grow with proximity
	var lines := 16
	for i in lines:
		var z := fposmod(float(i) + grid_offset * float(lines), float(lines))
		var f := z / float(lines)
		var y := vp.y + fh * (f * f * 0.82 + f * 0.18)
		var rc: Color = grid_col
		rc.a = 0.07 + f * f * 0.33
		draw_line(Vector2(-M, y), Vector2(w + M, y), rc, 1.0 + f * 1.6)
	# sun glitter: shimmering column of dashes under the sun, widening with depth
	for i in 22:
		var g := float(i) / 22.0
		var gy := vp.y + 6.0 + fh * g * g * 0.88
		var flick := 0.5 + 0.5 * sin(t * 5.0 + float(i) * 2.39)
		var half := (8.0 + g * g * 96.0) * (0.65 + 0.35 * flick)
		var gc: Color = pal["sun"]
		gc.a = (0.05 + 0.13 * (1.0 - g)) * flick
		draw_line(Vector2(vp.x - half, gy), Vector2(vp.x + half, gy), gc, 1.5 + g * 2.0)
	# horizon accent + faint above-horizon glow band
	var hc: Color = pal["acc"]
	hc.a = 0.5
	draw_line(Vector2(-M, vp.y), Vector2(w + M, vp.y), hc, 2.0)
	var hg: Color = pal["sun"]
	hg.a = 0.07
	draw_rect(Rect2(-M, vp.y - 3.0, w + M * 2.0, 6.0), hg)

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
