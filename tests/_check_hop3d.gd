extends SceneTree
# CHECK (2026-12-14): the thruster hop must actually LIFT the 3-D ship proxy.
# Regression guard for the mode_3d "off"-dropped bug: measures the ship's
# MeshInstance3D Y while grounded vs. at the hop apex.
#   C:\tools\Godot_v4.7.2-stable_win64_console.exe --path . --headless -s tests/_check_hop3d.gd

var main
var f := 0
var y_ground := -999.0
var y_apex := -999.0
var rig_gap := -999.0   # |shield rig y - ship y| sampled at apex
var fails := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _ship_mi():
	if main.world3d == null:
		return null
	return main.world3d._ents.get(main.player)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
	if f == 50:
		var mi = _ship_mi()
		if mi == null:
			print("**FAIL** ship proxy never registered in world3d")
			fails += 1
		else:
			y_ground = mi.global_position.y
			main.player.try_jump()
	if main.player != null and main.player.airborne():
		var mi2 = _ship_mi()
		if mi2 != null:
			if mi2.global_position.y > y_apex:
				y_apex = mi2.global_position.y
				# sample the shield rig at the SAME apex frame (2026-12-14
				# bugfix: rigs used to stay on the floor mid-hop)
				var sd = main.world3d._shields.get(main.player)
				if sd != null:
					rig_gap = absf(sd["root"].global_position.y - mi2.global_position.y)
	if f == 140:
		var expect_lift := float(main.player.HOP_PX) * float(main.world3d.FLOOR_S)
		var lift := y_apex - y_ground
		var wall_h: float = float(main.world3d.WALL_H)
		print("mode_3d=", main.world3d.mode_3d,
				"  y_ground=", snappedf(y_ground, 0.001),
				"  y_apex=", snappedf(y_apex, 0.001),
				"  lift=", snappedf(lift, 0.001), " (expect ~", expect_lift, ")",
				"  wall_h=", wall_h, "  rig_gap@apex=", snappedf(rig_gap, 0.001))
		if not main.world3d.mode_3d:
			print("**FAIL** expected mode_3d on")
			fails += 1
		elif y_ground < -900.0 or y_apex < -900.0:
			print("**FAIL** could not measure ship proxy Y")
			fails += 1
		elif lift < expect_lift * 0.7:
			print("**FAIL** ship did not lift (off dropped again?)")
			fails += 1
		elif y_apex < wall_h + 0.10:
			print("**FAIL** hop does not clear the wall top")
			fails += 1
		elif rig_gap < 0.0 or rig_gap > 0.02:
			print("**FAIL** shield rig does not ride the hop (gap=", rig_gap, ")")
			fails += 1
		else:
			print("hop lift + wall clearance + rig tracking OK")
		print("CHECK DONE fails=", fails)
		quit(1 if fails > 0 else 0)
