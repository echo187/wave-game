extends SceneTree
# N5 + N10 verification: singularity ship-death rig, "ship_death" sfx contract,
# and the shield hit-pulse / 3-D parry-window tell.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . -s tests/_test_n5_n10.gd
#
#   1. main.death_is_singular: odd regions collapse (true), even regions blast
#   2. sfx contract: Sfx.ship_death() builds a stream; main's player dict holds
#      "ship_death" (count now 20)
#   3. world3d: PARRY_WIN_3D mirrors player.PARRY_WINDOW; pw_heat() is 1 at the
#      raise edge, cools across the window, 0 once shut
#   4. _build_shield_rig returns TWO outline rings under "rings"
#   5. ship_collapse rig rides _collapses, retires after COLLAPSE_DUR and
#      fires `done` exactly once
#   6. player pulse: shield_absorb sets shield_pulse_t = 1.0; update() decays
#      it to 0 over ~12 fixed steps (SHIELD_PULSE_DECAY)

var fails := 0
var f := 0
var main
var w3d
var collapse_cell: Array = [false]
var wait_frames := 0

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
	process_frame.connect(_on_frame)

func _cleanup() -> void:
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 4:
		_phase1_main()
	elif f == 8:
		_phase2_w3d()
	elif f == 12:
		_phase3_launch()
	elif f >= 14:
		# poll: headless frame delta is small (~0.007 s), so 0.6 s of rig life
		# takes ~90+ frames — wait for retirement rather than a fixed count
		if (w3d._collapses as Array).is_empty():
			_phase4_verify()
			_cleanup()
		elif f > 400:
			# safety: the collapse rig never retired
			fails += 1
			print("TIMEOUT waiting for collapse retirement")
			_cleanup()

func _phase1_main() -> void:
	check("N5: region 1 collapses", main.death_is_singular(1), true)
	check("N5: region 2 blasts", main.death_is_singular(2), false)
	check("N5: region 3 collapses", main.death_is_singular(3), true)
	check("N5: region 0 blasts", main.death_is_singular(0), false)
	var stream = Sfx.ship_death()
	check_true("N5: Sfx.ship_death() builds a stream", stream != null)
	var sfxmap: Dictionary = main.get("sfx")
	check_true("N5: main sfx dict holds ship_death", sfxmap.has("ship_death"))
	check("N5: sfx player count now 24", sfxmap.size(), 24)  # 21 + #31 ui_hover/ui_click + #36 hole_infall (same pin bump as _test_sfxvar/_test_audio)

func _phase2_w3d() -> void:
	w3d = main.world3d
	check_true("world3d node exists", w3d != null)
	check("N10: PARRY_WIN_3D mirrors player", w3d.PARRY_WIN_3D, 12.0)
	var bare = load("res://player.gd").new()
	root.add_child(bare)
	check("N10: pw_heat shut (default age)", w3d.pw_heat(bare), 0.0)
	bare.parry_age = 0.0
	check("N10: pw_heat at raise edge", w3d.pw_heat(bare), 1.0)
	bare.parry_age = 6.0
	check("N10: pw_heat mid-window", w3d.pw_heat(bare), 0.5)
	var s: Dictionary = w3d._build_shield_rig()
	check_true("N10: rig dict has rings key", s.has("rings"))
	check("N10: two outline rings", (s.get("rings", []) as Array).size(), 2)
	if is_instance_valid(s["root"]):
		s["root"].free()
	bare.queue_free()

func _phase3_launch() -> void:
	w3d.ship_collapse(Vector2(480, 270), func(): collapse_cell[0] = true)
	check("N5: collapse rig queued", (w3d._collapses as Array).size(), 1)

func _phase4_verify() -> void:
	check_true("N5: collapse fired done", collapse_cell[0])
	check("N5: collapse rig retired", (w3d._collapses as Array).size(), 0)
	# --- player pulse: set on absorb, decayed by the fixed step ---
	var bare = load("res://player.gd").new()
	root.add_child(bare)
	bare.shield_hp = 1
	check("N10: absorb a pip", bare.shield_absorb(), true)
	check("N10: pulse spikes to 1.0", bare.shield_pulse_t, 1.0)
	for _i in 13:
		bare.update()
	check("N10: pulse decayed to 0", bare.shield_pulse_t, 0.0)
	bare.queue_free()
