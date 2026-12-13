extends SceneTree
# F4 capture: cage floor-seating, bubble translucency, shard size, phantom volleys.
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _snap(name: String):
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/cap_f4_%s.png" % name)
	print("SNAP ", name)
func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 0
		main.player.invuln = 0
		main.player.shield_max = 5
		main.player.shield_hp = 5
		# hand-placed caged enemies around the player (floor-cam frame)
		var pc: Vector2 = main.player.position
		var kinds := ["chaser", "striker", "skitter", "monolith"]
		var offs := [Vector2(150, -60), Vector2(150, 60), Vector2(-140, -60), Vector2(-140, 60)]
		for i in kinds.size():
			main._spawn_of(kinds[i], pc + offs[i])
	if f == 40:
		_snap("a_cages")
	if f == 60:
		# phantom shift on: ghosts flank + volley at the caged enemies
		main.player.phase_timer = main.player.PHASE_DUR
	if f == 110:
		_snap("b_phantoms")
	if f > 140:
		quit()
