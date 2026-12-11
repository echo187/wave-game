extends SceneTree
func _initialize():
	print("user dir: ", OS.get_user_data_dir())
	var d := DirAccess.open(OS.get_user_data_dir())
	if d:
		for f in d.get_files():
			print("  file: ", f)
	quit(0)
