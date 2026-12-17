extends SceneTree
# ROADMAP §3b deferred world slice headless checks (2026-12-17):
#   N3 v2: crystal field + ion storm sky families (built, family visibility,
#          region tint, deterministic animation; aurora/pulsar still pinned)
#   N4 v2: procedural floor texture families (generated maps, theme table
#          keeps CC0 indices 0..2, tint/override semantics)
#   N2 v2: fallen champion crown rig on entities carrying meta fallen_crown
#          (attached, visible, hidden in wireframe, removed on unregister)
# No user:// saves are read or written.

var fails := 0
var f := 0
var main
var w3d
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
	print("S3B WORLD FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 4:
		run_checks()
		_cleanup()

func run_checks() -> void:
	print("=== S3b world: N3 crystal/ion, N4 procedural floors, N2 crown rig ===")
	w3d = main.world3d
	check_true("world3d exists", w3d != null)
	if w3d == null:
		return

	# --- N3 crystal field + ion storm ------------------------------------
	var fam: Array = w3d.SKY_FAMILY
	check("SKY_FAMILY covers 10 regions", fam.size(), 10)
	check("index 0 stays aurora", fam[0], "aurora")
	check("index 1 stays pulsar", fam[1], "pulsar")
	check_true("crystal family present", fam.has("crystal"))
	check_true("ion family present", fam.has("ion"))
	check("index 2 is crystal", fam[2], "crystal")
	check("index 4 is ion", fam[4], "ion")
	check_true("crystal nodes built (>=3)", w3d._crystals.size() >= 3)
	check_true("ion nodes built (>=3)", w3d._ion.size() >= 3)

	# aurora region hides crystal + ion
	w3d._apply(0)
	var cr_vis0 := false
	for cr in w3d._crystals:
		if cr["mi"].visible:
			cr_vis0 = true
	var io_vis0 := false
	for io in w3d._ion:
		if io["mi"].visible:
			io_vis0 = true
	check("aurora hides crystals", cr_vis0, false)
	check("aurora hides ion sheets", io_vis0, false)

	# crystal region shows crystals only, tinted with col_b
	w3d._apply(2)
	var cr_vis2 := 0
	var cr_tint_ok := true
	for cr in w3d._crystals:
		if cr["mi"].visible:
			cr_vis2 += 1
			var ac: Color = cr["mat"].albedo_color
			var cb: Color = REG[2]["col_b"]
			if absf(ac.r - cb.r) > 0.01 or absf(ac.g - cb.g) > 0.01 or absf(ac.b - cb.b) > 0.01:
				cr_tint_ok = false
	check("crystal family shows all crystal nodes", cr_vis2, w3d._crystals.size())
	check_true("crystal tint uses region col_b", cr_tint_ok)
	var io_vis2 := false
	for io in w3d._ion:
		if io["mi"].visible:
			io_vis2 = true
	check("crystal region hides ion sheets", io_vis2, false)

	# ion region shows ion sheets only, tinted with col_a
	w3d._apply(4)
	var io_vis4 := 0
	var io_tint_ok := true
	for io in w3d._ion:
		if io["mi"].visible:
			io_vis4 += 1
			var ac2: Color = io["mat"].albedo_color
			var ca: Color = REG[4]["col_a"]
			if absf(ac2.r - ca.r) > 0.01 or absf(ac2.g - ca.g) > 0.01 or absf(ac2.b - ca.b) > 0.01:
				io_tint_ok = false
	check("ion family shows all ion nodes", io_vis4, w3d._ion.size())
	check_true("ion tint uses region col_a", io_tint_ok)
	var cr_vis4 := false
	for cr in w3d._crystals:
		if cr["mi"].visible:
			cr_vis4 = true
	check("ion region hides crystals", cr_vis4, false)

	# deterministic animation on a visible family
	w3d._apply(2)
	w3d.t = 0.0
	w3d._animate_sky(1.0 / 60.0)
	var cr0 = w3d._crystals[0]
	var ry0: float = cr0["mi"].rotation.y
	var py0: float = cr0["mi"].position.y
	var a0: float = cr0["mat"].albedo_color.a
	w3d.t = 0.4
	w3d._animate_sky(1.0 / 60.0)
	check_true("crystal animates rotation", not is_equal_approx(cr0["mi"].rotation.y, ry0))
	check_true("crystal animates position", not is_equal_approx(cr0["mi"].position.y, py0))
	check_true("crystal animates alpha", not is_equal_approx(cr0["mat"].albedo_color.a, a0))
	w3d._apply(4)
	w3d.t = 0.0
	w3d._animate_sky(1.0 / 60.0)
	var io0 = w3d._ion[0]
	var ix0: float = io0["mi"].position.x
	var ia0: float = io0["mat"].albedo_color.a
	w3d.t = 0.4
	w3d._animate_sky(1.0 / 60.0)
	check_true("ion animates drift", not is_equal_approx(io0["mi"].position.x, ix0))
	check_true("ion animates alpha", not is_equal_approx(io0["mat"].albedo_color.a, ia0))

	# wireframe hides crystal/ion nodes and restores the active family after
	w3d.region_idx = 2
	w3d._apply(2)
	w3d.set_wireframe(true)
	var cr_vis_wf := false
	for cr in w3d._crystals:
		if cr["mi"].visible:
			cr_vis_wf = true
	check("wireframe hides crystals", cr_vis_wf, false)
	w3d.set_wireframe(false)
	var cr_vis_restored := 0
	for cr in w3d._crystals:
		if cr["mi"].visible:
			cr_vis_restored += 1
	check("wireframe off restores crystal family", cr_vis_restored, w3d._crystals.size())
	w3d.set_wireframe(true)
	w3d._apply(2)
	var cr_wf_apply := 0
	for cr in w3d._crystals:
		if cr["mi"].visible:
			cr_wf_apply += 1
	check("region change under wireframe keeps crystals hidden", cr_wf_apply, 0)
	w3d.set_wireframe(false)
	w3d.region_idx = 0
	w3d._apply(0)

	# --- N4 procedural floor families ------------------------------------
	var proc: Array = w3d.FLOOR_PROC_THEMES
	check_true("at least 2 procedural floor families", proc.size() >= 2)
	for nm in proc:
		check_true("theme table contains %s" % nm, w3d.FLOOR_THEMES.has(nm))
	check("theme table still covers 10 regions", w3d.FLOOR_THEMES.size(), 10)
	check("CC0 index 0 kept", w3d.FLOOR_THEMES[0], "granite_tile")
	check("CC0 index 1 kept", w3d.FLOOR_THEMES[1], "blue_metal_plate")
	check("CC0 index 2 kept", w3d.FLOOR_THEMES[2], "metal_plate")
	var streak_ok := true
	for i in range(1, w3d.FLOOR_THEMES.size()):
		if w3d.FLOOR_THEMES[i] == w3d.FLOOR_THEMES[i - 1]:
			streak_ok = false
	check_true("no floor skin repeats back-to-back", streak_ok)
	if w3d._floor_mat == null:
		w3d._update_p1_floor()
	check_true("floor slab material recorded", w3d._floor_mat != null)
	if w3d._floor_mat != null:
		var seen_tex := {}
		for nm in proc:
			w3d.floor_skin = nm
			w3d._apply_floor_theme(5)
			var at = w3d._floor_mat.albedo_texture
			check_true("%s sets generated albedo" % nm, at != null and at is ImageTexture)
			check_true("%s leaves roughness map unset" % nm, w3d._floor_mat.roughness_texture == null)
			check("%s disables normal map" % nm, w3d._floor_mat.normal_enabled, false)
			var want_tint: Color = w3d.FLOOR_TINT_BASE.lerp(REG[5]["col_b"], 0.35)
			check_true("%s tinted toward col_b" % nm, w3d._floor_mat.albedo_color.is_equal_approx(want_tint))
			if at != null:
				seen_tex[at] = true
		check("procedural families build distinct maps", seen_tex.size(), proc.size())
		# override cleared -> table skin back (region 0 = CC0 granite_tile)
		w3d.floor_skin = ""
		w3d._apply_floor_theme(0)
		check("override cleared restores CC0 skin",
				String(w3d._floor_mat.albedo_texture.resource_path),
				"res://assets/textures/granite_tile_diff_1k.jpg")

	# --- N2 fallen champion crown rig ------------------------------------
	var dummy := Node2D.new()
	dummy.name = "S3bCrownDummy"
	dummy.position = Vector2(640.0, 360.0)
	dummy.set_meta("fallen_crown", true)
	root.add_child(dummy)
	w3d.register_entity_as(dummy, "dodeca", 54.0)
	check_true("crown attached for fallen_crown meta", w3d.has_fallen_crown(dummy))
	var crown = w3d._crowns.get(dummy)
	check_true("crown node is a Node3D", crown is Node3D)
	if crown is Node3D:
		check_true("crown visible by default", crown.visible)
		check_true("crown has ring + 6 spikes", crown.get_child_count() >= 7)
		w3d._sync_entity_proj()
		w3d.set_wireframe(true)
		check("wireframe hides crown", crown.visible, false)
		w3d.set_wireframe(false)
		check("wireframe off shows crown", crown.visible, true)
	w3d.unregister_entity(dummy)
	check("crown removed on unregister", w3d.has_fallen_crown(dummy), false)
	check("crown map cleared", w3d._crowns.has(dummy), false)
	dummy.queue_free()
	# an entity without the meta gets no crown
	var plain := Node2D.new()
	plain.name = "S3bPlainDummy"
	root.add_child(plain)
	w3d.register_entity_as(plain, "dodeca", 40.0)
	check("plain entity has no crown", w3d.has_fallen_crown(plain), false)
	w3d.unregister_entity(plain)
	plain.queue_free()
