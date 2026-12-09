class_name Atmosphere
extends Node2D
# Foreground atmosphere layer (ROADMAP G1 items 3 + 4 screen-half), lives in the
# graded world SubViewport at z_index 6 - ABOVE entities, below the HUD:
#   1. Depth veils: huge soft nebula blobs drifting slowly BETWEEN the camera
#      and the playfield. They shift with the camera (amplified parallax) so the
#      action reads as sitting inside a volume, not on a flat plane.
#   2. Warp streaks: radial speed lines that fade in while the player sprints
#      (SHIFT + stamina), the same visual language as bullet-time's speed lines
#      but driven by player speed.
#   3. Boss spectacle (ROADMAP G1.5): volumetric god-ray fans streaming from a
#      boss core + a lens flare (hot streak, halo, chromatic ghost dots along
#      the flare axis). Rises on the WARNING entrance, flashes on each phase
#      turn and the death throes. Drawn HERE (not in boss.gd) so the rays are
#      screen-space: they sweep over the veils, the floor and everything else.
# Deliberately faint: gameplay readability wins over atmosphere.

var game  # back-ref to main (untyped: avoids a script cycle)
var t := 0.0
var warp := 0.0            # eased 0..1 boost-streak intensity
var veil_tex: ImageTexture

# --- boss spectacle state ---
var flare_a := 0.0         # eased 0..1 spectacle intensity (rise on entrance)
var flare_flash := 0.0     # decaying impulse (phase turns / death throes)
var flare_pos := Vector2.ZERO   # boss position in world space (rays + flare source)
var flare_col := Color(1.0, 0.8, 0.2)
var ray_tex: ImageTexture

const RAYS := 18           # god-ray count (odd spacing reads more organic)

const GHOSTS := [          # lens-flare ghosts: k along the boss->screen-centre axis
	{"k": 0.35, "r": 16.0, "c": Color(0.55, 0.75, 1.0), "a": 0.16},
	{"k": 0.62, "r": 30.0, "c": Color(1.0, 0.70, 0.35), "a": 0.12},
	{"k": 0.86, "r": 10.0, "c": Color(0.70, 0.50, 1.0), "a": 0.18},
	{"k": 1.18, "r": 22.0, "c": Color(0.45, 1.00, 0.80), "a": 0.13},
	{"k": 1.45, "r": 42.0, "c": Color(1.00, 0.45, 0.55), "a": 0.10},
	{"k": 1.80, "r": 13.0, "c": Color(0.60, 0.85, 1.0), "a": 0.15},
]

const VEILS := [
	{"c": Color(0.45, 0.62, 0.85), "r": 420.0, "sp": 0.021, "ph": 0.0, "a": 0.030},
	{"c": Color(0.85, 0.60, 0.45), "r": 330.0, "sp": 0.016, "ph": 2.1, "a": 0.024},
	{"c": Color(0.55, 0.45, 0.85), "r": 520.0, "sp": 0.012, "ph": 4.4, "a": 0.028},
]

func _ready() -> void:
	z_index = 6   # same layer as the veils: rays sweep over entities + floor
	_make_veil_tex()
	_make_ray_tex()

func _make_veil_tex() -> void:
	# one shared soft radial sprite; per-veil colour/alpha via the modulate param
	var n := 256   # 96px banded into visible concentric rings when stretched
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := float(n) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := 0.0
			if d < 1.0:
				a = pow(1.0 - d, 2.2)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	veil_tex = ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	t += delta
	var boosting := false
	if game and game.state == "game" and game.player and game.player.is_boosting:
		boosting = true
	# spectacle obeys the PARTICLES toggle (it is atmosphere, not gameplay info)
	var fx_on: bool = true if game == null else bool(game.set_particles)
	warp = lerpf(warp, 1.0 if (boosting and fx_on) else 0.0, 1.0 - exp(-delta * 6.0))
	_update_spectacle(delta, fx_on)
	queue_redraw()

