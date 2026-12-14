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
	if f == 60:
		var w = main.world3d
		print("mats=", w._border_mats.size(), " flare=", w._border_flare)
		var rig = w.get_node_or_null("P1Floor")
		print("rig=", rig)
		if rig:
			for c in rig.get_children():
				if c is MeshInstance3D:
					print("  mi=", c.name, " pos=", c.position, " gpos=", c.global_position,
						" vis=", c.visible, " show=", c.is_visible_in_tree())
					var m = c.material_override
					if m: print("    emission=", m.emission, " blend=", m.blend_mode, " transp=", m.transparency, " cull=", m.cull_mode)
		quit()
