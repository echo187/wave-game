extends SceneTree
# P24 capture: floor PBR skin + P1 sky dome/star shell. Windowed run:
#   FLOOR_SKIN=metal_plate C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap24_tex.gd
# FLOOR_SKIN: none | metal_plate | granite_tile (default metal_plate)

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 25:
		var skin := OS.get_environment("FLOOR_SKIN")
		if skin == "":
			skin = "metal_plate"
		main.world3d.floor_skin = skin
		print("P24 floor_skin=", skin, " mode_3d=", main.world3d.mode_3d)
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 46:
		root.get_viewport().get_texture().get_image().save_png("res://_cap24_%s.png" % OS.get_environment("FLOOR_SKIN" if OS.get_environment("FLOOR_SKIN") != "" else "metal_plate"))
		print("SNAP p24_tex")
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f == 47:
		quit()
