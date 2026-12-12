extends SceneTree
# P6 headless verification: the three floor-cam juice channels respond to
# their hooks and decay back to rest.
# Run: C:/Tools/Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/_test_p6_juice.gd

var main
var f := 0
var fails := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("**PASS** ", label)
	else:
		fails += 1
		print("**FAIL** ", label)

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 2:
		main.start_game()
		main.set_process(false)  # stop _process: it rewrites dash_t from player.is_boosting every frame
		await process_frame
		await process_frame
		var w = main.world3d
		check(w != null and w.mode_3d, "world3d in floor mode")
		if w == null:
			quit(1); return

		# --- kick: hit-stop punches the cam, then decays ---
		var fov0: float = w.cam.fov
		main.add_hit_stop(8)
		check(w.kick > 0.0, "hit-stop raises kick")
		for _i in 120:   # ~2s of frames: decay at 4.0/s clears a 1.0 kick
			await process_frame
		check(w.kick <= 0.001, "kick decays back to rest")

		# --- rim heat: kills flare the rim, then cool ---
		var h0: float = w.rim_heat
		main.register_kill(10, Vector2(400, 300), Color.RED)
		check(w.rim_heat > h0, "kill raises rim heat")
		var small_h: float = w.rim_heat
		w.rim_heat = 0.0
		main.register_kill(1000, Vector2(400, 300), Color.RED)  # boss-scale payout
		check(w.rim_heat > small_h, "boss-scale kill flares rim harder")
		for _i in 180:   # cools at 1.1/s
			await process_frame
		check(w.rim_heat <= 0.001, "rim heat cools to rest")

		# --- dash: easing toward the sprint target ---
		# main's _process is stopped above, so the world3d channel is direct now
		w.set_dash(true)
		for _i in 60:    # ease at 6/s reaches ~1 within a second
			await process_frame
		check(w.dash_k > 0.9, "dash lean eases up while sprinting")
		w.set_dash(false)
		for _i in 60:
			await process_frame
		check(w.dash_k < 0.1, "dash lean eases back at rest")

		print("P6 juice failures: ", fails)
		quit(0 if fails == 0 else 1)
