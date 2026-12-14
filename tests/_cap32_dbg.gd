extends SceneTree
var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 30:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 100:
		var w = main.world3d
		print("DBG mats=", w._border_mats.size())
		var rig = w.get_node_or_null("P1Floor")
		print("DBG rig=", rig)
		if rig:
			print("DBG rig children=", rig.get_child_count(), " xform=", rig.global_transform)
			for c in rig.get_children():
				if c is MeshInstance3D:
					var mi: MeshInstance3D = c
					print("DBG child ", mi.name, " pos=", mi.position, " rot=", mi.rotation_degrees,
							" vis=", mi.visible, " mat=", mi.material_override)
		quit()
