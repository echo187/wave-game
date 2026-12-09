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
# Deliberately faint: gameplay readability wins over atmosphere.

var game  # back-ref to main (untyped: avoids a script cycle)
var t := 0.0
var warp := 0.0            # eased 0..1 boost-streak intensity
var veil_tex: ImageTexture

const VEILS := [
	{"c": Color(0.45, 0.62, 0.85), "r": 420.0, "sp": 0.021, "ph": 0.0, "a": 0.055},
	{"c": Color(0.85, 0.60, 0.45), "r": 330.0, "sp": 0.016, "ph": 2.1, "a": 0.045},
	{"c": Color(0.55, 0.45, 0.85), "r": 520.0, "sp": 0.012, "ph": 4.4, "a": 0.050},
]

func _ready() -> void:
	z_index = 6
	_make_veil_tex()

func _make_veil_tex() -> void:
	# one shared soft radial sprite; per-veil colour/alpha via the modulate param
	var n := 96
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
	warp = lerpf(warp, 1.0 if boosting else 0.0, 1.0 - exp(-delta * 6.0))
	queue_redraw()

func _draw() -> void:
	var cx := float(Game.WIDTH) * 0.5
	var cy := float(Game.HEIGHT) * 0.5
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
