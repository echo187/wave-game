extends SceneTree
# Boss-entrance transition capture: duo spawn lanes + smooth enemy dispersal.
# Windowed run. Snaps mid-transition (enemies gliding right, fading) and again
# after the field has cleared.
var main
var f := 0
var f0 := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _snap(name: String):
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/cap_boss_entry_%s.png" % name)
	print("SNAP ", name)
func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.level = 10
		# stock the field so the transition has something to carry away
		for i in range(6):
			var e = load("res://triangle_chaser.gd").new()
			main.add_world(e)
			main.enemies.append(e)
			e.position = Vector2(500.0 + i * 90.0, 200.0 + (i % 3) * 180.0)
		var w = load("res://wave_wall.gd").new()
		main.add_world(w)
		main.enemies.append(w)
		main.place_at(w, Vector2(900, 0))
		main.next_boss_score = 0
		main.score = 10
		f0 = f
	if f == f0 + 6:
		_snap("early")
	if f == f0 + 16:
		_snap("late")
	if f == f0 + 90:
		_snap("cleared")
		quit()
