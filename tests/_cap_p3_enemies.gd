extends SceneTree
# P3 capture: enemy mesh treatments — striker dive arc (aerial lift while
# entering), mine proximity pulse (player closing in), bulwark shield rings
# (orbit rig + hit flare).
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_p3_enemies.gd

var main
var f := 0
var striker
var mine
var bulwark

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://_cap_p3_" + name + ".png")
	print("saved _cap_p3_", name, ".png")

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
		# striker mid-dive: midpoint of its natural spawn(1350) -> hold(1110) arc
		main._spawn_of("striker", Vector2(1230.0, 200.0))
		striker = main.enemies[main.enemies.size() - 1]
		# mine with the player inside its proximity ring
		main._spawn_of("mine", Vector2(500.0, 320.0))
		mine = main.enemies[main.enemies.size() - 1]
		main.player.position = Vector2(640.0, 330.0)
		# bulwark tank for the shield rings
		main._spawn_of("bulwark", Vector2(880.0, 430.0))
		bulwark = main.enemies[main.enemies.size() - 1]
		await process_frame
		print("P3 striker state=", striker.state, " lift=", striker.entity_visual().get("lift"),
				" spawn_x=", striker.spawn_x, " hold_x=", striker.hold_x)
		print("P3 mine dist=", main.player.position.distance_to(mine.position))
	if f == 10:
		for _i in 6:
			main.step_game()
		main.world3d._sync_entity_proj()
		await _capture("dive")
	if f == 16:
		for _i in 6:
			main.step_game()
		main.world3d._sync_entity_proj()
		print("P3 striker lift now=", striker.entity_visual().get("lift"),
				" mine dist=", main.player.position.distance_to(mine.position))
		await _capture("pulse")
	if f == 20:
		# force the shield-ring hit flare + capture
		bulwark.hit_flash = 1.0
		main.world3d._sync_entity_proj()
		await _capture("ring")
	if f == 22:
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
		quit()
