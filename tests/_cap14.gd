extends SceneTree
# G3.4 verification: field (bloom/tilt baseline) -> enemy-kill light ->
# pause defocus -> boss-death light + DoF pulse. Run:
#   timeout 180 "C:/tools/Godot_v4.7.2-stable_win64.exe" --path . -s tests/_cap14.gd > _cap14.log 2>&1
var main
var f := 0

func _initialize():
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _snap(name: String):
	root.get_viewport().get_texture().get_image().save_png("res://" + name)
	print("SNAP ", name)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
	if f == 40:
		# a small field for context + a victim for the kill-light test
		var spots := {
			"dart": Vector2(Game.WIDTH * 0.55, Game.HEIGHT * 0.45),
			"spinner": Vector2(Game.WIDTH * 0.68, Game.HEIGHT * 0.55),
			"chaser": Vector2(main.player.position.x + 150, main.player.position.y),
		}
		for kind in spots:
			main._spawn_of(kind)
			main.enemies.back().position = spots[kind]
		for i in range(5):
			main.spawn_shard(Vector2(Game.WIDTH * 0.6 + i * 30, Game.HEIGHT * 0.35), 3)
	if f == 48:
		_snap("_g34_field.png")
	if f == 55:
		# dense bullet cluster ON the first enemy: guaranteed hit next step ->
		# real death path (boom block) -> flash_light hook fires
		var e = main.enemies[0]
		for dy in range(-24, 25, 8):
			main.add_bullet(e.position + Vector2(0, dy), 0.0, "normal")
	if f == 57:
		_snap("_g34_light.png")
	if f == 70:
		main.state = "paused"
	if f == 90:
		_snap("_g34_pause.png")
	if f == 95:
		main.state = "game"
	if f == 100:
		main.score = 9999   # Solstice trigger on the next step
	if f == 105:
		print("boss@105: ", main.boss, " active=", main.boss.active if main.boss else "-")
	if f == 120:
		if main.boss != null and is_instance_valid(main.boss):
			main.boss.position = Vector2(Game.WIDTH * 0.62, Game.HEIGHT * 0.5)
			main.boss.active = false   # run the real death path in main
	if f == 123:
		_snap("_g34_bossdeath.png")
	if f == 150:
		_snap("_g34_bossdeath2.png")
		quit()
