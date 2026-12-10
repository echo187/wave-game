extends SceneTree
# Capture the hangar menu with the new retro bay backdrop.
# Run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap18.gd

var f := 0

func _initialize():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 30:
		root.get_viewport().get_texture().get_image().save_png("res://_g5_hangar.png")
		print("SNAP _g5_hangar.png")
	if f >= 40:
		quit()
