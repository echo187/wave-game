extends SceneTree
# 2026-12-14 playtest follow-up probe: the floor cruises continuously and
# parks ONLY for boss fights (it used to start/stop with wall presence).
# The stocked-nuke drop checks that lived here were retired 2026-12-14 when
# the nuke became a key press - coverage moved to tests/_test_nukekey.gd.

var main
var fails := 0
var f := 0

func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%-44s %s" % [name, "OK" if ok else "FAIL"])

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_tutorial = false  # sim suite: TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 10:
		root.get_node("Meta").nuke_stock = 0
		main.start_game()
		main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
		main.tut_queue.clear()
		main.state = "game"
		main.director_cd = 100000000
		return
	if f == 700:
		# whatever is on the field (cruise 132 or riding a wall ~192), the deck
		# must be MOVING - the start/stop bug was the floor sitting at zero.
		_check("floor moving, no boss", main.world3d.floor_flow_target > 0.0)
		var b = main._make_boss(0)
		b.game = main
		main.add_world(b)
		b.setup(main.player.level)
		b.position = Vector2(800.0, 300.0)
		main.boss = b
		return
	if f == 712:
		_check("floor parks during boss", main.world3d.floor_flow_target == 0.0)
		print("FAILURES: %d" % fails)
		quit(1 if fails > 0 else 0)
	if f > 900:
		print("TIMEOUT")
		quit(1)
