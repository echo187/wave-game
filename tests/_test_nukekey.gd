extends SceneTree
# NUKE-KEY test (2026-12-14, user request): the nuke is now a KEY, not a
# pickup. Covers: controls wiring (default N + remap row), _nuke_activate
# wiping the field and spending stock, the empty-hold guard, and pow drops
# RELOADING stock instead of exploding on grab. Headless SceneTree harness.

var main
var CT   # Controls autoload (test scripts see no autoload identifiers)
var MT   # Meta autoload
var fails := 0
var f := 0

func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%-46s %s" % [name, "OK" if ok else "FAIL"])

func _initialize():
	CT = root.get_node("Controls")
	MT = root.get_node("Meta")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_tutorial = false  # sim suite: TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 8:
		# --- controls wiring -------------------------------------------------
		_check("controls: nuke default bound", CT.DEFAULTS.has("nuke")
				and CT.DEFAULTS["nuke"].size() > 0)
		var page_has := false
		for row in CT.PAGE:
			if str(row[0]) == "nuke":
				page_has = true
		_check("controls: nuke on remap page", page_has)
		_check("controls: key_label non-empty", CT.key_label("nuke") != "")
		# --- run setup ------------------------------------------------------
		MT.nuke_stock = 2
		main.start_game()
		main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
		main.tut_queue.clear()
		main.state = "game"
		main.director_cd = 100000000
		main.player.invuln = 100000
		for i in range(5):
			var e = load("res://triangle_chaser.gd").new()
			main.add_world(e)
			main.enemies.append(e)
			e.position = Vector2(500.0 + i * 70.0, 250.0)
		return
	if f == 20:
		# the press: spend one stock, wipe the field
		main._nuke_activate()
		_check("activate: stock spent", MT.nuke_stock == 1)
		_check("activate: flash armed", main.flash_a > 0.5)
		return
	if f == 45:
		_check("wipe: every enemy exploded", main.enemies.size() == 0)
		# empty-hold guard: press again with zero stock -> no crash, no change
		MT.nuke_stock = 0
		main._nuke_activate()
		_check("guard: empty hold stays empty", MT.nuke_stock == 0)
		# pow drops now RELOAD stock instead of exploding on grab
		MT.nuke_stock = 0
		main._spawn_drop("pow", main.player.position)
		return
	if f == 60:
		_check("reload: pow drop restocks", MT.nuke_stock == 1)
		_check("reload: drop consumed", main.powerups.size() == 0)
		print("FAILURES: %d" % fails)
		quit(1 if fails > 0 else 0)
	if f > 600:
		print("TIMEOUT")
		quit(1)
