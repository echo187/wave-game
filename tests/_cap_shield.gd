extends SceneTree
# Capture: how do the player's shield/deflector/charge read in 3-D mode?
var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _mouse(btn: int, pressed: bool):
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	ev.position = Vector2(480, 270)
	Input.parse_input_event(ev)

func _snap(name: String):
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/cap_shield_%s.png" % name)
	print("SNAP ", name)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 0
		main.player.invuln = 0
	if f == 30:
		_snap("a_idle")
	if f == 40:
		_mouse(2, true)   # RMB = deflector
		main.player.proj_hp = 1.0
	if f == 46:
		_snap("b_deflector")
		_mouse(2, false)
		main.player.charging = true
		main.player.charge = 0.85
	if f == 52:
		_snap("c_charge")
	if f == 56:
		main.player.charging = false
		main.player.charge = 0.0
		main.player.shield_hp = 1   # low aegis: does the ring still read?
		if f > 56:
			pass
	if f > 62:
		_snap("d_lowshield")
		quit()
