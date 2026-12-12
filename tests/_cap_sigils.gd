extends SceneTree
# S9 capture: all 8 sigil weapon-tells side by side + the wave-clear ceremony.
# Windowed run: C:/Tools/Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_cap_sigils.gd
# Saves tests/out/sigil_rigs.png (lineup) and sigil_bloom*.png (ceremony).

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/" + name + ".png")
	print("saved tests/out/", name, ".png")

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
		# 8 bosses, 2 rows of 4, each with its own weapon motif
		var classes := [main.BOSS_SOLSTICE, main.BOSS_MERKABA, main.BOSS_AEGIS,
				main.BOSS_HYDRA, main.BOSS_TITAN, main.BOSS_PRISM,
				main.BOSS_CHOIR, main.BOSS_MONOLITH]
		var xs := [190.0, 490.0, 790.0, 1090.0]
		var ys := [210.0, 500.0]
		for i in 8:
			var b = classes[i].new()
			b.elite = true   # no banners / music swaps in the harness
			b.setup(5)
			b.game = main
			main.add_world(b)
			main.enemies.append(b)
			main.place_at(b, Vector2(xs[i % 4], ys[i / 4]))
			print("row %d col %d: %s (%s)" % [i / 4, i % 4, b.boss_name, b.weapon_id])
		main.player.position = Vector2(640.0, 355.0)
		await process_frame
	if f == 14:
		# let the tilt wobble/precession get to a mid pose, then shoot
		await _capture("sigil_rigs")
	if f == 16:
		main.world3d.sigil_bloom(Vector2(640.0, 355.0),
				Color(0.7, 0.3, 1.0), "nova_burst")
	if f == 34:
		await _capture("sigil_bloom_mid")
	if f == 130:
		await _capture("sigil_bloom_late")
	if f > 200:
		quit(0)
