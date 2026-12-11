extends SceneTree
# Save/load tree capture: the new 7-row layout (3 saves x slot + own autosave,
# general as a top-level row). Windowed: Godot --path . -s tests/_cap23.gd

var main
var meta
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	meta = root.get_node("Meta")
	root.add_child(main)
	process_frame.connect(_on_frame)

func snap(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://_cap23_%s.png" % name)
	print("SNAP ", name)
	quit(0)

func _on_frame():
	f += 1
	if f == 20:
		# write a save + autosave into slot 1 and the general lane so rows aren't empty
		main.start_game()
		main.score = 660
		main.level = 4
		meta.save_slot(1, main)
		meta.save_autosave(main, 1)
		main.state = "menu"
		main.menu_mode = "load"
		main.tree_index = 1
	if f == 30:
		print("DBG state=", main.state, " mode=", main.menu_mode)
		snap("tree")
