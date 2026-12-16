extends SceneTree
# B6 part 2 - NG+ / ascension verification:
#   - ng_mult is pure: hp/essence climb, spawn interval shrinks (floored),
#     unknown keys and junk ng levels neutralize
#   - total_mult folds the ng multiplier in (and nothing else bends)
#   - can_ascend gate: endless floor + NG+ cap
#   - Meta.ascend: guards, increment, run-scoped resets, profile kept
#   - ng_plus rides the save (schema v2): capture/load round-trip,
#     v1 saves migrate to ng_plus 0, junk defaults/clamps
#   - main.start_game mirrors Meta.ng_plus onto Game (total_mult sees it)
#   - NEW GAME wipes ng_plus
# Any pre-existing user:// save files are backed up and restored.
# NOTE: autoloads (Game/Meta) are not statically resolvable from a SceneTree
# script - fetched via root.get_node() at runtime, like _test_save_ver.gd.

var fails := 0
var f := 0
var main
var g   # Game autoload
var mt  # Meta autoload
var backups := []

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fr := FileAccess.open(path, FileAccess.WRITE)
	fr.store_string(text)
	fr.close()

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			backups.append(["user://" + fn, fr.get_as_text()])
			fr.close()
			d.remove(fn)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak"):
				d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _initialize() -> void:
	g = root.get_node("Game")
	mt = root.get_node("Meta")
	_snapshot_all()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
		8:
			restore_all()
			quit(1 if fails > 0 else 0)

func run_tests() -> void:
	# --- 1. ng_mult purity -------------------------------------------------
	check("ng0: hp mult neutral", g.ng_mult(0, "enemy_hp"), 1.0)
	check("ng3: hp = 1+3*0.35", g.ng_mult(3, "enemy_hp"), 1.0 + 0.35 * 3.0)
	check("ng99 clamps to NG_MAX", g.ng_mult(99, "enemy_hp"), g.ng_mult(g.NG_MAX, "enemy_hp"))
	check("ng-4 clamps to 0", g.ng_mult(-4, "enemy_hp"), 1.0)
	check("ng2: essence = 1.4", g.ng_mult(2, "essence"), 1.4)
	check("ng5: spawn 1-5*0.06", g.ng_mult(5, "spawn_rate"), 1.0 - 0.06 * 5.0)
	check("spawn floor at ng20", g.ng_mult(20, "spawn_rate"), g.NG_SPAWN_FLOOR)
	check("unknown key neutral", g.ng_mult(5, "enemy_speed"), 1.0)
	check("lives never bend", g.ng_mult(9, "lives"), 1.0)

	# --- 2. total_mult folds ng in -----------------------------------------
	var d0: String = g.difficulty
	var m0: String = g.mode
	var o0: bool = g.overclock
	var ng0: int = g.ng_plus
	g.difficulty = "normal"; g.mode = "standard"; g.overclock = false; g.ng_plus = 2
	check("total_mult hp @ng2 (normal)", g.total_mult("enemy_hp"), 1.7)
	check("total_mult essence @ng2", g.total_mult("essence"), 1.4)
	check("total_mult spawn @ng2", g.total_mult("spawn_rate"), 0.88)
	g.difficulty = d0; g.mode = m0; g.overclock = o0; g.ng_plus = ng0

	# --- 3. can_ascend gate -------------------------------------------------
	check("can_ascend lv19", g.can_ascend(19), false)
	check("can_ascend lv20", g.can_ascend(20), true)
	g.ng_plus = g.NG_MAX
	check("can_ascend at cap", g.can_ascend(50), false)
	g.ng_plus = 0

	# --- 4. Meta.ascend guards + effects ------------------------------------
	main.start_game()
	mt.ng_plus = 0
	mt.continues_bought = 2
	main.player.level = 5
	check("ascend below floor refused", mt.ascend(main), false)
	check("refused: ng unchanged", mt.ng_plus, 0)
	check("refused: continues kept", mt.continues_bought, 2)
	main.player.level = 20
	check("ascend at lv20 ok", mt.ascend(main), true)
	check("ascend: ng_plus 1", mt.ng_plus, 1)
	check("ascend: continues reset", mt.continues_bought, 0)
	check("ascend: run unsaved again", mt.active_slot, 0)
	mt.ng_plus = g.NG_MAX
	check("ascend at cap refused", mt.ascend(main), false)
	mt.ng_plus = 0

	# --- 5. persistence: capture/load round-trip ----------------------------
	mt.ng_plus = 3
	mt.save_slot(1, main)
	var p1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save_1.save"))
	check("save stamps ng_plus", int(p1.get("ng_plus", -1)), 3)
	check("save stamps ver 2", int(p1.get("ver", -1)), 2)
	mt.essence = 0
	var ok: bool = mt.load_slot(1, main)
	check("slot loads", ok, true)
	check("ng_plus restored", mt.ng_plus, 3)
	check("start_game mirrored onto Game", g.ng_plus, 3)
	g.ng_plus = 0

	# --- 6. v1 save migrates: no ng_plus field -> 0, ver tagged 2 -----------
	var v1 := {"ver": 1, "essence": 50, "level": 7, "score": 100, "position": [220.0, 400.0]}
	_write("user://save_2.save", JSON.stringify(v1))
	mt.ng_plus = 4
	ok = mt.load_slot(2, main)
	check("v1 save loads", ok, true)
	check("v1 migrates: ng_plus 0", mt.ng_plus, 0)

	# --- 7. junk discipline ---------------------------------------------------
	var junk := {"ver": 2, "ng_plus": -5, "essence": 1, "score": 1}
	_write("user://save_3.save", JSON.stringify(junk))
	mt.ng_plus = 6
	ok = mt.load_slot(3, main)
	check("junk save loads", ok, true)
	check("negative ng clamps to 0", mt.ng_plus, 0)
	mt.ng_plus = 2
	var srong := {"ver": 2, "ng_plus": "banana", "essence": 1, "score": 1}
	_write("user://save_3.save", JSON.stringify(srong))
	ok = mt.load_slot(3, main)
	check("string ng save loads", ok, true)
	check("garbage ng keeps ours", mt.ng_plus, 2)
	var big := {"ver": 2, "ng_plus": 99, "essence": 1, "score": 1}
	_write("user://save_3.save", JSON.stringify(big))
	mt.load_slot(3, main)
	check("over-cap ng clamps to NG_MAX", mt.ng_plus, g.NG_MAX)
	mt.delete_slot(3)

	# --- 8. NEW GAME wipes ascension ------------------------------------------
	mt.ng_plus = 5
	mt.new_game()
	check("new_game wipes ng_plus", mt.ng_plus, 0)
	main.start_game()
	check("fresh run mirrors ng 0", g.ng_plus, 0)
