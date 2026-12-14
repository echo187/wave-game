extends SceneTree
# Capture 2026-12-14: restyled wave wall - one continuous energy curtain with
# shot-open breaches. Verifies: no blue floor seams, slabs fused (no tile gaps),
# core + top rail present, pulse band still sweeps.
var main
var f := 0
var wall

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _snap(name: String):
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/cap_wall2_%s.png" % name)
	print("SNAP ", name)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
	if f == 30:
		# load() at runtime: a direct WaveWall/Game identifier in a -s entry
		# script fails parse-time autoload/class resolution (ROADMAP gotcha)
		wall = load("res://wave_wall.gd").new()
		wall.game = main   # MUST precede add_child: _ready reads it to wall_register
		main.add_world(wall)
		main.enemies.append(wall)
		# punch a 3-cell breach (the guaranteed-opening look) + a lone gap
		for i in [6, 7, 8]:
			wall.cells[i] = false
		wall.cells[13] = false
	if f >= 30 and wall != null and is_instance_valid(wall):
		wall.x = 580.0   # park it mid-arena (1000x800 logical arena) for stable shots
	if f == 50:
		_snap("a_curtain")
	if f == 90:
		_snap("b_pulse")
	if f > 95:
		quit()
