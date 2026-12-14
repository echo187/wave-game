extends SceneTree
# Cap31 (2026-12-13 #3): verify the CUT deck (arena y 144..784 band, void above
# and below), the removed corner posts (no rim glow in 3-D), and the new
# trapezoid clamp traced from the user's red arrows: far corner settles at
# (640-1140, 180) = (-500, 180); near corner at (640+744, 750) = (1384, 750).
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap31_cut.gd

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
	if f == 40:
		# park past the far/left corner; clamp should settle it at (-500, 180)
		main.player.position = Vector2(-800.0, -300.0)
		main.player.vel = Vector2(-30.0, -20.0)
	if f == 50:
		print("CAP31 far-corner settled pos=", main.player.position)
	if f == 300:
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_cap31_farcorner.png")
		print("SNAP cap31_farcorner")
		main.player.position = Vector2(1600.0, 900.0)
		main.player.vel = Vector2(30.0, 20.0)
	if f == 310:
		print("CAP31 near-corner settled pos=", main.player.position)
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_cap31_nearcorner.png")
		print("SNAP cap31_nearcorner")
	if f == 320:
		main.player.position = Vector2(640.0, 400.0)
		main.player.vel = Vector2.ZERO
	if f == 330:
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_cap31_centre.png")
		print("SNAP cap31_centre")
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	if f == 331:
		quit()
