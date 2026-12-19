extends SceneTree
# Slice C (2026-12-19) - hangar diorama: 3-D hull showcase behind the title
# hangar menu. Checks:
#   - hangar_diorama builds lights/camera/pedestal and rebuild()s every hull;
#     a junk id still yields geometry (world3d._ship_mesh owns the fallback)
#   - the mesh comes from world3d's real pipeline via a TREE-LESS instance
#   - spin/bob advance in _process
#   - main.gd parks the rect at z -90, disables viewport updates while hidden,
#     rebuilds on hull change and tracks window resizes
#   - hud.gd swaps bay art for the diorama only when hangar_from_title

var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var dio: Node3D = load("res://hangar_diorama.gd").new()
	dio.setup()
	check("rig built (env/lights/ped/ring/root/cam)", dio.get_child_count() >= 6, true)
	check("camera present", dio.find_children("*", "Camera3D", true, false).size() > 0, true)
	check("key+fill lights", dio.find_children("*", "Light3D", true, false).size() >= 2, true)

	# every real hull + a junk id produce geometry (fallback lives in _ship_mesh)
	for hull in ["sierpinski", "merkaba", "stellated", "junk99"]:
		dio.rebuild(hull)
		check("mesh for " + hull, dio._ship != null, true)
		if dio._ship != null:
			check("surfaces for " + hull, dio._ship.mesh.get_surface_count() >= 1, true)
	check("world3d builder tree-less", dio._w3 != null and not dio._w3.is_inside_tree(), true)
	check("last_hull tracked", dio.last_hull, "junk99")

	# spin + bob advance
	var ry: float = dio._ship_root.rotation.y
	var py: float = dio._ship_root.position.y
	dio._process(0.5)
	check("yaw advances", absf(dio._ship_root.rotation.y - ry) > 0.01, true)
	check("bob advances", absf(dio._ship_root.position.y - py) > 0.001, true)
	dio.free()

	# --- source wiring ---------------------------------------------------------
	var tsrc := FileAccess.get_file_as_string("res://tests/_test_diorama.gd")
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	check("main owns diorama_vp", msrc.contains("diorama_vp: SubViewport"), true)
	check("rect under world, over bg3d", msrc.contains("z_index = -90"), true)
	check("updates off while hidden", msrc.contains("SubViewport.UPDATE_DISABLED"), true)
	check("vp actually enters tree", msrc.contains("add_child(diorama_vp)"), true)
	check("hull change rebuilds", msrc.contains("diorama.rebuild(_diorama_hull)"), true)
	check("resize tracks vp", msrc.contains("diorama_vp.size = ws"), true)
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("hud caption drawn", hsrc.contains("_draw_diorama_caption()"), true)
	# text pins alone let a parse error slip through (caught 2026-12-19):
	# compile the touched scripts outright
	check("hud.gd compiles", (load("res://hud.gd") as Script) != null, true)
	check("main.gd compiles", (load("res://main.gd") as Script) != null, true)
	check("diorama compiles", (load("res://hangar_diorama.gd") as Script) != null, true)
	var bgfunc := hsrc.substr(hsrc.find("func _draw_hangar_bg"))
	bgfunc = bgfunc.substr(0, bgfunc.find("var _title_bg"))
	check("bay art gated on from-title", bgfunc.contains("hangar_from_title"), true)
	check("caption skips nebula", bgfunc.contains("return"), true)
	# a -s suite with no quit() hangs to the sweep timeout and reads as FAIL
	check("suite quits", tsrc.contains("\n\tquit(1 if fails > 0 else 0)\n"), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
	# house discipline: a -s SceneTree suite that never quits hangs until the
	# sweep's 180s timeout and reads as FAIL (caught 2026-12-19, slice C)
	quit(1 if fails > 0 else 0)
