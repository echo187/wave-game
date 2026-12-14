extends SceneTree
# N3 (living skies) verification:
#   1. sky build: dome instance + star rig + twinkle records + 4 aurora
#      curtains + pulsar beacon (both families start hidden)
#   2. families: _apply(0) shows aurora tinted col_b, _apply(1) shows the
#      pulsar tinted col_a; SKY_FAMILY covers all 10 regions
#   3. animation: dome and star rig counter-rotate, dome brightness rides
#      the region pulse, twinkle re-phases stars, aurora alpha stays in its
#      0..0.4 band, pulsar core idles at alpha 0.25 between flashes
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . \
#      -s tests/_test_n3.gd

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
		_phase1_build()
	elif f == 6:
		_phase2_families()
	elif f >= 8:
		_phase3_animate()
		_cleanup()

func _phase1_build() -> void:
	w3d = main.world3d
	check_true("world3d node exists", w3d != null)
	# main may have built the sky already (attract mode) - respect the guard
	if w3d._p1_sky == null:
		w3d._build_p1_sky()
	check_true("sky built", w3d._p1_sky != null)
	check_true("dome instance recorded", w3d._p1_dome_mi != null)
	check_true("star rig recorded", w3d._p1_star_rig != null)
	check("twinkle records == STAR_N * palettes",
			w3d._tw_data.size(), w3d.STAR_N * w3d.STAR_PAL.size())
	check("aurora curtains built", w3d._auroras.size(), 4)
	check_true("pulsar parts built",
			w3d._pulsar.has("core") and w3d._pulsar.has("beam_mat"))
	# visibility is _apply()-driven (the build ends with _apply(region_idx)),
	# so the hidden/shown contract is verified per region in phase 2

func _phase2_families() -> void:
	check("SKY_FAMILY covers all 10 regions", w3d.SKY_FAMILY.size(), 10)
	w3d._apply(0)
	var aur_on := true
	for a in w3d._auroras:
		aur_on = aur_on and a.mi.visible
	check_true("region 0 = aurora shown", aur_on)
	var cb0: Color = REG[0]["col_b"]
	check_true("region 0 aurora tinted col_b",
			w3d._auroras[0].mat.albedo_color.is_equal_approx(
				Color(cb0.r, cb0.g, cb0.b, 1.0)))
	check_true("region 0 pulsar hidden", not w3d._pulsar.core.visible)
	w3d._apply(1)
	check_true("region 1 = pulsar shown", w3d._pulsar.core.visible)
	var aur_off := true
	for a in w3d._auroras:
		aur_off = aur_off and not a.mi.visible
	check_true("region 1 aurora hidden", aur_off)
	var ca1: Color = REG[1]["col_a"]
	check_true("region 1 beam tinted col_a",
			w3d._pulsar.beam_mat.albedo_color.is_equal_approx(
				Color(ca1.r, ca1.g, ca1.b, 1.0)))
	w3d._apply(0)

func _phase3_animate() -> void:
	w3d.mode_3d = true   # _animate_sky is gated on mode_3d; restored never
	var q0: Quaternion = w3d._p1_dome_mi.quaternion
	var r0: Quaternion = w3d._p1_star_rig.quaternion
	w3d.pulse = 2.0   # dome flare rides the region pulse; decays 1.8/s in _process
	for i in 30:
		w3d._process(1.0 / 60.0)
	check_true("dome drifted", not w3d._p1_dome_mi.quaternion.is_equal_approx(q0))
	check_true("star rig drifted", not w3d._p1_star_rig.quaternion.is_equal_approx(r0))
	check_true("counter-rotation (dome +y vs rig -y)",
			w3d._p1_dome_mi.rotation.y > 0.0 and w3d._p1_star_rig.rotation.y < 0.0)
	check_true("dome flares with pulse",
			w3d._p1_dome_mat.albedo_color.r > 1.05 * 1.15)
	w3d.pulse = 0.0
	var tw := false
	for k in 40:
		var sd: Dictionary = w3d._tw_data[k * 17 % w3d._tw_data.size()]
		var cur: Transform3D = sd.mmi.multimesh.get_instance_transform(sd.i)
		if not cur.basis.get_scale().is_equal_approx(Vector3.ONE * sd.s):
			tw = true
			break
	check_true("twinkle re-phased stars", tw)
	var aur_ok := true
	for a in w3d._auroras:
		var al: float = a.mat.albedo_color.a
		if al <= 0.0 or al > 0.4:
			aur_ok = false
	check_true("aurora alpha in 0..0.4 band", aur_ok)
	w3d._apply(1)
	w3d._process(1.0 / 60.0)
	check_true("pulsar core idles at 0.25 between flashes",
			is_equal_approx((w3d._pulsar.cmat as StandardMaterial3D).albedo_color.a, 0.25))
	print("")
	print("FAILS: %d" % fails)
