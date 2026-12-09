extends SceneTree
# G1.5 boss-spectacle capture: force a Solstice boss, snap the entrance
# (god-rays rising at 0.85), then punch a phase-turn flash and re-snap.

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _snap(name: String):
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("res://" + name)
	print("SNAP ", name)

func _on_frame():
	f += 1
	if f == 4:
		main.start_game()
	if f == 8:
		# force the first boss (Solstice) directly
		main.boss_count = 0
		main.boss = load("res://boss.gd").new()
		main.boss.game = main
		main.add_world(main.boss)
		main.boss.setup(main.player.level)
		main.atmo.flare_a = 0.0
	if f == 40:
		# mid-entrance: rays should be well up
		print("STATE ", main.boss.state, " flare_a=", main.atmo.flare_a, " pos=", main.boss.position)
		_snap("_g15_enter.png")
	if f == 70:
		# phase turn: flash punch + banner
		main.boss.hp = int(main.boss.max_hp * 0.55)
		main.boss.check_hit(main.boss.position + Vector2(0.0, 200.0), 1)  # miss
		main.boss._enter_phase(2)
		print("PHASE ", main.boss.phase, " flash=", main.atmo.flare_flash)
	if f == 80:
		_snap("_g15_phase.png")
	if f >= 100:
		quit()
