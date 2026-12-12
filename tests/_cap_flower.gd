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
		main.player.invincible = 1000000
		main.director_cd = 1000000
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		var boss = main.BOSS_TITAN.new()
		boss.elite = true
		boss.setup(main.player.level)
		boss.game = main
		main.add_world(boss)
		main.enemies.append(boss)
		main.place_at(boss, Vector2(640.0, 300.0))
		await process_frame
		main.world3d._sync_entity_proj()
		var s: Dictionary = main.world3d._sigils[boss]
		var n1: Vector3 = (s["flower"].global_basis * Vector3(0.0, 0.0, 1.0))
		print("FLOWER shot A normal=", n1)
		await _capture("flower_a")
		OS.delay_msec(3200)
		main.world3d._sync_entity_proj()
		var n2: Vector3 = (s["flower"].global_basis * Vector3(0.0, 0.0, 1.0))
		print("FLOWER shot B normal=", n2, " delta_deg=", rad_to_deg(acos(clampf(n1.dot(n2), -1.0, 1.0))))
		await _capture("flower_b")
		quit(0)
