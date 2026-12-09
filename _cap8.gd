extends SceneTree
# G2.0 verification: menu backdrop + gameplay frame after the fake-3D
# grid-line removal. No game-class refs at top level (SceneTree -s rule).

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 20:
		root.get_viewport().get_texture().get_image().save_png("res://_g20_menu.png")
		print("SNAP _g20_menu.png")
	if f == 24:
		main.start_game()
	if f == 170:
		root.get_viewport().get_texture().get_image().save_png("res://_g20_play.png")
		print("SNAP _g20_play.png")
		quit()
