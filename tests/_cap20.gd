extends SceneTree
# Menu-separation capture v2: title / hangar-from-title / mid-run hangar /
# loadout sub-window / pause menu.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap20.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 20:
		root.get_viewport().get_texture().get_image().save_png("res://_cap20_title.png")
		print("SNAP title")
	if f == 25:
		main.state = "hangar"
		main.hangar_from_title = true
		main.menu_mode = "main"
		main.menu_index = 0
	if f == 35:
		root.get_viewport().get_texture().get_image().save_png("res://_cap20_hangar.png")
		print("SNAP hangar")
	if f == 40:
		main.hangar_from_title = false
		main.start_game()
	if f == 45:
		main.player.level = 12
		main.player.loadout = ["sharpshot", "", "aegis"]
		main.state = "hangar"
		main.menu_mode = "main"
	if f == 55:
		root.get_viewport().get_texture().get_image().save_png("res://_cap20_hangar2.png")
		print("SNAP hangar mid-run")
	if f == 60:
		main.menu_mode = "loadout"
	if f == 70:
		root.get_viewport().get_texture().get_image().save_png("res://_cap20_loadout.png")
		print("SNAP loadout")
	if f == 75:
		main.state = "paused"
		main.menu_mode = "main"
		main.menu_index = 0
	if f == 85:
		root.get_viewport().get_texture().get_image().save_png("res://_cap20_pause.png")
		print("SNAP pause")
	if f >= 95:
		quit()
