extends SceneTree
# Ground shadows on the deck (2026-12-17) headless checks:
#   A. shadow_shape: shrinks + lightens with air height, clamps at max
#   B. eligibility: ship + bosses always, larger enemies by proxy size,
#      small enemies / pickups / shots excluded, floor mode only
#   C. pure outline helpers: mesh verts deduped, shadow_hull = convex hull of
#      the flattened mesh under its live rotation (follows rotation + scale,
#      covers every vertex, empty for flat/empty input)
#   D. real player shadow: flat on deck, soft shader polygon, turns with the
#      proxy basis, shrinks + lightens when hopping / hovering (player.air_h),
#      restores on ground, wireframe hides it
#   E. dummy large enemies: dodeca outline is its own polygon (not a square),
#      shadow stays near proxy size, follows position, unregister + freed-node
#      cleanup, small enemy / pickup get no shadow, halo outline is smooth
# No user:// saves are read or written.

var fails := 0
var f := 0
var main
var w3d

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_FLOAT, TYPE_INT] and typeof(want) in [TYPE_FLOAT, TYPE_INT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-54s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _cleanup() -> void:
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	print("SHADOWS FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 2:
		main.set_tutorial = false
	if f == 4:
		run_checks()
		_cleanup()

# max signed distance of point p outside a CCW convex polygon (<= 0 inside)
func _polytope_outside(poly: PackedVector2Array, p: Vector2) -> float:
	var worst := -INF
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var e := b - a
		var nr := Vector2(e.y, -e.x).normalized()
		worst = maxf(worst, (p - a).dot(nr))
	return worst

func _hull_ok(poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	for i in poly.size():
		var o: Vector2 = poly[i]
		var a: Vector2 = poly[(i + 1) % poly.size()]
		var b: Vector2 = poly[(i + 2) % poly.size()]
		if (a - o).cross(b - o) <= 0.0:
			return false
	return true

func _extent(pts) -> float:
	var mn := Vector2.INF
	var mx := Vector2(-INF, -INF)
	for i in int(pts[0]):
		var p: Vector2 = pts[1][i]
		mn = mn.min(p)
		mx = mx.max(p)
	return maxf(mx.x - mn.x, mx.y - mn.y)

func _pts_extent(smat: ShaderMaterial) -> float:
	var arr: PackedVector2Array = smat.get_shader_parameter("pts")
	var n: int = int(smat.get_shader_parameter("count"))
	var mn := Vector2.INF
	var mx := Vector2(-INF, -INF)
	for i in n:
		mn = mn.min(arr[i])
		mx = mx.max(arr[i])
	return maxf(mx.x - mn.x, mx.y - mn.y)

func run_checks() -> void:
	print("=== ground shadows on the deck ===")
	w3d = main.world3d
	check_true("world3d exists", w3d != null)
	if w3d == null:
		return
	check_true("mode_3d on", w3d.mode_3d == true)

	# --- A. pure shadow shape ----------------------------------------------
	var s0: Vector2 = w3d.shadow_shape(0.0)
	var s_half: Vector2 = w3d.shadow_shape(0.45)
	var s_max: Vector2 = w3d.shadow_shape(5.0)
	check("ground shadow full scale", s0.x, 1.0)
	check("ground shadow base alpha", s0.y, w3d.SHADOW_BASE_ALPHA)
	check_true("higher shadow is smaller", s_half.x < s0.x)
	check_true("higher shadow is lighter", s_half.y < s0.y)
	check("shadow clamps at min scale", s_max.x, w3d.SHADOW_MIN_SCALE)
	check("shadow clamps at min alpha", s_max.y, w3d.SHADOW_MIN_ALPHA)
	check("negative height same as ground", w3d.shadow_shape(-1.0).x, 1.0)
	check_true("shadow size is close to hull", w3d.SHADOW_SIZE <= 1.4)
	check_true("shadow drops toward the camera", w3d.SHADOW_DROP > 0.0 and w3d.SHADOW_LEAN > 0.0)
	check_true("shadow edges are soft", w3d.SHADOW_FEATHER_IN > 0.0 and w3d.SHADOW_FEATHER_OUT > 0.0)
	check_true("shader draws black soft polygon", w3d.SHADOW_SHADER_CODE.contains("ALBEDO = vec3(0.0)") and w3d.SHADOW_SHADER_CODE.contains("smoothstep"))

	# --- B. eligibility -----------------------------------------------------
	check_true("ship eligible", w3d._shadow_ok("ship", 60.0))
	for k in ["boss", "aegis", "hydra", "titan", "prism", "choir", "monolith", "merkaba"]:
		check_true("boss kind eligible: " + k, w3d._shadow_ok(k, 40.0))
	check_true("large enemy eligible", w3d._shadow_ok("dodeca", 84.0))
	check_true("bulwark eligible", w3d._shadow_ok("bulwark", 84.0))
	check_true("splitter eligible", w3d._shadow_ok("splitter", 52.0))
	check_true("small enemy excluded", w3d._shadow_ok("dart", 40.0) == false)
	check_true("medium enemy excluded", w3d._shadow_ok("dodeca", 44.0) == false)
	check_true("pickup shard excluded", w3d._shadow_ok("shard", 48.0) == false)
	check_true("shot excluded", w3d._shadow_ok("bullet", 60.0) == false)
	w3d.mode_3d = false
	check_true("no shadows outside floor mode", w3d._shadow_ok("ship", 60.0) == false)
	w3d.mode_3d = true

	# --- C. pure outline helpers -------------------------------------------
	var tetra_mesh: Mesh = w3d._solid_mesh("chaser")
	var tetra_verts: PackedVector3Array = w3d.shadow_mesh_verts(tetra_mesh)
	check_true("tetra verts found", tetra_verts.size() >= 4 and tetra_verts.size() <= 16)
	var h0: PackedVector2Array = w3d.shadow_hull(tetra_verts, Basis())
	check_true("tetra outline is a triangle/kite", h0.size() >= 3 and h0.size() <= 4)
	check_true("tetra outline convex", _hull_ok(h0))
	var covers := true
	for v in tetra_verts:
		if _polytope_outside(h0, Vector2(v.x, v.z - w3d.SHADOW_LEAN * maxf(0.0, v.y))) > 0.001:
			covers = false
	check_true("tetra outline covers every vertex", covers)
	var h_turn: PackedVector2Array = w3d.shadow_hull(tetra_verts, Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -0.5))
	check_true("outline follows proxy rotation", h_turn.size() >= 3 and h0 != h_turn)
	check_true("rotated outline still convex", _hull_ok(h_turn))
	var h_big: PackedVector2Array = w3d.shadow_hull(tetra_verts, Basis.IDENTITY.scaled(Vector3.ONE * 2.0))
	var e0 := 0.0
	var ebig := 0.0
	for p in h0:
		e0 = maxf(e0, p.length())
	for p in h_big:
		ebig = maxf(ebig, p.length())
	check_true("outline follows proxy scale", ebig > e0 * 1.9)
	# taller origin leans the outline toward the camera (world -Z, down-screen)
	var h_lift: PackedVector2Array = w3d.shadow_hull(tetra_verts, Basis(), 0.6)
	var mz0 := 0.0
	for p in h0:
		mz0 += p.y
	mz0 /= float(h0.size())
	var mz1 := 0.0
	for p in h_lift:
		mz1 += p.y
	mz1 /= float(h_lift.size())
	check_true("lifted outline leans toward the camera", mz1 < mz0 - 0.05)
	check_true("lift leans only in depth", h_lift.size() == h0.size())
	check("flat/empty input has no outline", w3d.shadow_hull(PackedVector3Array(), Basis()).size(), 0)
	check("collinear input has no outline", w3d.shadow_hull(PackedVector3Array([Vector3(-1, 0, 0), Vector3(0, 0, 0), Vector3(1, 0, 0)]), Basis()).size(), 0)

	var dodeca_mesh: Mesh = w3d._solid_mesh("dodeca")
	var dodeca_verts: PackedVector3Array = w3d.shadow_mesh_verts(dodeca_mesh)
	check("dodeca mesh has 20 verts", dodeca_verts.size(), 20)
	check_true("dodeca mesh has full faces (108 verts)", dodeca_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 108)
	var dh: PackedVector2Array = w3d.shadow_hull(dodeca_verts, Basis())
	check_true("dodeca outline is a polygon (6-12 pts)", dh.size() >= 6 and dh.size() <= 12)
	check_true("dodeca outline convex", _hull_ok(dh))

	# --- D. real player shadow + hop / hover height -------------------------
	main.set_process(false)
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	main.set_process(false)
	var player = main.player
	check_true("player exists", player != null)
	if player != null:
		player.air_h = 0.0
		w3d._sync_entity_proj()
		check_true("player shadow created", w3d._shadows.has(player))
		if w3d._shadows.has(player):
			var psh: Dictionary = w3d._shadows[player]
			var pmi: MeshInstance3D = psh["mi"]
			var pmat: ShaderMaterial = psh["mat"]
			var want: Vector3 = w3d.arena_to_world(player.position)
			var mid: Vector2 = psh["mid"]
			check_true("player shadow visible", pmi.visible)
			check_true("player shadow sits toward the camera", mid.y < 0.0)
			check("player shadow x on entity", pmi.global_position.x - mid.x, want.x)
			check("player shadow z on entity", pmi.global_position.z - mid.y, want.z)
			check("player shadow deck height", pmi.global_position.y, w3d.SHADOW_Y)
			check("player shadow alpha on ground", pmat.get_shader_parameter("alpha"), w3d.SHADOW_BASE_ALPHA)
			check_true("shadow uses soft polygon shader", pmat.shader == w3d._shadow_shader)
			var pcount: int = int(pmat.get_shader_parameter("count"))
			check_true("ship shadow has a shape polygon", pcount >= 3 and pcount <= w3d.SHADOW_HULL_MAX)
			check_true("ship shadow does not fill its quad", pmi.basis.get_scale().x > _pts_extent(pmat) + 0.05)
			var q0: float = float(pmat.get_shader_parameter("quad_size"))
			check_true("player shadow quad matches mesh", absf(q0 - pmi.basis.get_scale().x) < 0.001)
			var max_ok: float = 60.0 * 0.01 * (w3d.SHADOW_SIZE + w3d.SHADOW_LEAN) + 2.0 * (w3d.SHADOW_FEATHER_OUT + 0.01) + 0.02
			check_true("player shadow is not oversized", q0 <= max_ok)
			var ext0: float = _pts_extent(pmat)
			player.air_h = 40.0
			w3d._sync_entity_proj()
			var a1: float = pmat.get_shader_parameter("alpha")
			var q1: float = float(pmat.get_shader_parameter("quad_size"))
			var ext1: float = _pts_extent(pmat)
			check_true("hop shadow is smaller", q1 < q0 - 0.0001)
			check_true("hop shadow outline shrinks", ext1 < ext0 - 0.0001)
			check_true("hop shadow is lighter", a1 < w3d.SHADOW_BASE_ALPHA - 0.001)
			var sh1: Vector2 = w3d.shadow_shape(40.0 * w3d.FLOOR_S)
			check("hop shadow size ratio matches helper", ext1 / ext0, sh1.x)
			check("hop shadow alpha matches helper", a1, sh1.y)
			player.air_h = 75.0
			w3d._sync_entity_proj()
			var q2: float = float(pmat.get_shader_parameter("quad_size"))
			check_true("hover apex shadow smallest so far", q2 < q1)
			w3d.set_wireframe(true)
			check_true("wireframe hides player shadow", not pmi.visible)
			w3d.set_wireframe(false)
			w3d._sync_entity_proj()
			check_true("wireframe off restores player shadow", pmi.visible)
			player.air_h = 0.0
			w3d._sync_entity_proj()
			check("ground shadow restores size", float(pmat.get_shader_parameter("quad_size")), q0)
			check("ground shadow restores alpha", pmat.get_shader_parameter("alpha"), w3d.SHADOW_BASE_ALPHA)

	# --- E. dummy large enemy shadows --------------------------------------
	var dummy := Node2D.new()
	dummy.position = Vector2(600.0, 400.0)
	root.add_child(dummy)
	w3d.register_entity_as(dummy, "dodeca", 84.0)
	w3d._sync_entity_proj()
	check_true("large enemy shadow created", w3d._shadows.has(dummy))
	if w3d._shadows.has(dummy):
		var dsh: Dictionary = w3d._shadows[dummy]
		var dmi: MeshInstance3D = dsh["mi"]
		var dmat: ShaderMaterial = dsh["mat"]
		var dw: Vector3 = w3d.arena_to_world(dummy.position)
		var dmid: Vector2 = dsh["mid"]
		var dq: float = float(dmat.get_shader_parameter("quad_size"))
		check_true("enemy shadow visible", dmi.visible)
		check("enemy shadow x", dmi.global_position.x - dmid.x, dw.x)
		check("enemy shadow z", dmi.global_position.z - dmid.y, dw.z)
		check_true("dodeca shadow has a polygon outline", int(dmat.get_shader_parameter("count")) >= 6)
		var dmax_ok: float = 84.0 * 0.01 * (w3d.SHADOW_SIZE + w3d.SHADOW_LEAN) + 2.0 * (w3d.SHADOW_FEATHER_OUT + 0.01) + 0.02
		check_true("dodeca shadow is not oversized", dq <= dmax_ok)
		check_true("dodeca shadow is not tiny", dq > 84.0 * 0.01 * 0.8)
		dummy.position = Vector2(300.0, 500.0)
		w3d._sync_entity_proj()
		var dw2: Vector3 = w3d.arena_to_world(dummy.position)
		check("shadow follows enemy x", dmi.global_position.x - dmid.x, dw2.x)
		check("shadow follows enemy z", dmi.global_position.z - dmid.y, dw2.z)
		w3d.unregister_entity(dummy)
		check_true("unregister removes shadow", not w3d._shadows.has(dummy))
		w3d.register_entity_as(dummy, "dodeca", 84.0)
		dummy.position = Vector2(500.0, 350.0)
		w3d._sync_entity_proj()
		check_true("re-registered enemy gets shadow", w3d._shadows.has(dummy))
		var before: int = w3d._shadows.size()
		dummy.free()
		w3d._sync_entity_proj()
		check("freed enemy shadow cleaned", w3d._shadows.size(), before - 1)

	var hdummy := Node2D.new()
	hdummy.position = Vector2(700.0, 300.0)
	root.add_child(hdummy)
	w3d.register_entity_as(hdummy, "halo", 60.0)
	w3d._sync_entity_proj()
	check_true("halo shadow created", w3d._shadows.has(hdummy))
	if w3d._shadows.has(hdummy):
		var hmat: ShaderMaterial = w3d._shadows[hdummy]["mat"]
		check_true("halo shadow outline is smooth", int(hmat.get_shader_parameter("count")) >= 8)
		var hq: float = float(hmat.get_shader_parameter("quad_size"))
		check_true("halo shadow is not huge", hq <= 60.0 * 0.01 * (w3d.SHADOW_SIZE + w3d.SHADOW_LEAN) + 2.0 * (w3d.SHADOW_FEATHER_OUT + 0.01) + 0.02)
	w3d.unregister_entity(hdummy)
	hdummy.queue_free()

	var small := Node2D.new()
	root.add_child(small)
	w3d.register_entity_as(small, "dart", 40.0)
	w3d._sync_entity_proj()
	check_true("small enemy has no shadow", not w3d._shadows.has(small))
	w3d.unregister_entity(small)
	small.queue_free()
	var pick := Node2D.new()
	root.add_child(pick)
	w3d.register_entity_as(pick, "shard", 48.0)
	w3d._sync_entity_proj()
	check_true("pickup has no shadow", not w3d._shadows.has(pick))
	w3d.unregister_entity(pick)
	pick.queue_free()
