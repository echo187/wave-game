extends SceneTree
# P4 capture: boss floor presence + x-orientation fix verification.
# Spawns a FULL-SIZE Titan (radius 160 -> 192px proxy) plus a right-side
# chaser and a left-side striker, then checks via camera unprojection that
# arena +x now lands on screen RIGHT (the A/D flip fix).
# Windowed run: C:/tools/Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_cap_p4_boss.gd

var main
var f := 0
var boss
var chaser

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://_cap_p4_" + name + ".png")
	print("saved _cap_p4_", name, ".png")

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
		# full-size titan at the far end of the floor
		boss = main.BOSS_TITAN.new()
		boss.elite = true   # skip phase banners / music swaps for the capture
		boss.setup(main.player.level)
		boss.game = main
		main.add_world(boss)
		main.enemies.append(boss)
		main.place_at(boss, Vector2(640.0, 160.0))
		# orientation probes: right-half chaser, left-half striker
		main._spawn_of("chaser", Vector2(1180.0, 300.0))
		chaser = main.enemies[main.enemies.size() - 1]
		main._spawn_of("striker", Vector2(140.0, 300.0))
		main.player.position = Vector2(640.0, 420.0)
		await process_frame
		# --- diagnostics: screen projection of arena landmarks ---
		var vp = main.get_viewport()
		var sx_right: float = main.world3d.cam.unproject_position(
				main.world3d.arena_to_world(Vector2(1180.0, 300.0))).x
		var sx_left: float = main.world3d.cam.unproject_position(
				main.world3d.arena_to_world(Vector2(140.0, 300.0))).x
		var mid: float = vp.size.x * 0.5
		print("P4 screen-x arena1180=", snappedf(sx_right, 0.1),
				" arena140=", snappedf(sx_left, 0.1), " mid=", mid,
				" => right-half-on-right: ", sx_right > mid and sx_left < mid)
		# round-trip: screen_to_arena(unproject(p)) ~= p
		var w: Vector3 = main.world3d.arena_to_world(Vector2(1180.0, 300.0))
		var s: Vector2 = main.world3d.cam.unproject_position(w)
		var back: Vector2 = main.world3d.screen_to_arena(s)
		print("P4 round-trip err=", (back - Vector2(1180.0, 300.0)).length())
		print("P4 boss proxy px=", main.world3d._ent_kind[boss].get("px"),
				" radius=", boss.radius)
	if f == 10:
		for _i in 8:
			main.step_game()
		main.world3d._sync_entity_proj()
		await _capture("boss")
	if f == 12:
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
		quit()
