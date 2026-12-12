extends SceneTree
# P4 nose check: ship facing arena-right (facing=0) must show apex on
# screen RIGHT of the hull. Windowed: --path . -s tests/_cap_p4_nose.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 3:
		main.start_game()
		main.set_process(false)
		await process_frame
	if f == 6:
		main.player.invincible = 1000000
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		main.player.position = Vector2(640.0, 360.0)
		main.player.vel = Vector2.ZERO
		main.player.facing = 0.0
		await process_frame
	if f == 10:
		main.world3d._sync_entity_proj()
		var w3 = main.world3d
		var apex_w: Vector3 = (main.player.entity_visual().basis * Vector3.UP)
		var hull_s: Vector2 = w3.cam.unproject_position(
				w3.arena_to_world(main.player.position))
		var tip_s: Vector2 = w3.cam.unproject_position(
				w3.arena_to_world(main.player.position) + apex_w * 0.5)
		print("P4nose hull_screen_x=", snappedf(hull_s.x, 0.1),
				" apex_screen_x=", snappedf(tip_s.x, 0.1),
				" => nose_points_screen_right: ", tip_s.x > hull_s.x)
		await process_frame
		var img = root.get_viewport().get_texture().get_image()
		img.save_png("res://_cap_p4_nose.png")
		print("saved _cap_p4_nose.png")
		quit(0)
