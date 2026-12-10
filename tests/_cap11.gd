extends SceneTree
# 6b-6e verification capture: menu swirl pair, play drift pair, powerup solids
# (6e), boss orbit rings (6d), boss music A/B phase crossfade (6c).
# Run: timeout 60 "C:/tools/Godot_v4.7.2-stable_win64.exe" --path . -s tests/_cap11.gd

var main
var f := 0

func _initialize():
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 30:
		root.get_viewport().get_texture().get_image().save_png("res://_6b_menu1.png")
		print("SNAP _6b_menu1.png")
	if f == 150:
		# 2s later: nebula swirl + star drift should differ from menu1
		root.get_viewport().get_texture().get_image().save_png("res://_6b_menu2.png")
		print("SNAP _6b_menu2.png")
	if f == 160:
		main.start_game()
	if f == 175:
		main._spawn_drop("speed", main.player.position + Vector2(150, -40))
		main._spawn_drop("shield", main.player.position + Vector2(-160, 60))
		main._spawn_drop("weapon", main.player.position + Vector2(40, 140))
	if f == 260:
		root.get_viewport().get_texture().get_image().save_png("res://_6e_powerups.png")
		print("SNAP _6e_powerups.png")
	if f == 280:
		main.score = 9999   # force the boss trigger
	if f == 380:
		# boss approaching: backdrop dim + pull-in (6b) should be visible
		root.get_viewport().get_texture().get_image().save_png("res://_6b_approach.png")
		print("SNAP _6b_approach.png")
	if f == 420 and main.boss != null:
		main.boss.position = Game.CENTER + Vector2(120, 0)
		main.boss.state = "fight"
	if f == 520 and main.boss != null and main.boss.active:
		root.get_viewport().get_texture().get_image().save_png("res://_6d_boss1.png")
		print("SNAP _6d_boss1.png")
		print("MUSIC idx=", main.boss_music_idx, " slot=", main.music_boss_active,
			" a.playing=", main.music_boss_a.playing, " a.vol=", snappedf(main.music_boss_a.volume_db, 0.1))
	if f == 560:
		main.boss_phase_music(2)   # phase-2 crossfade a->b (6c)
	if f == 640:
		root.get_viewport().get_texture().get_image().save_png("res://_6d_boss2.png")
		print("SNAP _6d_boss2.png")
		print("MUSIC2 slot=", main.music_boss_active,
			" b.playing=", main.music_boss_b.playing, " b.vol=", snappedf(main.music_boss_b.volume_db, 0.1),
			" a.vol=", snappedf(main.music_boss_a.volume_db, 0.1))
		quit()
