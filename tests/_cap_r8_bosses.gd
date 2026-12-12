extends SceneTree
# R8 capture: floor-cam verification for the five R8 bosses (hydra, titan,
# prism, choir, monolith) - P4 only ever eyeballed the Titan. Spawns each
# boss full-size at the far end of the floor, steps the sim so the sigil rig
# and world3d proxy settle, and saves one PNG per boss. Prints proxy px +
# radius per boss (sub-pixel rule: >=80px) so a bad mesh size is greppable.
# Windowed run: C:/tools/Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_cap_r8_bosses.gd

var main
var f := 0
var started := false

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://_cap_r8_" + name + ".png")
	print("saved _cap_r8_", name, ".png")

func _on_frame():
	f += 1
	if f == 3 and not started:
		started = true
		await _run_bosses()

func _run_bosses() -> void:
	main.start_game()
	main.set_process(false)
	await process_frame
	main.player.invincible = 100000
	main.director_cd = 1000000
	var bosses := [
		["hydra", main.BOSS_HYDRA],
		["titan", main.BOSS_TITAN],
		["prism", main.BOSS_PRISM],
		["choir", main.BOSS_CHOIR],
		["monolith", main.BOSS_MONOLITH],
	]
	for b in bosses:
		var nm: String = b[0]
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		await process_frame  # let the frees + world3d unregister settle
		var boss: Node2D = b[1].new()
		boss.elite = true   # skip phase banners / music swaps for the capture
		boss.setup(main.player.level)
		boss.game = main
		main.add_world(boss)
		main.enemies.append(boss)
		main.place_at(boss, Vector2(640.0, 170.0))
		main.player.position = Vector2(640.0, 430.0)
		for _i in 8:
			main.step_game()
		main.world3d._sync_entity_proj()
		var px = main.world3d._ent_kind[boss].get("px")
		print("R8 ", nm, " proxy_px=", snappedf(float(px), 0.1),
				" radius=", boss.radius, " hp=", boss.hp)
		await _capture(nm)
	for mp in [main.music_player, main.music_player_b,
			main.music_boss_a, main.music_boss_b]:
		if mp != null:
			mp.stop()
	quit()
