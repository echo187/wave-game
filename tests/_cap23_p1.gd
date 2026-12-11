extends SceneTree
# P1 capture: verify the true-3-D floor arena (slab + grid + rim + proxies)
# renders under the fixed angled camera, and mouse-ray aiming hits the floor.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap23_p1.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 30:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
		print("P1 mode_3d=", main.world3d != null and main.world3d.mode_3d,
				" bt_quad.visible=", main.bt_quad.visible if main.bt_quad != null else "n/a")
	if f == 40:
		# a few enemies at known arena spots to check floor placement depth
		for i in 3:
			var e = main._spawn_of("chaser", Vector2(500.0 + i * 120.0, 200.0 + i * 100.0))
			if e != null:
				main.place_at(e, Vector2(500.0 + i * 120.0, 200.0 + i * 100.0))
		# particles + rings on the floor
		var c: Vector2 = main.player.position
		main.spawn_sparks(c + Vector2(80.0, -30.0), Color(1.0, 0.5, 0.3), 10)
		main.spawn_ring(c + Vector2(0.0, 60.0), Color(0.5, 0.8, 1.0), 8.0)
	if f == 46:
		# aim probe: mouse over a known window point should map near the floor spot
		var ws := DisplayServer.window_get_size()
		var center_screen := Vector2(ws) * 0.5
		var aw: Vector2 = main._mouse_to_world(center_screen)
		print("P1 aim probe: center-screen -> arena ", aw)
		root.get_viewport().get_texture().get_image().save_png("res://_cap23_p1_floor.png")
		print("SNAP p1_floor")
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f == 47:
		quit()
