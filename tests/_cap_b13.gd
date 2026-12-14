extends SceneTree
# B13 capture: the run track in two states - mid-cycle with a charging boss
# bar, and late-run with the pulsing ASCEND READY cap.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_b13.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/_cap_b13_" + name + ".png")
	print("saved _cap_b13_", name, ".png")

func _on_frame():
	f += 1
	if f == 3:
		main.start_game()
		main.set_process(false)
		await process_frame
	if f == 6:
		main.player.invincible = 100000
		main.director_cd = 1000000
		main.level = 13            # cycle pos 13, region 7 (BUTTERFLY STRAIT)
		main.score = 1600
		main.next_boss_from = 1100
		main.next_boss_score = 2500  # charge ~55%
		main.sync_region(true)
		for _i in 4:
			main.step_game()
		await _capture("midrun")
	if f == 10:
		main.level = 22            # ascendable: can_ascend(22) with ng_plus 0
		for _i in 4:
			main.step_game()
		await _capture("ascend")
		quit(0)
