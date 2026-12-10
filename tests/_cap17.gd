extends SceneTree
# G4 verification: ref-art HUD pass — title emblem + bracketed gameplay HUD.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap17.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 20:
		root.get_viewport().get_texture().get_image().save_png("res://_g4_title.png")
		print("SNAP _g4_title.png")
	if f == 30:
		main.start_game()
		main.level = 42
		main.score = 1482900
		main.run_essence = 42
		main.combo = 23
		main.combo_timer = main.COMBO_WINDOW * 0.8
		main.hud.high_score = 2500000
		main.player.weapon_level = 3
		main.player.position = Game.CENTER
		main.player.shield_hp = 2
		main.player.shield_recharge = main.player.shield_recharge_max * 0.4
		main.player.stamina = 62.0
		main.player.chrono = main.player.chrono_max * 0.7
		for k in 6:
			main.spawn_enemy()
			main.enemies[main.enemies.size() - 1].position = Game.CENTER + Vector2(randf_range(-500, 500), randf_range(-300, 300))
	if f == 60:
		root.get_viewport().get_texture().get_image().save_png("res://_g4_hud.png")
		print("SNAP _g4_hud.png")
		if main.boss != null and is_instance_valid(main.boss):
			main.boss.queue_free()
			main.boss = null
	if f >= 130:
		quit()
