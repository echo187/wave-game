extends SceneTree
# Autosave toast capture: small top-of-screen notice during gameplay.
var main
var meta
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	meta = root.get_node("Meta")
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.show_toast("AUTOSAVE", Color(0.55, 0.9, 1.0), 60.0)
	if f == 40:
		root.get_viewport().get_texture().get_image().save_png("res://_cap24_toast.png")
		print("SNAP toast")
		quit(0)
