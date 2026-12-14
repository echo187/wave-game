extends SceneTree
# CAP: SINGULARITY + TUTORIAL CARD + WORMHOLE (2026-12-14). Windowed run:
#   CAP_SHOT=tut  C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_fx.gd
#   CAP_SHOT=hole ... / CAP_SHOT=warp ...

var main
var f := 0
var darts: Array = []

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	var shot := OS.get_environment("CAP_SHOT")
	if shot == "":
		shot = "hole"
	if f == 8:
		root.get_node("Meta").tut_seen = {}   # let the card fire in headless
		main.start_game()
		if shot == "tut":
			main._tut("pu_hole")
			main.step_game()                  # pump the queue -> card on screen
		elif shot == "hole":
			main.spawn_blackhole(main.player.position + Vector2(220.0, -40.0))
			# runtime load(): a static OctaDart ref poisons -s compilation (autoload
			# ids don't resolve before autoloads exist — ROADMAP §4 rule 3)
			var dart_script := load("res://octa_dart.gd")
			for k in 6:
				var d = dart_script.new()
				d.game = main
				d.position = main.player.position + Vector2(float(160 + 60 * k), -140.0 + 55.0 * k)
				main.add_world(d)
				main.enemies.append(d)
				darts.append(d)
		elif shot.begins_with("warp"):
			main.level = 3
			var phase := shot.trim_prefix("warp")   # "", 1, 2, 3
			var prog: float = {"": 0.35, "1": 0.25, "2": 0.50, "3": 0.80}.get(phase, 0.35)
			# the live sim keeps stepping warp_t from frame 8 to the frame-60
			# capture (~0.4 s), so overshoot and let it drain into the target phase
			main.warp_t = minf(main.WARP_DUR, main.WARP_DUR * (1.0 - prog) + 0.4)
			main.show_toast("ENTERING THE WORMHOLE", Color(0.6, 0.85, 1.0), 2.4)
			if prog >= 0.42:  # banner fires in the blackout phase (sim not pumped headless)
				main.show_banner("WAVE 4", "ENEMIES GROW STRONGER", Color(0.4, 1.0, 1.0), 2.6, true)
	if f == 60:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("res://tests/out/cap_fx_%s.png" % shot)
		print("SNAP cap_fx_", shot)
		for mp in [main.music_player, main.music_player_b, main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f == 66:
		quit()
