extends SceneTree
# Cap32 (2026-12-13): hybrid play-bounds wall - faint static trapezoid line +
# flare on bump. 1) park ship pushing into the TOP-LEFT corner, shoot while the
# flare is hot; 2) settle at centre, shoot the idle line.
# Run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap32_wall.gd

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
		# push into the top-left corner (left slant + top edge)
		main.player.position = Vector2(-900.0, 0.0)
		main.player.vel = Vector2(-40.0, -30.0)
	if f == 52:
		print("CAP32 corner pos=", main.player.position,
				" flare=", main.world3d._border_flare)
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_cap32_flare_tl.png")
		print("SNAP cap32_flare_tl")
	if f % 40 == 0 and f >= 60:
		print("CAP32 probe f=%d flare=%s pos=%s" % [f, main.world3d._border_flare, main.player.position])
	if f == 200:
		main.player.position = Vector2(640.0, 400.0)
		main.player.vel = Vector2.ZERO
	if f == 212:
		print("CAP32 idle flare=", main.world3d._border_flare)
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/_cap32_idle.png")
		print("SNAP cap32_idle")
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	if f == 213:
		quit()
