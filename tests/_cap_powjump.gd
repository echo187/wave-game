extends SceneTree
# CAP: THRUSTER JUMP + POW! (2026-12-14). Windowed run:
#   CAP_SHOT=jump C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_powjump.gd
#   CAP_SHOT=pow  ... same with CAP_SHOT=pow
# jump: mid-hop frame (apex lift + thruster sparks + takeoff ring)
# pow:  burst frame (comic glyph, shockwave rings, vaporised bullets, darts hit)

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	var shot := OS.get_environment("CAP_SHOT")
	if shot == "":
		shot = "pow"
	if f == 25:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 30:
		if shot == "pow":
			var at: Vector2 = main.player.position + Vector2(0.0, -140.0)
			# a couple of darts + bullets around the blast so the clear reads
			for k in 3:
				var d = load("res://octa_dart.gd").new()
				d.setup(1)
				d.position = at + Vector2.from_angle(k * 2.1) * 220.0
				main.add_world(d)
				main.enemies.append(d)
			for k in 6:
				var eb = load("res://enemy_bullet.gd").new()
				eb.position = at + Vector2.from_angle(k * 1.05 + 0.4) * 170.0
				main.add_world(eb)
				main.enemy_bullets.append(eb)
			main._pow_burst(at, 2)
		else:
			# replicate the input trigger's FX (the capture has no key events)
			if main.player.try_jump():
				var dir := Vector2.from_angle(main.player.facing)
				main.spawn_sparks_dir(main.player.position - dir * 16.0, Color(0.5, 0.9, 1.0), 8, -dir)
				main.spawn_ring(main.player.position, Color(0.55, 0.9, 1.0), 10.0)
	# hop A/B: grounded at f30, apex at f43 — compare the ship's screen height
	if shot == "jump" and f == 30:
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/cap_hop_a_grounded.png")
		print("SNAP cap_hop_a_grounded")
	if (shot == "pow" and f == 38) or (shot == "jump" and f == 43):
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("res://tests/out/cap_powjump_%s.png" % shot)
		if shot == "jump":
			img.save_png("res://tests/out/cap_hop_b_apex.png")
		print("SNAP cap_powjump_", shot)
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f == 48:
		quit()
