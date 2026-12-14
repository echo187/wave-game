extends SceneTree
# Entity hull-detail capture (2026-12-14): mixed enemy line-up under the new
# surface skin. A/B: run once default, once with ENT_SKIN=none for the flat
# baseline. Windowed run:
#   C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_tex1.gd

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
	img.save_png("res://tests/out/_cap_tex1_" + name + ".png")
	print("saved _cap_tex1_", name, ".png")

func _on_frame():
	f += 1
	if f == 3:
		main.start_game()
		main.set_process(false)
		await process_frame
	if f == 6:
		main.player.invincible = 100000
		main.director_cd = 1000000
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		# close-range line-up: near band (y 560-700) so hull detail is judgeable
		main._spawn_of("chaser", Vector2(240.0, 680.0))
		main._spawn_of("spinner", Vector2(440.0, 650.0))
		main._spawn_of("halo", Vector2(860.0, 650.0))
		main._spawn_of("stella", Vector2(1060.0, 680.0))
		var st = main.enemies[main.enemies.size() - 1]
		st.spike_clock = 200.0   # soft phase for the read
		main._spawn_of("bulwark", Vector2(640.0, 560.0))
		main.player.position = Vector2(640.0, 700.0)
		await process_frame
	if f == 10:
		for _i in 18:
			main.step_game()
		main.world3d._sync_entity_proj()
		var tag := OS.get_environment("CAP_TAG")
		await _capture(tag if tag != "" else "skin")
	if f == 14:
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
		quit()
