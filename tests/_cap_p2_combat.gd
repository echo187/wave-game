extends SceneTree
# P2 capture: combat in 3-D - bullets in flight (altitude + glow trails) and
# impact frames (ballistic spark arcs, floor-flat shockwave rings).
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_p2_combat.gd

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
	img.save_png("res://_cap_p2_" + name + ".png")
	print("saved _cap_p2_", name, ".png")

func _on_frame():
	f += 1
	if f == 3:
		main.start_game()
		main.set_process(false)   # headless driver: advance by step_game() only
		await process_frame
	if f == 6:
		main.player.invincible = 100000
		main.director_cd = 1000000
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		main._spawn_of("chaser", Vector2(560.0, 300.0))
		main._spawn_of("chaser", Vector2(780.0, 270.0))
		main._spawn_of("chaser", Vector2(680.0, 430.0))
		main._spawn_of("bulwark", Vector2(920.0, 350.0))
		# volley from the player toward the cluster, slow enough to catch mid-air
		for i in 6:
			var b := Projectile.new()
			var tgt: Vector2 = main.enemies[i % main.enemies.size()].position
			var d: Vector2 = (tgt - main.player.position).normalized()
			b.position = main.player.position + d * 30.0
			b.vel = d * 13.0 + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
			b.type = "hyper"
			b.game = main
			b.life = 90
			main.add_world(b)
			main.bullets.append(b)
	elif f == 14:
		for _i in 10:
			main.step_game()
		main.world3d._sync_entity_proj()
		_capture("flight")
	elif f == 20:
		for _i in 10:
			main.step_game()
		_capture("impact")
	elif f == 22:
		for _i in 2:
			main.step_game()
		_capture("impact2")
	elif f == 24:
		for mp in [main.music_player, main.music_player_b, main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
		quit()
