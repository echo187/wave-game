extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 30:
		main.player.phase_charges = 2
		main.player.phase_timer = main.player.PHASE_DUR
	if f == 60:
		var p = main.player
		print("timer=", p.phase_timer, " pos=", p.position, " facing=", p.facing)
		print("phantoms=", p.phantom_positions())
		print("visible=", p.visible, " draw pass? canvas=", p.get_viewport() != null)
		# screen-space positions of ship + phantoms
		var vp = root.get_viewport()
		var cam = main.world3d.get_node_or_null("Camera3D")
		print("cam=", cam)
		quit(0)
