extends SceneTree
# 3-D world detail pass (2026-12-17) headless checks:
#   A. Deck depth shade overlay (node, MUL material, gradient, wireframe)
#   B. Air dust motes (built, count, deterministic drift, region tint, wireframe)
#   C. Floor light pools tied to the flash pool (show, position, decay hide,
#      hidden outside floor mode and in wireframe)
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
	print("WORLD DETAIL FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 4:
		run_checks()
		_cleanup()

func run_checks() -> void:
	print("=== 3-D world detail: deck shade, air dust, floor light pools ===")
	w3d = main.world3d
	check_true("world3d exists", w3d != null)
	if w3d == null:
		return
	check_true("mode_3d on", w3d.mode_3d == true)
	check_true("floor rig built", w3d._p1_rig != null)

	# --- A. deck depth shade ------------------------------------------------
	var shade = w3d._deck_shade_mi
	check_true("deck shade exists", shade != null)
	if shade != null:
		check("deck shade named", shade.name, "DeckShade")
		var sm = shade.material_override
		check_true("shade material is StandardMaterial3D", sm is StandardMaterial3D)
		check("shade blend is MUL", sm.blend_mode, BaseMaterial3D.BLEND_MODE_MUL)
		check_true("shade gradient texture set", sm.albedo_texture != null)
		check("shade drawn before other transparents", sm.render_priority, -12)
		check_true("shade visible", shade.visible)
		check_true("shade sits just above deck", shade.position.z > 0.0 and shade.position.z < 3.0)
	w3d.set_wireframe(true)
	check_true("wireframe hides deck shade", shade == null or not shade.visible)
	w3d.set_wireframe(false)
	check_true("wireframe off restores deck shade", shade != null and shade.visible)

	# --- B. air dust motes --------------------------------------------------
	check("dust count constant", w3d.DUST_N, 72)
	check("dust data size", w3d._dust_data.size(), w3d.DUST_N)
	check_true("dust node built", w3d._dust_mmi != null and w3d._dust_mmi.multimesh != null)
	if w3d._dust_mmi != null:
		check("dust instance count", w3d._dust_mmi.multimesh.instance_count, w3d.DUST_N)
	var dm = w3d._dust_mat
	check_true("dust material additive", dm != null and dm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD)
	check_true("dust billboard keeps scale", dm != null and dm.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED and dm.billboard_keep_scale)
	if w3d._dust_data.size() >= 2:
		var mote: Dictionary = w3d._dust_data[0]
		var xf0: Transform3D = w3d.dust_mote_xf(0.0, mote)
		var xf1: Transform3D = w3d.dust_mote_xf(2.0, mote)
		var xf2: Transform3D = w3d.dust_mote_xf(0.0, mote)
		check_true("dust drift deterministic", str(xf0) == str(xf2))
		check_true("dust drifts over time", str(xf0) != str(xf1))
		check_true("dust sits above deck", xf0.origin.y > 0.0 and xf0.origin.y < 2.0)
		check_true("dust stays near base", xf0.origin.distance_to(mote["base"]) <= float(mote["amp"]) * 1.5)
	w3d._apply(0)
	var c0: Color = w3d._dust_mat.albedo_color
	w3d._apply(2)
	var c2: Color = w3d._dust_mat.albedo_color
	check_true("dust tint follows region", absf(c0.r - c2.r) + absf(c0.g - c2.g) + absf(c0.b - c2.b) > 0.001)
	w3d.set_wireframe(true)
	check_true("wireframe hides dust", w3d._dust_mmi == null or not w3d._dust_mmi.visible)
	w3d.set_wireframe(false)
	check_true("wireframe off shows dust", w3d._dust_mmi != null and w3d._dust_mmi.visible)

	# --- C. floor light pools -----------------------------------------------
	var at := Vector2(420.0, 380.0)
	w3d.flash_light(at, Color(1.0, 0.55, 0.25), 0.6, 0.4, 1.0)
	check("floor pools match light pool", w3d._flash_pools.size(), w3d.FLASH_POOL)
	w3d._sync_flash_lights(0.01)
	var shown := 0
	var pool_i := -1
	for i in w3d._flash_pools.size():
		if w3d._flash_pools[i].visible:
			shown += 1
			pool_i = i
	check("one floor pool shown", shown, 1)
	if pool_i >= 0:
		var pool = w3d._flash_pools[pool_i]
		var pmat = w3d._flash_pool_mats[pool_i]
		var want: Vector3 = w3d.arena_to_world(at)
		check("pool x matches flash", pool.global_position.x, want.x)
		check("pool z matches flash", pool.global_position.z, want.z)
		check_true("pool just above deck", pool.global_position.y > 0.0 and pool.global_position.y < 0.05)
		check_true("pool shows flash colour", pmat.albedo_color.r > 0.1 and pmat.albedo_color.r > pmat.albedo_color.b)
		check_true("pool material additive", pmat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD)
		w3d.set_wireframe(true)
		check_true("wireframe hides floor pool", not pool.visible)
		w3d.set_wireframe(false)
		w3d._sync_flash_lights(0.6)
		check_true("expired floor pool hidden", not pool.visible)
	# pools never show outside floor mode
	w3d.flash_light(at, Color(1.0, 1.0, 1.0), 0.5, 0.5, 1.0)
	w3d.mode_3d = false
	w3d._sync_flash_lights(0.01)
	var any2d := false
	for fp in w3d._flash_pools:
		if fp.visible:
			any2d = true
	check("pools hidden outside floor mode", any2d, false)
	w3d.mode_3d = true
	w3d._sync_flash_lights(1.0)
	w3d._apply(0)
