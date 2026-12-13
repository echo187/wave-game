extends SceneTree
# B4b capture: the two new set pieces - DUEL (elite challenger mid-field)
# and ESSENCE RAIN (doubled-pay fodder waves). Windowed run; snaps while the
# banner is still up (dur 2.2s ~ 130 frames).
var main
var f := 0
var f0 := 0
var phase := "duel"
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _force(kind: String) -> bool:
	main.setpiece = ""
	main.last_setpiece = "unrelated"
	var guard := 0
	while main.setpiece != kind:
		main._start_setpiece()
		guard += 1
		if guard > 60:
			return false
	return true
func _snap(name: String):
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/cap_b4b_%s.png" % name)
	print("SNAP ", name)
func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.level = 4
		main.player.invincible = 0
		_force("duel")
		f0 = f
	if phase == "duel" and f == f0 + 55:
		_snap("duel")
		phase = "rain"
		f0 = f
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		_force("essence_rain")
	if phase == "rain" and f == f0 + 45:
		_snap("rain")
		phase = "done"
	if phase == "done" and f > f0 + 20:
		quit()
