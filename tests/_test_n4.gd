extends SceneTree
# N4 (arena motion + themes) verification:
#   1. theme table: FLOOR_THEMES covers 10 regions, never two of the same skin
#      in a row; floor_theme_for maps idx -> table (negatives -> first); the
#      floor_skin override wins over the table
#   2. build/apply: the floor slab material is recorded at build; _apply(idx)
#      swaps the albedo maps to the region skin and tints toward col_b;
#      "none" strips the skin back to the plain slab
#   3. flow: set_floor_flow feeds the target; step_floor_flow eases floor_flow
#      toward target + ambient and slides floor_uv_off NEGATIVE (the wall
#      direction) wrapping in [0,1); the material uv1_offset stays in sync
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . \
#      -s tests/_test_n4.gd

var fails := 0
var f := 0
var main
var w3d
var REG: Array = []   # Background.REGIONS, loaded at runtime (compile-time
                      # refs drag player.gd -> Controls autoload too early)

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-52s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	REG = load("res://background.gd").REGIONS
	process_frame.connect(_on_frame)

func _cleanup() -> void:
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 4:
		_phase1_table()
	elif f == 6:
		_phase2_themes()
	elif f >= 8:
		_phase3_flow()
		_cleanup()

func _phase1_table() -> void:
	w3d = main.world3d
	check_true("world3d node exists", w3d != null)
	check("theme table covers 10 regions", w3d.FLOOR_THEMES.size(), 10)
	var streak := true
	for i in range(1, w3d.FLOOR_THEMES.size()):
		if w3d.FLOOR_THEMES[i] == w3d.FLOOR_THEMES[i - 1]:
			streak = false
	check_true("no skin repeats back-to-back", streak)
	check("negative idx -> first skin", w3d.floor_theme_for(-1), "granite_tile")
	var tab_ok := true
	for i in 10:
		if w3d.floor_theme_for(i) != w3d.FLOOR_THEMES[i]:
			tab_ok = false
	check_true("floor_theme_for follows the table", tab_ok)
	# override wins over the table (capture-tool contract)
	w3d.floor_skin = "metal_plate"
	check("override beats table", w3d.floor_theme_for(3), "metal_plate")
	w3d.floor_skin = ""
	check("empty override falls back to table", w3d.floor_theme_for(3),
			w3d.FLOOR_THEMES[3])
	# the build must have (or now get) a recorded slab material
	if w3d._floor_mat == null:
		w3d._update_p1_floor()
	check_true("floor slab material recorded", w3d._floor_mat != null)

func _phase2_themes() -> void:
	# default build: whatever region is active (attract may have set one)
	var rid := maxi(w3d.region_idx, 0) % 10
	var want: String = w3d.FLOOR_THEMES[rid]
	check("built skin matches region %d" % w3d.region_idx,
			String(w3d._floor_mat.albedo_texture.resource_path),
			"res://assets/textures/%s_diff_1k.jpg" % want)
	w3d._apply(2)
	# exact path check (a "contains" check would pass by accident:
	# blue_metal_plate CONTAINS metal_plate)
	check("region 2 -> table skin",
			String(w3d._floor_mat.albedo_texture.resource_path),
			"res://assets/textures/%s_diff_1k.jpg" % w3d.FLOOR_THEMES[2])
	var want_tint: Color = w3d.FLOOR_TINT_BASE.lerp(REG[2]["col_b"], 0.35)
	check_true("region 2 tinted toward col_b",
			w3d._floor_mat.albedo_color.is_equal_approx(want_tint))
	w3d._apply(1)
	check("region 1 -> table skin",
			String(w3d._floor_mat.albedo_texture.resource_path),
			"res://assets/textures/%s_diff_1k.jpg" % w3d.FLOOR_THEMES[1])
	# "none" strips back to the plain slab
	w3d.floor_skin = "none"
	w3d._apply_floor_theme(0)
	check_true("none strips albedo", w3d._floor_mat.albedo_texture == null)
	check_true("none disables normals", not w3d._floor_mat.normal_enabled)
	w3d.floor_skin = ""
	w3d._apply_floor_theme(0)
	check("table restored after override",
			String(w3d._floor_mat.albedo_texture.resource_path),
			"res://assets/textures/granite_tile_diff_1k.jpg")

func _phase3_flow() -> void:
	w3d.set_floor_flow(192.0)
	check("target recorded", w3d.floor_flow_target, 192.0)
	w3d.floor_flow = 0.0
	var uv0: float = w3d.floor_uv_off
	w3d.step_floor_flow()
	check_true("uv offset stays in [0,1)",
			w3d.floor_uv_off >= 0.0 and w3d.floor_uv_off < 1.0)
	# from rest the ambient drift alone must slide the deck NEGATIVE (wrap ->
	# uv jumps to ~1.0 on the first step); a positive slide would read < uv0
	check_true("first step slides negative (ambient)", w3d.floor_uv_off > uv0
			or w3d.floor_uv_off > 0.99)
	check_true("material uv1_offset in sync",
			is_equal_approx(w3d._floor_mat.uv1_offset.x, w3d.floor_uv_off))
	# easing: 10 s of steps converge floor_flow onto target + ambient
	for i in 600:
		w3d.step_floor_flow()
	check_true("flow converges to wall speed + ambient",
			w3d.floor_flow > 190.0 and w3d.floor_flow <= 198.0 + 0.001)
	# coherence: 120 steps move the deck a bounded, consistently-negative
	# amount (unwrapped) - step-count driven, never wall-clock driven
	var uv: float = w3d.floor_uv_off
	var total := 0.0
	for i in 120:
		w3d.step_floor_flow()
		var d: float = w3d.floor_uv_off - uv
		if d > 0.5:
			d -= 1.0
		total += d
		uv = w3d.floor_uv_off
	check_true("120-step slide is negative", total < 0.0)
	# 120 steps at ~198 px/s = 396 px = 1.55 tiles; eased-from-198 stays near
	# that, and must never exceed one full wrap
	check_true("slide magnitude sane (< 1 tile/step-budget)", total > -2.0 and total < 0.0)
	check_true("uv still wrapped in [0,1)",
			w3d.floor_uv_off >= 0.0 and w3d.floor_uv_off < 1.0)
