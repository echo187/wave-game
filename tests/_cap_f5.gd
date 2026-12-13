extends SceneTree
# F5 capture: measured floor seating (enemies + shards), cage hulls around
# solids, and the glass bubble shield.
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _snap(name: String):
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/cap_f5_%s.png" % name)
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
		var pc: Vector2 = main.player.position
		# caged enemies around the player (floor-cam frame)
		var kinds := ["chaser", "striker", "skitter", "monolith"]
		var offs := [Vector2(150, -60), Vector2(150, 60), Vector2(-140, -60), Vector2(-140, 60)]
		for i in kinds.size():
			main._spawn_of(kinds[i], pc + offs[i])
		# essence shards nearby - the flat-lay + seat check
		for i in 3:
			main.spawn_shard(pc + Vector2(-60.0 + 60.0 * i, 110.0), 1)
	if f == 45:
		_snap("a_seating")
	if f == 90:
		_snap("b_full")
	if f > 110:
		quit()
