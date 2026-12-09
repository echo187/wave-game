class_name PowerUp
extends Node2D

var type := "weapon"
var active := true
var timer := 0.0

# unit cube verts for the stamina drop (Fx3d.poly derives faces/edges itself)
const _CUBE := [
	Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
	Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]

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
	var off := sin(timer) * 5.0
	var c := _color()
	var cc := Vector2(0.0, off)
	# shared soft halo
	var g := c
	g.a = 0.22
	draw_circle(cc, 22.0, g)
	# each type is a real rotating 3D solid (Fx3d software projection) — the same
	# sacred-geometry family the enemies and bosses are drawn in, so drops read
	# as part of the world instead of flat UI glyphs
	var t := timer
	match type:
		"weapon":
			# forward dart: the projectile itself, tumbling as it flies
			Fx3d.dart(self, cc, 13.0, t * 1.7, sin(t * 0.7) * 0.35, 0.0, c, 1.6, 0.55)
		"shield":
			# icosahedron: a shell of light
			Fx3d.ico(self, cc, 9.5, t * 0.9, t * 1.3, 0.0, c, 1.5, 0.5)
		"invincible":
			# merkaba: two interlocked tetrahedra, ascended geometry
			Fx3d.merkaba(self, cc, 12.0, t * 0.8, t * 1.15, t * 0.4, c, Color(1.0, 1.0, 1.0), 1.5, 0.55)
		"speed":
			# small stellated dodecahedron: spikes = velocity
			Fx3d.stellated(self, cc, 7.0, t * 0.7, t * 1.25, t * 0.5, c, 1.6, 0.6)
		"xp":
			# octahedron gem
			Fx3d.octa(self, cc, 12.0, t * 1.0, t * 1.45, 0.0, c, 1.6, 0.5)
		"health":
			# tetrahedron core
			Fx3d.tetra(self, cc, 13.0, t * 0.85, t * 1.2, 0.0, c, 1.7, 0.5)
		"energy":
			# sierpinski energy lattice, hue drifting around the type colour
			Fx3d.sierp(self, cc, 12.0, t * 0.6, t * 0.9, Fx3d.color_hue(c), 0.55, 1.0, 1.3, 0.45, 0.55, 0.05, 1)
		"stamina":
			# hexahedron cube
			Fx3d.poly(self, _CUBE, cc, 10.0, t * 0.9, t * 1.35, t * 0.35, c, 1.6, 0.5)
		_:
			Fx3d.octa(self, cc, 12.0, t, t * 1.4, 0.0, c, 1.6, 0.5)
	# small label under the glyph
	var lc := Color.WHITE
	lc.a = 0.85
	draw_string(ThemeDB.fallback_font, Vector2(-5, 30.0), _label(),
			HORIZONTAL_ALIGNMENT_LEFT, 20, 11, lc)

func check_collect(p: Vector2) -> bool:
	if p.distance_to(position) < 34.0:
		active = false
		return true
	return false