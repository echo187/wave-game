extends SceneTree
# Slice C live-view capture (2026-12-19): the title hangar with the 3-D
# diorama behind the menu - LATTICE on the pedestal, then a live hull swap to
# MERKABA proving main's rebuild-on-hull-change path in the real game.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_diorama.gd
# Outputs land in res://tests/out/cap_diorama_*.png

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _save(nm: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % nm)
	print("SNAP ", nm)

func _on_frame():
	f += 1
	if f == 20:
		main.state = "hangar"
		main.hangar_from_title = true
		main.menu_mode = "main"
	if f == 30:
		_save("cap_diorama_lattice")
	if f == 34:
		var meta = root.get_node_or_null("Meta")
		if meta != null:
			meta.ship_hull = "merkaba"
	if f == 44:
		_save("cap_diorama_merkaba")
	if f == 48:
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	if f == 50:
		quit()
	await process_frame
