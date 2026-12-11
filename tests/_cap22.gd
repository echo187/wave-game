extends SceneTree
# G4a capture: verify the 3-D particle pools render dots/trails/sparks/rings.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap22.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 30:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 40:
		var c: Vector2 = main.player.position
		# dot field (long-lived)
		for i in 14:
			main.spawn_particle(c + Vector2(-140.0 + i * 22.0, -80.0),
				Color(1.0, 0.75, 0.25))
		# trail puff
		for i in 10:
			main.spawn_trail(c + Vector2(-120.0 + i * 12.0, 0.0),
				Color(0.3, 0.9, 1.0), 2.2, 200)
		# sparks burst
		main.spawn_sparks(c + Vector2(60.0, -40.0), Color(1.0, 0.4, 0.3), 10)
		# shockwave rings
		main.spawn_ring(c + Vector2(150.0, 20.0), Color(0.8, 0.5, 1.0), 10.0)
		main.spawn_ring(c + Vector2(-40.0, 60.0), Color(0.4, 1.0, 0.6), 6.0)
	if f == 46:
		root.get_viewport().get_texture().get_image().save_png("res://_cap22_particles.png")
		print("SNAP particles")
		for mp in [main.music_player, main.music_player_b,
			main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f == 47:
		quit()