# --- boss spectacle (G1.5) -------------------------------------------------
# Entrance: the fan rises while the WARNING banner is up and keeps a low
# baseline for the whole entrance slide. Phase turns / death throes punch the
# decaying `flash` impulse on top. Telegraphs get a small steady lift so the
# light swells just before the boss fires.
func _update_spectacle(delta: float, fx_on: bool) -> void:
	var b = game.boss if game else null
	if b == null or not b.active or not fx_on:
		flare_a = lerpf(flare_a, 0.0, 1.0 - exp(-delta * 2.5))
		flare_flash = maxf(flare_flash - delta * 2.0, 0.0)
		return
	flare_pos = b.position
	flare_col = _boss_tint(b)
	var want := 0.0
	if b.state == "enter":
		want = 0.85
	elif b.state == "telegraph":
		want = 0.35
	elif b.state == "dying":
		want = 0.75
	else:
		want = 0.22
	flare_a = lerpf(flare_a, want, 1.0 - exp(-delta * 3.5))
	flare_flash = maxf(flare_flash - delta * 2.0, 0.0)
	# G3.2b: the boss now has a real 3-D proxy (world3d), so the flat 2-D
	# god-ray fan + lens flare would draw OVER the mesh and read as a glitch.
	# Cut the whole spectacle to a whisper; the 3-D core is the star now.
	if game.world3d != null and game.world3d.has_entity(b):
		flare_a *= 0.25
		flare_flash *= 0.25

# Called by main.gd on phase turns and death: punch the spectacle for a beat.
func boss_flash(amt: float = 1.0) -> void:
	flare_flash = maxf(flare_flash, amt)

# Boss accent color, duck-warm: gold / violet / emerald by class, lerped red
# in phase 3 (fury) and toward white while hit-flashing.
func _boss_tint(b) -> Color:
	var c := Color(1.0, 0.72, 0.25)
	if b is BossMerkaba:
		c = Color(0.72, 0.40, 1.0)
	elif b is BossAegis:
		c = Color(0.25, 1.0, 0.65)
	if b.phase >= 3:
		c = c.lerp(Color(1.0, 0.25, 0.25), 0.45)
	return c

func _make_ray_tex() -> void:
	# One soft-edged vertical beam sprite (26px wide, alpha peaking mid-
	# column, fading top/bottom); the fan is N rotated instances of it, so
	# all ray shaping stays free at draw time.
	var w := 26
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var mid := float(w) * 0.5
	for y in h:
		var vy := 1.0 - absf(float(y) / (float(h) - 1.0) - 0.5) * 2.0   # 0..1 centre-fade
		var prof := pow(vy, 0.85)
		for x in w:
			var vx := 1.0 - absf(float(x) / (float(w) - 1.0) - 0.5) * 2.0  # 0..1 across
			var a := pow(maxf(0.0, 1.0 - vx), 1.6) * prof
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	ray_tex = ImageTexture.create_from_image(img)

