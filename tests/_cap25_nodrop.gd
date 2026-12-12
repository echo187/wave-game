extends SceneTree
# R6 phase-shift capture: phantoms flanking the ship, violet torus drop on the
# floor, HUD pips + toast. Windowed run:
#   C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap25_phase.gd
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
		print("P25 mode_3d=", main.world3d != null and main.world3d.mode_3d)
	if f == 30:
		main.player.phase_charges = 2
		main.player.phase_timer = main.player.PHASE_DUR
		main.show_toast("+1 PHASE  [Q]", Color(0.75, 0.5, 1.0), 120.0)
		var pp: Vector2 = main.player.position + Vector2(-260.0, -60.0)
		main._spawn_drop("phase", pp)
	if f == 60:
		root.get_viewport().get_texture().get_image().save_png("res://_cap26_phantom.png")
		print("SNAP phase")
		quit(0)
