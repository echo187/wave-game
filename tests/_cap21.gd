extends SceneTree
# Wave-archetype captures: wall gauntlet / swarm / nova storm set-pieces.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap21.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func force(kind: String) -> void:
	main.setpiece = ""
	main.last_setpiece = "other"
	var guard := 0
	while main.setpiece != kind and guard < 12:
		main._start_setpiece()
		guard += 1

func snap(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://_cap21_%s.png" % name)
	print("SNAP ", name)

func _on_frame():
	f += 1
	if f == 30:
		main.start_game()
		main.state = "game"
		main.level = 3
		main.next_boss_score = 1000000000
		main.director_cd = 1000000
		main.player.invincible = 100000   # capture-only: don't die mid-shot
	if f == 40:
		force("wall_gauntlet")
	if f == 200:
		snap("gauntlet")
	if f == 380:
		force("swarm")
	if f == 480:
		snap("swarm")
	if f == 640:
		force("nova_storm")
	if f == 840:
		snap("storm")
	if f >= 850:
		quit()
