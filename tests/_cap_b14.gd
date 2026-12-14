extends SceneTree
# B14 capture: the two new enemy families side by side - halo (torus, hole
# reads at a glance) in both tumble phases, stella soft vs spiked.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_b14.gd

var main
var f := 0
var halo
var stella

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/_cap_b14_" + name + ".png")
	print("saved _cap_b14_", name, ".png")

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
		main._spawn_of("halo", Vector2(400.0, 340.0))
		halo = main.enemies[main.enemies.size() - 1]
		main._spawn_of("stella", Vector2(880.0, 340.0))
		stella = main.enemies[main.enemies.size() - 1]
		stella.spike_clock = 200.0   # soft first
		main.player.position = Vector2(640.0, 560.0)
		await process_frame
	if f == 10:
		for _i in 6:
			main.step_game()
		main.world3d._sync_entity_proj()
		await _capture("soft")
	if f == 16:
		stella.spike_clock = 10.0    # lock the thorns
		for _i in 6:
			main.step_game()
		main.world3d._sync_entity_proj()
		await _capture("spiked")
	if f == 20:
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
		quit()
