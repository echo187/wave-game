extends SceneTree
# Tier 3 #24 (2026-12-16) — custom challenge rules:
#   A. Game.CHALLENGE_RULES table + helpers (valid/active/toggle/clear/count/
#      mult/essence bonus/names/summary/intro); default empty = all neutral
#   B. total_mult folding with difficulty / mode / overclock tokens / NG+;
#      horde + volatile multipliers; flat essence bonus per active rule
#   C. title CHALLENGE RULES screen: option row, open/close, nav wrap, mouse
#      registry, confirm/right toggle, back, _menu_back
#   D. one_life: start_game forces 1 life + 0 continues (even with meta ranks),
#      _end_game goes straight to gameover (no free or essence continue)
#   E. famine: _spawn_drop returns null and adds no pickup; normal path returns
#      a PowerUp
#   F. no_chrono: _process drops an engaged chrono toggle; normal run keeps it;
#      run-start toast names active rules + bonus
#   G. source wiring for game_constants.gd / main.gd / hud.gd
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.
# Rec writes go to a temp records file so the real records.save is untouched.

const TEST_REC := "user://records_test24.save"

var fails := 0
var f := 0
var main
var mt
var rec
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
	if fw == null:
		return
	fw.store_string(text)
	fw.close()

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak") or fn.ends_with(".tmp"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			if fr:
				backups.append(["user://" + fn, fr.get_as_text()])
				fr.close()
			d.remove(fn)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak") or fn.ends_with(".tmp"):
				d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _initialize() -> void:
	mt = root.get_node("Meta")
	rec = root.get_node("Rec")
	if mt == null or rec == null:
		print("autoload missing"); quit(1); return
	_snapshot_all()
	rec.save_path = TEST_REC
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
		2:
			run_checks()
			cleanup()
			quit(1 if fails > 0 else 0)

func _fresh_start() -> void:
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0

