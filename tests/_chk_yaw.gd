extends SceneTree
# facing=0 (arena +x, = screen right) + deflector up: the arc must appear on
# the +screen-x side of the ship. Saves cap_yaw.png for offline pixel check.
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)
func _mouse(btn: int, pressed: bool):
	var ev := InputEventMouseButton.new()
	ev.button_index = btn; ev.pressed = pressed; ev.position = Vector2(480, 270)
	Input.parse_input_event(ev)
func _on_frame():
	f += 1
	if f == 20:
		main.start_game(); main.state = "game"; main.director_cd = 1000000
		main.player.invuln = 0; main.player.shield_hp = 0
	if f == 30:
		main.player.facing = 0.0
		main.player.proj_hp = 6.0
		_mouse(2, true)
	if f == 36:
		root.get_viewport().get_texture().get_image().save_png("res://tests/out/cap_yaw.png")
		print("SNAP yaw")
		quit()
