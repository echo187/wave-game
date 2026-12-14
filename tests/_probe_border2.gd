extends SceneTree
var main
var f := 0
var bnodes: Array = []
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
	if f == 60:
		var w = main.world3d
		# force full flare on all four edges + bright idle for diagnosis
		for i in 4: w._border_flare[i] = 1.0
		w._border_flare[2] = 3.0
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_probe_on.png")
	if f == 62:
		bnodes.clear()
		for c in main.world3d.get_node("P1Floor").get_children():
			if c is MeshInstance3D and abs(c.position.z - 3.0) < 0.01:
				c.hide(); bnodes.append(c)
	if f == 66:
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_probe_off.png")
		print("hidden=", bnodes.size())
		for mp in [main.music_player, main.music_player_b, main.music_boss_a, main.music_boss_b]:
			if mp != null: mp.stop()
	if f == 68:
		quit()
