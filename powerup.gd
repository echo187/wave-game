class_name PowerUp
extends Node2D

var type := "weapon"
var active := true
var timer := 0.0
# B1: tier roll at spawn (main._roll_tier). 0 common ×1 · 1 uncommon ×2 ·
# 2 rare ×3 · 3 epic ×5. Epic odds come from the source (bosses/harvest).
var tier := 0
const TIER_MULT := [1, 2, 3, 5]
const TIER_NAME := ["", "UNCOMMON", "RARE", "EPIC"]
const TIER_COL := [Color.WHITE, Color(0.4, 1.0, 0.55), Color(0.72, 0.45, 1.0), Color(1.0, 0.82, 0.25)]

func mult() -> int:
	return TIER_MULT[clampi(tier, 0, 3)]
var game  # G3.3b: back-ref to main, set at spawn; used to register the 3-D proxy

# unit cube verts for the stamina drop (Fx3d.poly derives faces/edges itself)
const _CUBE := [
	Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
	Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]

func _ready() -> void:
	position = Vector2(Game.WIDTH + 40.0, randf_range(90.0, Game.HEIGHT - 90.0))
	# G3.3b: 3-D handoff - each drop type becomes its own real solid
	if game != null and game.world3d != null:
		# P5: 30 reg -> ~24 screen px at the floor cam (0.61 screen/reg), the
		# minimum of the pickup hierarchy (shard < fuel < powerup reads by size)
		game.world3d.register_entity_as(self, "drop", 30.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	# same spin language as the retired 2-D glyphs, plus the up/down bob
	var t := timer
	var b := Basis(Vector3.UP, t * 0.6) * Basis(Vector3.RIGHT, 0.25)
	match type:
		"weapon":
			b = Basis(Vector3.UP, t * 1.05) * Basis(Vector3.RIGHT, sin(t * 0.7) * 0.35)
		"shield":
			b = Basis(Vector3.UP, t * 0.55) * Basis(Vector3.RIGHT, t * 0.8)
		"invincible":
			b = Basis(Vector3.UP, t * 0.5) * Basis(Vector3.RIGHT, t * 0.72) * Basis(Vector3.FORWARD, t * 0.25)
		"speed":
			b = Basis(Vector3.UP, t * 0.42) * Basis(Vector3.RIGHT, t * 0.78)
		"phase":
			# R6: slow dreamy tumble — the ring rolls over its own axis
			b = Basis(Vector3.UP, t * 0.3) * Basis(Vector3.FORWARD, t * 0.95)
		"pow":
			# energetic double tumble — a spike ball begging to detonate
			b = Basis(Vector3.UP, t * 0.85) * Basis(Vector3.RIGHT, t * 1.15)
		_:
			pass
	var vc := _color()
	if tier > 0:
		# B1: tier tints the 3-D solid toward its rarity colour
		vc = vc.lerp(TIER_COL[tier], 0.45)
	return {"basis": b, "col": vc,
			"off": Vector3(0.0, sin(t) * 5.0, 0.0),  # px
			# P5: powerups hover a touch higher than fuel cells - the pickup
			# hierarchy reads vertically (shard < fuel < powerup).
			"lift": 0.06 + 0.04 * sin(t * 1.7)}

func _process(_delta: float) -> void:
	queue_redraw()

func update() -> void:
	# update() runs on the fixed 1/60 step — advance real time, not 6x
	timer += 1.0 / 60.0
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
		"phase":
			return Color(0.72, 0.45, 1.0)
		"pow":
			return Color(1.0, 0.8, 0.12)   # comic-book yellow
		"hole":
			return Color(0.55, 0.3, 1.0)   # singularity violet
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
		"phase":
			return "P"
		"pow":
			return "*"   # wordless (user ask): the spinning gold star is the tell
		"hole":
			return "O"   # the void itself; blackhole.gd does the rest
	return "?"

func _draw() -> void:
	var off := sin(timer) * 5.0
	var c := _color()
	var cc := Vector2(0.0, off)
	# B1: tier ring — drawn in BOTH render paths so upgraded drops always read
	# as upgraded, even when the 3-D proxy owns the solid
	if tier > 0:
		var tc: Color = TIER_COL[tier]
		var pulse := 0.55 + 0.45 * sin(timer * 3.0)
		var ring: Color = tc
		ring.a = 0.75 * pulse
		draw_arc(Vector2.ZERO, 24.0 + float(tier) * 2.0, 0.0, TAU, 36, ring, 2.0)
		var glow: Color = tc
		glow.a = 0.12 * pulse
		draw_circle(Vector2.ZERO, 26.0 + float(tier) * 2.0, glow)
	# G3.3b: the 3-D proxy owns the solid; 2-D keeps only the type label
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		var lc := Color.WHITE
		lc.a = 0.85
		draw_string(ThemeDB.fallback_font, Vector2(-5, 30.0), _label(),
				HORIZONTAL_ALIGNMENT_LEFT, 20, 11, lc)
		return
	# shared soft halo
	var g := c
	g.a = 0.22
	draw_circle(cc, 22.0, g)
	# each type is a real rotating 3D solid (Fx3d software projection) — the same
	# sacred-geometry family the enemies and bosses are drawn in, so drops read
	# as part of the world instead of flat UI glyphs
	# Slower, calmer spins. Every small solid draws ORTHOGRAPHIC (persp = 0.0):
	# the perspective denominator can never blow up, so no deformation spikes
	# ever. The dart keeps perspective (it is the big shape). sierp is already
	# orthographic internally; its 5th arg is FACING (was wrongly t * 0.9).
	var t := timer
	match type:
		"weapon":
			# forward dart: the projectile itself, tumbling as it flies
			Fx3d.dart(self, cc, 13.0, t * 1.05, sin(t * 0.7) * 0.35, 0.0, c, 1.6, 0.55)
		"shield":
			# icosahedron: a shell of light
			Fx3d.ico(self, cc, 9.5, t * 0.55, t * 0.8, 0.0, c, 1.5, 0.5, 0.0)
		"invincible":
			# merkaba: two interlocked tetrahedra, ascended geometry
			Fx3d.merkaba(self, cc, 12.0, t * 0.5, t * 0.72, t * 0.25, c, Color(1.0, 1.0, 1.0), 1.5, 0.55, 0.0)
		"speed":
			# small stellated dodecahedron: spikes = velocity
			Fx3d.stellated(self, cc, 7.0, t * 0.42, t * 0.78, t * 0.3, c, 1.6, 0.6, 0.0)
		"xp":
			# octahedron gem
			Fx3d.octa(self, cc, 12.0, t * 0.62, t * 0.9, 0.0, c, 1.6, 0.5, 0.0)
		"health":
			# tetrahedron core (down = false keeps the upright pose)
			Fx3d.tetra(self, cc, 13.0, t * 0.52, t * 0.75, 0.0, c, 1.7, 0.5, false, 0.0)
		"energy":
			# sierpinski energy lattice, hue drifting around the type colour
			Fx3d.sierp(self, cc, 12.0, t * 0.38, PI / 2.0, Fx3d.color_hue(c), 0.55, 1.0, 1.3, 0.45, 0.55, 0.05, 1)
		"stamina":
			# hexahedron cube
			Fx3d.poly(self, _CUBE, cc, 10.0, t * 0.55, t * 0.85, t * 0.22, c, 1.6, 0.5, 0.0)
		"pow":
			# stellated spike ball, spinning hot — the burst waiting to happen
			Fx3d.stellated(self, cc, 8.0, t * 0.85, t * 1.15, t * 0.5, c, 1.7, 0.6, 0.0)
		_:
			Fx3d.octa(self, cc, 12.0, t * 0.6, t * 0.9, 0.0, c, 1.6, 0.5, 0.0)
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