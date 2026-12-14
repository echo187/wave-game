extends SceneTree
# Cap30 (2026-12-13): verify the extended deck (far/near extensions + side
# wings) fills the screen and the ship trapezoid clamp lets the player fly
# into the wing. Shot A: player pushed past the left-wing/far clamp corner,
# read back where it settles. Shot B: default centre.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap30_wing.gd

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
		# park the ship far PAST the left-wing/far clamp corner; the fixed-step
		# clamp should settle it at the trapezoid corner (x=-460, y=-88)
		main.player.position = Vector2(-800.0, -300.0)
		main.player.vel = Vector2(-30.0, -20.0)
	if f == 42:
		print("CAP30 settled pos=", main.player.position)
		root.get_viewport().get_texture().get_image().save_png("res://_cap30_wing_left.png")
		print("SNAP cap30_wing_left")
		main.player.position = Vector2(640.0, 360.0)
		main.player.vel = Vector2.ZERO
	if f == 46:
		root.get_viewport().get_texture().get_image().save_png("res://_cap30_centre.png")
		print("SNAP cap30_centre")
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	if f == 47:
		quit()
