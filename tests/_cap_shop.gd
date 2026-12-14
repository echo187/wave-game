extends SceneTree
# CAP: SHOP SCROLL + NUKE ROW (2026-12-14). Windowed run:
#   CAP_SHOT=top C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_shop.gd
#   CAP_SHOT=bot ... same with CAP_SHOT=bot
# top: shop opened (selection at row 0). bot: selection on the last row (NUKE).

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
		shot = "top"
	if f == 10:
		root.get_node("Meta").essence = 1500
		root.get_node("Meta").nuke_stock = 1
		main.state = "hangar"
		main.menu_mode = "shop"
		var n: int = root.get_node("Meta").UPGRADES.size() + root.get_node("Game").FUEL_ROWS.size() + main._forge_rows().size()
		main.shop_index = 0 if shot == "top" else n
		main.shop_scroll = 0.0
	if f == 45:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("res://tests/out/cap_shop_%s.png" % shot)
		print("SNAP cap_shop_", shot)
		for mp in [main.music_player, main.music_player_b, main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	await process_frame
	if f == 52:
		quit()
