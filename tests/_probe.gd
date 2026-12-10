extends SceneTree
func _initialize():
	print("tr_enum=", ClassDB.class_get_enum_list("TextureRect"))
	print("ci_props has blend: ", "blend_mode" in ClassDB.class_get_property_list("CanvasItem"))
	quit()