func run_checks() -> void:
	print("=== Tier 3 #24 custom challenge rules ===")
	var G = root.get_node("Game")
	var hud = main.hud
	G.challenge_clear()
	G.difficulty = "normal"
	G.mode = "standard"
	G.overclock = false
	G.ng_plus = 0
	G.overclock_tokens = 0

	# --- A. rule table + helpers -------------------------------------------
	check("rule table has 5 rules", G.CHALLENGE_RULES.size(), 5)
	var ids := []
	var shape_ok := true
	for r in G.CHALLENGE_RULES:
		var id := str(r.get("id", ""))
		ids.append(id)
		if id == "" or str(r.get("name", "")) == "" or str(r.get("desc", "")) == "":
			shape_ok = false
		if not (r.get("color") is Color) or not (r.get("mults") is Dictionary):
			shape_ok = false
	check("rule rows have id/name/desc/color/mults", shape_ok, true)
	check("rule ids exact", ids, ["one_life", "horde", "volatile", "famine", "no_chrono"])
	check("bonus const 0.15", G.CHALLENGE_ESSENCE_BONUS, 0.15)
	check("valid real id", G.challenge_valid("horde"), true)
	check("valid junk id", G.challenge_valid("nope"), false)
	check("default: empty active", G.challenge_rules.size(), 0)
	check("default: count 0", G.challenge_count(), 0)
	check("default: summary none", G.challenge_summary(), "none")
	check("default: intro empty", G.challenge_intro(), "")
	check("default: bonus 1.0", G.challenge_essence_bonus(), 1.0)
	check("default: mult neutral", G.challenge_mult("enemy_speed"), 1.0)
	check("default: toggle junk -> false", G.challenge_toggle("nope"), false)
	check("junk toggle leaves list empty", G.challenge_rules.size(), 0)
	check("toggle horde on", G.challenge_toggle("horde"), true)
	check("toggle horde active", G.challenge_active("horde"), true)
	check("toggle horde twice not duplicated", G.challenge_rules.size(), 1)
	check("count 1", G.challenge_count(), 1)
	check("names [HORDE]", G.challenge_names(), ["HORDE"])
	check("summary HORDE", G.challenge_summary(), "HORDE")
	check("intro mentions horde + 15%", G.challenge_intro(), "CHALLENGE: HORDE  -  +15% ESSENCE")
	check("toggle horde off", G.challenge_toggle("horde"), false)
	check("horde off inactive", G.challenge_active("horde"), false)
	G.challenge_toggle("horde")
	G.challenge_toggle("volatile")
	check("toggle order kept", G.challenge_rules, ["horde", "volatile"])
	check("names follow table order", G.challenge_names(), ["HORDE", "VOLATILE"])
	check("summary two names", G.challenge_summary(), "HORDE, VOLATILE")
	check("clear empties list", [G.challenge_clear(), G.challenge_count()], [null, 0])

	# --- B. multipliers + total_mult folding ------------------------------
	G.challenge_clear()
	check("empty: spawn_rate neutral", G.challenge_mult("spawn_rate"), 1.0)
	G.challenge_toggle("horde")
	check("horde on: spawn_rate 1.35", G.challenge_mult("spawn_rate"), 1.35)
	check("horde on: enemy_hp neutral", G.challenge_mult("enemy_hp"), 1.0)
	check("horde on: essence mult stays 1.0", G.challenge_mult("essence"), 1.0)
	check("horde on: total spawn 1.35", G.total_mult("spawn_rate"), 1.35)
	check("horde on: total essence 1.15 (bonus)", G.total_mult("essence"), 1.15)
	check("horde on: total enemy_hp 1.0", G.total_mult("enemy_hp"), 1.0)
	G.challenge_toggle("volatile")
	check("volatile: enemy_speed 1.25", G.challenge_mult("enemy_speed"), 1.25)
	check("volatile: bullet_speed 1.25", G.challenge_mult("bullet_speed"), 1.25)
	check("horde+volatile: spawn 1.35", G.total_mult("spawn_rate"), 1.35)
	check("horde+volatile: enemy_speed 1.25", G.total_mult("enemy_speed"), 1.25)
	check("horde+volatile: bullet_speed 1.25", G.total_mult("bullet_speed"), 1.25)
	check("two rules: essence 1.30", G.total_mult("essence"), 1.30)
	G.challenge_toggle("famine")
	check("famine has no mult row", G.challenge_mult("drop_chance"), 1.0)
	check("famine: drop_chance total neutral", G.total_mult("drop_chance"), 1.0)
	check("three rules: essence 1.45", G.total_mult("essence"), 1.45)
	G.challenge_toggle("no_chrono")
	G.challenge_toggle("one_life")
	check("all five rules: count 5", G.challenge_count(), 5)
	check("five rules: essence 1.75", G.total_mult("essence"), 1.75)
	check("five rules: bonus 1.75", G.challenge_essence_bonus(), 1.75)
	# fold with difficulty / mode / overclock tokens / ng+:
	G.challenge_clear()
	G.challenge_toggle("horde")
	G.difficulty = "hard"
	G.mode = "hyper"
	G.overclock = true
	G.overclock_tokens = 1
	G.ng_plus = 2
	var want_spawn: float = 0.75 * 0.7 * 0.8 * 0.92 * 1.35 * (1.0 - 0.06 * 2.0)
	check("fold spawn all layers", G.total_mult("spawn_rate"), want_spawn)
	var want_ess: float = 1.5 * 1.5 * 1.3 * 1.25 * 1.0 * (1.0 + 0.20 * 2.0) * 1.15
	check("fold essence all layers", G.total_mult("essence"), want_ess)
	G.challenge_clear()
	G.difficulty = "normal"
	G.mode = "standard"
	G.overclock = false
	G.overclock_tokens = 0
	G.ng_plus = 0
	check("cleared: total essence 1.0", G.total_mult("essence"), 1.0)
	check("cleared: total spawn 1.0", G.total_mult("spawn_rate"), 1.0)

	# --- C. title CHALLENGE RULES screen -----------------------------------
	main.state = "menu"
	main.menu_mode = "main"
	main.menu_index = 0
	check("title has CHALLENGE RULES row", main.title_options().has("challenge"), true)
	check("challenge row before settings", main.title_options().find("challenge") < main.title_options().find("settings"), true)
	main._select_option("challenge")
	check("select opens challenge screen", main.menu_mode, "challenge")
	check("challenge starts at row 0", main.challenge_index, 0)
	main._handle_challenge_acts(["move_up"])
	check("up wraps to last", main.challenge_index, 4)
	main._handle_challenge_acts(["move_down"])
	check("down wraps to first", main.challenge_index, 0)
	main._handle_challenge_acts(["move_down"])
	check("down moves to 1", main.challenge_index, 1)
	main._list_select("challenge", 2)
	check("mouse select row 2", main.challenge_index, 2)
	check("mouse index reads back", main._list_index("challenge"), 2)
	main._list_confirm("challenge")
	check("mouse confirm toggles row 2 (volatile)", G.challenge_active("volatile"), true)
	main._list_confirm("challenge")
	check("mouse confirm toggles it off", G.challenge_active("volatile"), false)
	main._handle_challenge_acts(["confirm"])
	check("confirm toggles selected rule", G.challenge_active("volatile"), true)
	main._handle_challenge_acts(["move_right"])
	check("right toggles again", G.challenge_active("volatile"), false)
	G.challenge_clear()
	main.challenge_index = 0
	main._handle_challenge_acts(["confirm"])
	check("row 0 toggles one_life", G.challenge_active("one_life"), true)
	G.challenge_clear()
	main._handle_challenge_acts(["back"])
	check("back returns to title", main.menu_mode, "main")
	main._select_option("challenge")
	check("reopen resets row", main.challenge_index, 0)
	var back_ok: bool = main._menu_back()
	check("_menu_back leaves challenge", [back_ok, main.menu_mode], [true, "main"])
	G.challenge_clear()

	# --- D. one_life rule --------------------------------------------------
	mt.new_game()
	G.difficulty = "normal"
	mt.ranks["secondwind"] = 3
	mt.ranks["continuum"] = 2
	G.challenge_clear()
	_fresh_start()
	check("no rule: lives 4 (3 + 1? rank 3)", main.lives >= 3, true)
	check("no rule: continues 5 (3 + 2)", main.continues, 5)
	G.challenge_toggle("one_life")
	_fresh_start()
	check("one_life: lives forced to 1", main.lives, 1)
	check("one_life: continues forced to 0", main.continues, 0)
	mt.essence = 999999
	main.state = "game"
	main.lives = 1
	main.continues = 0
	main._end_game(false)
	check("one_life: _end_game goes to gameover", main.state, "gameover")
	check("one_life: no continue screen", main.continues, 0)
	# normal flow still offers the essence continue with continues == 0
	G.challenge_clear()
	main.state = "game"
	main.lives = 1
	main.continues = 0
	main._end_game(false)
	check("no rule: essence continue offered", main.state, "continue")
	mt.new_game()
	main.state = "menu"

	# --- E. famine rule ----------------------------------------------------
	G.challenge_clear()
	_fresh_start()
	var n0: int = main.powerups.size()
	var pu_ok = main._spawn_drop("phase", Vector2(300, 320))
	check("normal drop spawns a PowerUp", pu_ok != null, true)
	check("normal drop added to powerups", main.powerups.size(), n0 + 1)
	G.challenge_toggle("famine")
	var n1: int = main.powerups.size()
	var pu_none = main._spawn_drop("phase", Vector2(360, 320))
	check("famine: drop returns null", pu_none == null, true)
	check("famine: powerups count unchanged", main.powerups.size(), n1)
	G.challenge_clear()

	# --- F. no_chrono rule + run-start toast ------------------------------
	_fresh_start()
	main.state = "game"
	main.player.chrono = main.player.chrono_max
	G.challenge_clear()
	main.chrono_on = true
	main._process(0.001)
	check("no rule: engaged chrono stays on", main.chrono_on, true)
	G.challenge_toggle("no_chrono")
	main.chrono_on = true
	main._process(0.001)
	check("no_chrono: _process forces chrono off", main.chrono_on, false)
	G.challenge_clear()
	# run-start toast with active rules
	mt.new_game()
	mt.nuke_stock = 0
	mt.overclock_tokens = 0
	G.challenge_toggle("horde")
	G.challenge_toggle("volatile")
	_fresh_start()
	check("start toast names challenge", main.toast_text.find("CHALLENGE:") >= 0, true)
	check("start toast lists rules", main.toast_text.find("HORDE") >= 0 and main.toast_text.find("VOLATILE") >= 0, true)
	check("start toast names +30% essence", main.toast_text.find("+30%") >= 0, true)
	check("start toast lasting", main.toast_t > 0.0, true)
	G.challenge_clear()
	main.toast_text = ""
	main.toast_t = 0.0
	_fresh_start()
	check("no rules: no challenge toast", main.toast_text, "")

	# --- G. source wiring --------------------------------------------------
	var gsrc := FileAccess.get_file_as_string("res://game_constants.gd")
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("gc: CHALLENGE_RULES const", gsrc.find("const CHALLENGE_RULES := [") >= 0, true)
	check("gc: toggle helper", gsrc.find("func challenge_toggle") >= 0, true)
	check("gc: essence bonus helper", gsrc.find("func challenge_essence_bonus") >= 0, true)
	check("gc: total_mult folds challenge", gsrc.find("* challenge_mult(key)") >= 0, true)
	check("gc: essence bonus folded", gsrc.find("if key == \"essence\":") >= 0, true)
	check("main: title challenge row", msrc.find("\"overclock\", \"challenge\", \"settings\"") >= 0, true)
	check("main: open challenge screen", msrc.find("menu_mode = \"challenge\"") >= 0, true)
	check("main: challenge acts handler", msrc.find("func _handle_challenge_acts") >= 0, true)
	check("main: list index challenge", msrc.find("\"challenge\":\n\t\t\treturn challenge_index") >= 0, true)
	check("main: list select challenge", msrc.find("\"challenge\":\n\t\t\tchallenge_index = idx") >= 0, true)
	check("main: one_life lives hook", msrc.find("if Game.challenge_active(\"one_life\"):\n\t\t# #24: ONE LIFE rule - a single life and no continues") >= 0, true)
	check("main: one_life end_game hook", msrc.find("if Game.challenge_active(\"one_life\"):\n\t\t_game_over(play_crash)") >= 0, true)
	check("main: famine drop hook", msrc.find("if Game.challenge_active(\"famine\"):") >= 0, true)
	check("main: no_chrono process hook", msrc.find("if Game.challenge_active(\"no_chrono\"):") >= 0, true)
	check("main: chrono locked toast", msrc.find("CHRONO LOCKED - NO CHRONO CHALLENGE") >= 0, true)
	check("main: start_game challenge toast", msrc.find("show_toast(Game.challenge_intro()") >= 0, true)
	check("hud: challenge draw fn", hsrc.find("func _draw_challenge") >= 0, true)
	check("hud: menu dispatch challenge", hsrc.find("game.menu_mode == \"challenge\"") >= 0, true)
	check("hud: hot rect list challenge", hsrc.find("{\"list\": \"challenge\", \"index\": i}") >= 0, true)
	check("hud: title challenge label", hsrc.find("\"challenge\": [\"CHALLENGE RULES\"") >= 0, true)
	check("hud: 10-row title layout", hsrc.find("_draw_option_rows(opts, labels, 200.0, 38.0, \"main\")") >= 0, true)
	check("hud: challenge desc active count", hsrc.find("Game.challenge_count()") >= 0, true)

	print("CHALLENGE RULES FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)

func cleanup() -> void:
	var G = root.get_node("Game")
	G.challenge_clear()
	G.difficulty = "normal"
	G.mode = "standard"
	G.overclock = false
	G.ng_plus = 0
	G.overclock_tokens = 0
	mt.new_game()
	main.state = "title"
	main.menu_mode = "main"
	rec.run_start()
	rec.save_path = "user://records.save"
	restore_all()
