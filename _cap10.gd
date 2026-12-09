extends SceneTree
# G2.1 capture harness: menu frame, then two play frames ~2s apart so the 3-D
# star-cloud drift/parallax is visible between them.
var main
var f := 0

func _initialize():
	# reproduce the user's case: a window LARGER than the 1280x720 arena
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 30:
		root.get_viewport().get_texture().get_image().save_png("res://_g21_menu.png")
		print("SNAP _g21_menu.png")
	if f == 40:
		main.start_game()
	if f == 220:
		root.get_viewport().get_texture().get_image().save_png("res://_g21_play1.png")
		print("SNAP _g21_play1.png")
	if f == 340:
		root.get_viewport().get_texture().get_image().save_png("res://_g21_play2.png")
		print("SNAP _g21_play2.png")
		quit()