# Draw the god-ray fan + lens flare. Screen-space on purpose: the layer lives
# in the graded world, so the rays sweep over the perspective floor and the
# playfield like real volumetric light.
func _draw_spectacle() -> void:
	var amt := clampf(flare_a + flare_flash * 0.9, 0.0, 1.6)
	if amt < 0.02 or ray_tex == null:
		return
	# screen centre = the "camera axis" the flare ghosts line up along
	var sc := Game.CENTER
	# god-ray fan: long tapering beams from the boss core, slow organic
	# rotation, each ray breathing on its own phase. Drawn in the boss's local
	# frame (the node sits at the boss core) so rays track it even while the
	# camera pans.
	var n := RAYS
	for i in n:
		var base_a := TAU * float(i) / float(n)
		var sway := 0.055 * sin(t * 0.35 + float(i) * 2.39)
		var a := base_a + sway + t * 0.05
		var ln := (330.0 + 170.0 * sin(t * 1.3 + float(i) * 1.7)) * (0.55 + 0.45 * amt)
		var wdt := 26.0 + 20.0 * sin(t * 0.9 + float(i) * 0.9)
		var col := flare_col
		col.a = (0.075 + 0.05 * sin(t * 2.1 + float(i) * 2.7)) * minf(amt, 1.0) + flare_flash * 0.05
		if col.a <= 0.004:
			continue
		var rot := a - PI * 0.5   # beam sprite points +y; rotate onto its ray
		# wide soft beam + narrow hot core, both centred on the ray direction
		var c := col
		c.a = col.a * 0.55
		draw_texture_rect_region(ray_tex, Rect2(Vector2(-wdt * 0.5, 18.0), Vector2(wdt, ln)), Rect2(0.0, 0.0, 26.0, 64.0), c, false, rot)
		c = col
		c.a = col.a * 1.35
		draw_texture_rect_region(ray_tex, Rect2(Vector2(-wdt * 0.25, 10.0), Vector2(wdt * 0.5, ln * 0.8)), Rect2(0.0, 0.0, 26.0, 64.0), c, false, rot)
	# lens flare: hot anamorphic streak + halo + chromatic ghosts on the axis
	var p := flare_pos
	var fc := flare_col
	fc.a = 1.0
	var hot := Color(1.0, 0.97, 0.88)
	hot.a = 0.55 * minf(amt, 1.2)
	draw_circle(p, 5.0 + 2.0 * amt, hot)                 # core
	draw_circle(p, 16.0 + 6.0 * amt, Color(fc.r, fc.g, fc.b, 0.14 * amt))   # halo
	# anamorphic streak: hot thin core + long faint outer tail
	var sl := 150.0 * (0.4 + 0.6 * minf(amt, 1.3))
	var streak := Color(1.0, 0.95, 0.85, 0.16 * minf(amt, 1.0))
	draw_line(p - Vector2(sl, 0.0), p + Vector2(sl, 0.0), streak, 3.0 + 2.0 * amt)
	draw_line(p - Vector2(60.0 * amt, 0.0), p + Vector2(60.0 * amt, 0.0), Color(1, 1, 1, 0.35 * amt), 1.0)
	var axis := (sc - p)
	for g in GHOSTS:
		var gp := p + axis * float(g["k"]) + dir_ghost_jitter(float(g["k"]))
		var gr := float(g["r"]) * (0.7 + 0.5 * amt)
		var gc: Color = g["c"]
		gc.a = float(g["a"]) * minf(amt, 1.2)
		# soft disc first, brighter small core: reads as a flare ghost, not a dot
		draw_circle(gp, gr, gc)
		var core := Color(1.0, 1.0, 1.0, gc.a * 0.8)
		draw_circle(gp, gr * 0.35, core)

func dir_ghost_jitter(k: float) -> Vector2:
	# ghosts wobble slightly off-axis (lens imperfection)
	return Vector2(sin(t * 0.6 + k * 9.0), cos(t * 0.5 + k * 7.0)) * 6.0

func _draw() -> void:
	var cx := float(Game.WIDTH) * 0.5
	var cy := float(Game.HEIGHT) * 0.5
	_draw_spectacle()
	# --- depth veils: drift on slow lissajous orbits; the camera-motion offset
	#     (amplified) makes them feel CLOSER than the play field ---
	var cam_shift := Vector2.ZERO
	if game and game.cam:
		cam_shift = (game.cam.position - Game.CENTER + game.cam.offset) * 0.5
	if veil_tex:
		for i in VEILS.size():
			var v: Dictionary = VEILS[i]
			var ang := t * float(v["sp"]) + float(v["ph"])
			var p := Vector2(cx + cos(ang) * 180.0, cy + sin(ang * 0.8) * 120.0) + cam_shift
			var r := float(v["r"])
			var c: Color = v["c"]
			c.a = float(v["a"])
			draw_texture_rect(veil_tex, Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false, c)
	# --- warp streaks while sprinting: radial lines sweeping outward from centre ---
	if warp > 0.01:
		var n := 26
		var maxr := Vector2(float(Game.WIDTH), float(Game.HEIGHT)).length() * 0.55
		for i in n:
			var a := TAU * float(i) / float(n) + 0.13 * sin(t * 0.7 + float(i) * 1.7)
			var dir := Vector2.from_angle(a)
			var ph := fposmod(t * (1.6 + 0.3 * fmod(float(i), 3.0)) + float(i) * 0.381, 1.0)
			var r0 := maxr * (0.25 + 0.75 * ph)
			var ln := (46.0 + 150.0 * warp) * (0.4 + 0.6 * ph)
			var p0 := Game.CENTER + dir * r0 + cam_shift
			var p1 := Game.CENTER + dir * (r0 + ln) + cam_shift
			var sc := Color(0.75, 0.88, 1.0)
			sc.a = 0.26 * warp * ph * ph   # streaks brighten as they sweep outward
			draw_line(p0, p1, sc, 1.0 + 2.0 * warp * ph)
