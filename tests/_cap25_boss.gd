extends SceneTree
# Boss hull capture: BOSS=<name>, SHOT=<frame> (default 200)
var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 25:
		var bname := OS.get_environment("BOSS")
		if bname == "":
			bname = "hydra"
		main.start_game()
		main.state = "game"
		main.tut_show = ""
		main.director_cd = 1000000
		main.player.invincible = 1000000
		var idx := ["boss","merkaba","aegis","hydra","titan","prism","choir","monolith"].find(bname)
		var b = main._make_boss(maxi(idx, 0))
		b.cycle_idx = maxi(idx, 0)
		b.game = main
		main.add_world(b)
		b.setup(3)
		b.hp = 1000000
		b.max_hp = 1000000
		main.boss = b
		# pin the boss near mid-screen so the crop is deterministic
		print("BOSS SPAWNED ", bname)
	if f == int(OS.get_environment("SHOT") if OS.get_environment("SHOT") != "" else "200"):
		var b = main.boss
		if b != null:
			print("BOSS POS ", b.position, " state=", b.get("state"))
		root.get_viewport().get_texture().get_image().save_png("res://_cap25_%s.png" % OS.get_environment("BOSS"))
		print("SNAP p25_boss")
		for mp in [main.music_player, main.music_player_b, main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f > 25 and f == int(OS.get_environment("SHOT") if OS.get_environment("SHOT") != "" else "200") + 1:
		quit()
