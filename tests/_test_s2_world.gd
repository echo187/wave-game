extends SceneTree
# S2 world slice headless checks (ROADMAP §2 #25, #26, #28):
#   - #25 cage distance LOD + wireframe/perf toggle (cosmetics hide/restore,
#     cages stay visible in wireframe, new proxies honour the toggle)
#   - #26 boss FOV kick (raises fov, decays to rest) + idle camera breathing
#     helper (calm-only, fades with speed/busy)
#   - #28 per-region prop table covers all 10 regions; props build/theme swap,
#     animation; wormhole background tint helper (neutral at 0, clamped,
#     region-tinted at 1) applied to the dome and env background
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . \
#      -s tests/_test_s2_world.gd

var fails := 0
var f := 0
var main
var w3d
var bg2d
var REG: Array = []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_FLOAT, TYPE_INT] and typeof(want) in [TYPE_FLOAT, TYPE_INT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-22s want %-22s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-54s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	REG = load("res://background.gd").REGIONS
	process_frame.connect(_on_frame)

func _cleanup() -> void:
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	print("S2 WORLD FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 4:
		run_checks()
		_cleanup()

func run_checks() -> void:
	print("=== S2 world: #25 LOD/wireframe, #26 camera, #28 props/warp tint ===")
	w3d = main.world3d
	bg2d = main.bg
	check_true("world3d exists", w3d != null)
	if w3d == null:
		return

	# --- #25 distance LOD for cages --------------------------------------
	check("cage LOD near visible", w3d.cage_lod_visible(120.0), true)
	check("cage LOD at threshold visible", w3d.cage_lod_visible(w3d.CAGE_LOD_DIST), true)
	check("cage LOD past threshold hidden", w3d.cage_lod_visible(w3d.CAGE_LOD_DIST + 1.0), false)
	check("cage LOD important far visible", w3d.cage_lod_visible(9999.0, true), true)
	var near_n := Node2D.new()
	near_n.position = Vector2(640.0, 360.0)
	near_n.name = "S2NearDummy"
	root.add_child(near_n)
	var far_n := Node2D.new()
	far_n.position = Vector2(1800.0, 360.0)
	far_n.name = "S2FarDummy"
	root.add_child(far_n)
	var boss_n := Node2D.new()
	boss_n.position = Vector2(1800.0, 360.0)
	boss_n.name = "S2BossDummy"
	root.add_child(boss_n)
	w3d.register_entity_as(near_n, "dart", 40.0)
	w3d.register_entity_as(far_n, "dart", 40.0)
	w3d.register_entity_as(boss_n, "boss", 120.0)
	check_true("near proxy has cage child", w3d._cages.has(near_n))
	check_true("boss proxy has cage child", w3d._cages.has(boss_n))
	w3d._sync_entity_proj()
	check("near cage visible", bool(w3d._cages[near_n].visible), true)
	check("far cage hidden by LOD", bool(w3d._cages[far_n].visible), false)
	check("far boss cage stays visible", bool(w3d._cages[boss_n].visible), true)
	check("far solid proxy still registered", w3d.has_entity(far_n), true)

	# --- #25 wireframe / perf toggle -------------------------------------
	check("wireframe off at start", w3d.wireframe, false)
	var stars0 = w3d.get_node_or_null("Stars0")
	check_true("Stars0 node exists", stars0 != null)
	check_true("wireframe on returns true", w3d.toggle_wireframe())
	check("wireframe flag on", w3d.wireframe, true)
	if stars0 != null:
		check("wireframe hides stars", bool(stars0.visible), false)
	if w3d.nebs.size() > 0:
		check("wireframe hides nebula billboards", bool(w3d.nebs[0].visible), false)
	check_true("wireframe dims far solid", w3d._ents[far_n].material_override == w3d._wire_solid_mat)
	check("wireframe cage forced visible (far)", bool(w3d._cages[far_n].visible), true)
	var wf_n := Node2D.new()
	wf_n.position = Vector2(640.0, 360.0)
	wf_n.name = "S2WireDummy"
	root.add_child(wf_n)
	w3d.register_entity_as(wf_n, "dart", 40.0)
	check_true("new proxy takes wire material while on",
			w3d._ents[wf_n].material_override == w3d._wire_solid_mat)
	check_true("wireframe off returns false", not w3d.toggle_wireframe())
	check("wireframe flag off", w3d.wireframe, false)
	if stars0 != null:
		check("wireframe restores stars", bool(stars0.visible), true)
	if w3d.nebs.size() > 0:
		check("wireframe restores nebulae", bool(w3d.nebs[0].visible), true)
	check_true("wireframe restores far solid material",
			w3d._ents[far_n].material_override != w3d._wire_solid_mat)
	check_true("wireframe restores new proxy material",
			w3d._ents[wf_n].material_override != w3d._wire_solid_mat)
	w3d._sync_entity_proj()
	check("after wire off far cage hidden again", bool(w3d._cages[far_n].visible), false)
	w3d.unregister_entity(near_n)
	w3d.unregister_entity(far_n)
	w3d.unregister_entity(boss_n)
	w3d.unregister_entity(wf_n)
	near_n.queue_free()
	far_n.queue_free()
	boss_n.queue_free()
	wf_n.queue_free()

	# --- #26 boss FOV kick ------------------------------------------------
	check("boss kick starts at rest", w3d.boss_fov_t, 0.0)
	w3d.mode_3d = true
	w3d._focus_t = 1.0
	w3d.focus = 1.0   # busy = 1 -> idle breathing = 0 for a clean fov read
	w3d._warp_t = 0.0
	w3d.warp = 0.0
	w3d.pulse = 0.0
	w3d.kick = 0.0
	w3d.dash_k = 0.0
	w3d.dash_t = 0.0
	w3d.boss_fov_t = 0.0
	w3d.vel = Vector2.ZERO
	w3d._process(0.016)
	var fov0: float = w3d.cam.fov
	w3d.boss_fov_kick(1.0)
	check("boss kick records amount", w3d.boss_fov_t, 1.0)
	w3d._process(0.016)
	var fov1: float = w3d.cam.fov
	check_true("boss kick raises fov (>= 6)", fov1 - fov0 >= 6.0)
	w3d.boss_fov_kick(5.0)
	check("boss kick clamps to max", w3d.boss_fov_t, w3d.BOSS_FOV_MAX)
	for _i in 120:
		w3d._process(1.0 / 60.0)
	check("boss kick decays to rest", w3d.boss_fov_t <= 0.001, true)

	# --- #26 idle camera breathing ---------------------------------------
	var peak_t := PI * 0.5 / 0.55
	check("idle breath at rest peaks 1", w3d.idle_breath(peak_t, 0.0, 0.0), 1.0)
	check("idle breath dies at speed 60", w3d.idle_breath(peak_t, 60.0, 0.0), 0.0)
	check("idle breath dies when busy", w3d.idle_breath(peak_t, 0.0, 1.0), 0.0)
	check_true("idle breath partial at half speed", w3d.idle_breath(peak_t, 30.0, 0.0) > 0.4
			and w3d.idle_breath(peak_t, 30.0, 0.0) < 0.6)
	# breathing reaches the camera fov in a calm frame
	w3d._focus_t = 0.0
	w3d.focus = 0.0
	w3d._warp_t = 0.0
	w3d.warp = 0.0
	w3d.dash_k = 0.0
	w3d.kick = 0.0
	w3d.boss_fov_t = 0.0
	w3d.vel = Vector2.ZERO
	w3d.sim_t = peak_t
	w3d._process(0.016)
	var fov_peak: float = w3d.cam.fov
	w3d.sim_t = peak_t * 3.0
	w3d._process(0.016)
	var fov_trough: float = w3d.cam.fov
	check_true("idle breath moves cam fov", fov_peak > fov_trough + 0.5)

	# --- #28 region hazard props -----------------------------------------
	check("prop table covers 10 regions", w3d.REGION_PROPS.size(), 10)
	var prop_ok := true
	var kinds := {}
	for i in w3d.REGION_PROPS.size():
		var sp: Dictionary = w3d.REGION_PROPS[i]
		if not sp.has("kind") or not sp.has("count") or not sp.has("color"):
			prop_ok = false
			continue
		if not str(sp["kind"]) in ["asteroid", "ice"]:
			prop_ok = false
		if int(sp["count"]) < 1 or int(sp["count"]) > w3d.REGION_PROP_SLOTS:
			prop_ok = false
		kinds[str(sp["kind"])] = true
	check_true("every region prop spec valid", prop_ok)
	check_true("both hazard kinds represented", kinds.has("asteroid") and kinds.has("ice"))
	if w3d._p1_sky == null:
		w3d._build_p1_sky()
	check_true("prop rig built with sky", w3d._p1_props != null)
	check("prop slots built", w3d._prop_nodes.size(), w3d.REGION_PROP_SLOTS)
	var theme_ok := true
	for i in 10:
		w3d._apply_region_props(i)
		var sp2: Dictionary = w3d.REGION_PROPS[i]
		var cnt := int(sp2["count"])
		var vis := 0
		for pn in w3d._prop_nodes:
			if bool(pn["mi"].visible):
				vis += 1
		if vis != cnt:
			theme_ok = false
		var want_col: Color = sp2["color"]
		if not w3d._prop_mat.albedo_color.is_equal_approx(Color(want_col.r, want_col.g, want_col.b, 0.92 if str(sp2["kind"]) == "ice" else 1.0)):
			theme_ok = false
	check_true("prop theme applies for all 10 regions", theme_ok)
	w3d._apply_region_props(2)
	check("ice region uses prism mesh", true if w3d._prop_nodes[0]["mi"].mesh is PrismMesh else false, true)
	w3d._apply_region_props(0)
	check("asteroid region uses sphere mesh", true if w3d._prop_nodes[0]["mi"].mesh is SphereMesh else false, true)
	# animation moves a visible prop; wireframe hides props
	w3d.t = 1.0
	var p0: Vector3 = w3d._prop_nodes[0]["mi"].position
	w3d._animate_region_props(0.1)
	var p1: Vector3 = w3d._prop_nodes[0]["mi"].position
	check_true("region props drift over time", not p1.is_equal_approx(p0))
	w3d.set_wireframe(true)
	check("wireframe hides region props", bool(w3d._p1_props.visible), false)
	w3d.set_wireframe(false)
	check("wireframe off shows region props", bool(w3d._p1_props.visible), true)

	# --- #28 wormhole background tint ------------------------------------
	check("warp tint neutral at 0", w3d.warp_bg_tint(0, 0.0), Color.WHITE)
	check("warp tint negative clamps neutral", w3d.warp_bg_tint(3, -2.0), Color.WHITE)
	var t1: Color = w3d.warp_bg_tint(0, 1.0)
	check_true("warp tint region 0 is region-tinted", not t1.is_equal_approx(Color.WHITE))
	check_true("warp tint clamped above 1", w3d.warp_bg_tint(0, 9.0).is_equal_approx(t1))
	var cb0: Color = REG[0]["col_b"]
	var want_t: Color = Color.WHITE.lerp(cb0.lerp(Color.WHITE, 0.25), 0.6)
	check_true("warp tint matches region col_b formula", t1.is_equal_approx(want_t))
	check_true("warp tint differs per region", not w3d.warp_bg_tint(1, 1.0).is_equal_approx(t1))
	# 2-D fallback helper matches
	check_true("background fallback warp_tint matches",
			bg2d.warp_tint(0, 1.0).is_equal_approx(t1))
	check("background fallback neutral at 0", bg2d.warp_tint(0, 0.0), Color.WHITE)
	# dome + env tint while warp eases high, restore at 0
	w3d.region_idx = 0
	w3d._apply_region_props(0)
	w3d.mode_3d = true
	w3d.warp = 0.0
	w3d._warp_t = 0.0
	w3d._animate_sky(0.016)
	var dome0: Color = w3d._p1_dome_mat.albedo_color
	w3d.warp = 1.0
	w3d._animate_sky(0.016)
	var dome1: Color = w3d._p1_dome_mat.albedo_color
	check_true("warp tint changes dome colour", not dome1.is_equal_approx(dome0))
	w3d.warp = 0.0
	w3d._warp_t = 1.0
	w3d._process(0.016)
	w3d.warp = 1.0
	w3d._process(0.016)
	var env_w: Color = w3d.we.environment.background_color
	check_true("warp tints env background", not env_w.is_equal_approx(w3d._base_bg))
	w3d._warp_t = 0.0
	w3d.warp = 0.0
	w3d._process(0.016)
	check_true("env background restores at warp 0",
			w3d.we.environment.background_color.is_equal_approx(w3d._base_bg))

	# source wiring check
	var src := FileAccess.get_file_as_string("res://world3d.gd")
	check_true("world3d has cage LOD wiring", src.find("cage_lod_visible(n.position.distance_to(Game.CENTER), big)") >= 0)
	check_true("world3d has boss fov kick in camera",
			src.find("boss_fov_t * BOSS_FOV_KICK") >= 0)
	check_true("world3d has idle breath in camera",
			src.find("breath * IDLE_BREATH_FOV") >= 0)
	check_true("world3d has props built with sky", src.find("_build_region_props()") >= 0)
	check_true("world3d animates props", src.find("_animate_region_props(delta)") >= 0)
