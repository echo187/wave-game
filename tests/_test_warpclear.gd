extends SceneTree
# Warp-clear test (2026-12-14, user playtest: "enemies persist into the new
# level"). The spawners used to run during the wormhole blackout (both bosses
# are null the instant the ceremony fires), so ships streamed in and walked
# into the new level. Now: ceremony freezes set-piece + director + drip,
# nothing may spawn while warp_t > 0, the field is swept again as the blackout
# lifts, and spawning resumes afterwards with a fresh breather.

var main
var fails := 0
var f := 0
var leaks := 0
var warped := false

func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%-46s %s" % [name, "OK" if ok else "FAIL"])

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_tutorial = false  # sim suite: TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 8:
		main.start_game()
		main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
		main.tut_queue.clear()
		main.state = "game"
		main.level = 3
		for i in range(3):
			var e = load("res://triangle_chaser.gd").new()
			main.add_world(e)
			main.enemies.append(e)
			e.position = Vector2(500.0 + i * 70.0, 250.0)
		# prime BOTH leak paths: ambient drip fires every step, and the
		# director opens a scripted set-piece on its very next step
		main.spawn_timer = 9999
		main.director_cd = 0
		return
	if f == 12:
		main._wave_ceremony("lattice_beam", Vector2(800.0, 300.0))
		_check("ceremony: field swept", main.enemies.size() == 0)
		_check("ceremony: director disarmed", main.setpiece == "" and main.director_cd == 600)
		return
	if main.warp_t > 0.0:
		# the whole blackout: NOT ONE new ship may appear
		if main.enemies.size() > 0:
			leaks += 1
		return
	if not warped:
		warped = true
		_check("warp: zero leaks during blackout", leaks == 0)
		_check("warp: field clean at lift", main.enemies.size() == 0)
		_check("warp: breather intact", main.director_cd > 590)
		return
	# a few steps after the lift: the drip must resume (spawn_timer ran hot)
	if f > 40 and warped:
		_check("post-warp: spawning resumes", main.enemies.size() > 0)
		print("FAILURES: %d" % fails)
		quit(1 if fails > 0 else 0)
	if f > 600:
		print("TIMEOUT")
		quit(1)
