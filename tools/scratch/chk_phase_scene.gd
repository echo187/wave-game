extends Node
# Headless scene-boot sanity for R6 phase shift (extends Node: needs a scene
# that instances this script so the Controls/Game/Meta autoloads exist for
# player.gd compilation; the old tests/chk_phase_scene.tscn is deleted).
# Covers: controls default + PAGE entry, phantom placement, timer
# decrement/clamp, torus drop mesh, powerup label/color/visual.

var fails := 0

func _fail(msg: String, extra = null) -> void:
	if extra == null:
		print("FAIL: ", msg)
	else:
		print("FAIL: ", msg, " -> ", extra)
	fails += 1

func _ready() -> void:
	# 1. controls: phase action defaulted to Q, PAGE entry present
	var Cs = load("res://controls.gd")
	if not Cs.DEFAULTS.has("phase"):
		_fail("controls phase default missing")
	elif Cs.DEFAULTS["phase"][0]["code"] != KEY_Q:
		_fail("phase default is not Q: ", Cs.DEFAULTS["phase"][0])
	var in_page := false
	for row in Cs.PAGE:
		if row[0] == "phase":
			in_page = true
	if not in_page:
		_fail("phase missing from controls PAGE")
	# 2. player: phantom_positions + timer
	var Ps = load("res://player.gd")
	var p = Ps.new()
	if p.phantom_positions().size() != 0:
		_fail("phantoms exist while inactive")
	p.phase_charges = 2
	p.phase_timer = p.PHASE_DUR
	p.position = Vector2(500, 400)
	p.facing = 0.0
	var pp: Array = p.phantom_positions()
	if pp.size() != 2:
		_fail("expected 2 phantoms, got %d" % pp.size())
	else:
		var a: Vector2 = pp[0]
		var bq: Vector2 = pp[1]
		print("phantom offsets: ", a - p.position, " / ", bq - p.position)
		if not (a.x < 500.0 and bq.x < 500.0):
			_fail("phantoms not placed behind the nose")
		if absf(a.y - bq.y) < 50.0:
			_fail("phantoms not flanked wide enough: dy=", absf(a.y - bq.y))
	p.update()
	if p.phase_timer >= p.PHASE_DUR or p.phase_timer < 0.0:
		_fail("phase_timer not decrementing: %f" % p.phase_timer)
	p.phase_timer = 0.5
	p.update()
	if p.phase_timer != 0.0:
		_fail("phase_timer not clamped: %f" % p.phase_timer)
	p.free()
	# 3. world3d: phase drop mesh builds (torus)
	var w3s = load("res://world3d.gd")
	var w = w3s.new()
	add_child(w)
	var m: ArrayMesh = w._drop_mesh("phase")
	if m == null or m.get_surface_count() == 0:
		_fail("phase drop mesh empty")
	else:
		var verts: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		print("phase mesh verts: ", verts.size())
		if verts.size() < 36 * 6 * 3:
			_fail("torus tessellation too small: %d" % verts.size())
	w.queue_free()
	# 4. powerup: phase label/color/visual
	var Pus = load("res://powerup.gd")
	var pu = Pus.new()
	pu.type = "phase"
	if pu._label() != "P":
		_fail("phase label: ", pu._label())
	if pu._color() != Color(0.72, 0.45, 1.0):
		_fail("phase color: ", pu._color())
	var ev: Dictionary = pu.entity_visual()
	if ev.is_empty():
		_fail("phase entity_visual empty")
	elif not ev.has("basis") or not ev.has("col"):
		_fail("phase entity_visual missing keys: ", ev)
	pu.free()
	print("FAILS: ", fails)
	print("PASS" if fails == 0 else "SOME CHECKS FAILED")
	get_tree().quit(0 if fails == 0 else 1)

