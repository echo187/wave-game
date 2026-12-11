extends SceneTree
func _init() -> void:
	print("headless feature: ", OS.has_feature("headless"))
	print("display server: ", DisplayServer.get_name())
	var img = root.get_viewport().get_texture().get_image()
	print("image null: ", img == null)
	quit(0)
