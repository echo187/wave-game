extends SceneTree
# G4.1 behavior-depth capture: striker / bulwark / skitter on screen at once.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap22.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func snap(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://_cap22_%s.png" % name)
	print("SNAP ", name)
	quit(0)

func _on_frame():
	f += 1
	if f == 30:
		main.start_game()
		main.state = "game"
		main.level = 4
		main.next_boss_score = 1000000000
		main.director_cd = 1000000
		main.player.invincible = 100000   # capture-only: don't die mid-shot
	if f == 40:
		main._spawn_of("striker")
		main._spawn_of("bulwark")
		main._spawn_of("skitter")
		main.place_at(main.enemies[main.enemies.size() - 3], Vector2(900.0, 200.0))
		main.place_at(main.enemies[main.enemies.size() - 2], Vector2(980.0, 400.0))
		main.place_at(main.enemies[main.enemies.size() - 1], Vector2(820.0, 520.0))
	if f == 120:
		snap("behaviors")
