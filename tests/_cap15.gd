extends SceneTree
# G3.5 verification: arena rim + grid + gradient veil on a non-arena-ratio
# window (1600x900 -> side veils visible), field + Solstice boss snaps. Run:
#   timeout 240 "C:/tools/Godot_v4.7.2-stable_win64.exe" --path . -s tests/_cap15.gd > _cap15.log 2>&1
var main
var f := 0

func _initialize():
	# wider than the 16:9 arena -> side veils + rim visible on all edges
	DisplayServer.window_set_size(Vector2i(1600, 700))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _snap(n: String):
	root.get_viewport().get_texture().get_image().save_png("res://" + n)
	print("SNAP ", n)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
	if f == 30:
		# G3.6: park the cursor down-right of the ship so the aim fix is
		# verifiable in the snap: the nose must point down-right (~30 deg
		# below horizontal). main.mouse_aim + mouse_idle keep player.mouse_aim
		# engaged; mouse_screen is the inverse of main._mouse_to_world.
		var c: Vector2 = main.cam.position + main.cam.offset
		var ws: Vector2 = Vector2(DisplayServer.window_get_size())
		var tgt: Vector2 = main.player.position + Vector2(220.0, 130.0)
		main.mouse_screen = ws * 0.5 + (tgt - c).rotated(main.cam.rotation) * main.cam.zoom
		main.mouse_aim = true
		main.mouse_idle = 0.0
	if f == 40:
		var spots := {
			"dart": Vector2(Game.WIDTH * 0.50, Game.HEIGHT * 0.45),
			"spinner": Vector2(Game.WIDTH * 0.70, Game.HEIGHT * 0.60),
			"chaser": Vector2(Game.WIDTH * 0.30, Game.HEIGHT * 0.30),
		}
		for kind in spots:
			main._spawn_of(kind)
			main.enemies.back().position = spots[kind]
	if f == 48:
		_snap("_g35_rim.png")
	if f == 55:
		main.score = 9999   # Solstice trigger
	if f == 95:
		if main.boss != null and is_instance_valid(main.boss):
			main.boss.position = Vector2(Game.WIDTH * 0.60, Game.HEIGHT * 0.45)
			main.boss.state = "fight"
	if f == 100:
		_snap("_g35_boss.png")
	if f == 105:
		quit()
