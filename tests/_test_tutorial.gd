extends SceneTree
# #37 tutorial polish batch (headless):
#   - TUT_ORDER matches the hint cards (ask excluded), counter [n, m],
#     slide/fade animation values from tut_anim()
#   - keycap tokens in card bodies resolve to bound Controls actions
#   - card pacing: a queued hint waits during the warp and while a boss is up
#   - re-trigger after 2 wipes on the same wave (same wave resets on change,
#     give-up never counts, _do_continue queues it, ask YES queues it, NO drops it)
#   - HINTS re-read screen: title row, hint_rows seen flags, nav wrap, mouse
#     list select, back/confirm closes
# Saves, settings.json and records.save are backed up and restored at exit.

var fails := 0
var f := 0
var main
var g
var mt
var ctl

var files_backup := {}
const FILE_NAMES := [
	"settings.json", "records.save",
	"save_1.save", "save_1.save.bak", "save_2.save", "save_2.save.bak",
	"save_3.save", "save_3.save.bak",
	"autosave_1.save", "autosave_1.save.bak", "autosave_2.save", "autosave_2.save.bak",
	"autosave_3.save", "autosave_3.save.bak", "autosave_4.save", "autosave_4.save.bak",
]

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-22s want %-22s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func snap_files() -> void:
	for n in FILE_NAMES:
		var p: String = "user://" + str(n)
		if FileAccess.file_exists(p):
			var fr := FileAccess.open(p, FileAccess.READ)
			if fr:
				files_backup[n] = fr.get_as_text()
				fr.close()
		else:
			files_backup[n] = null

func restore_files() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in FILE_NAMES:
		var v = files_backup.get(n, null)
		if v == null:
			if d.file_exists(n):
				d.remove(n)
		else:
			var fw := FileAccess.open("user://" + n, FileAccess.WRITE)
			if fw:
				fw.store_string(String(v))
				fw.close()

func wipe_saves() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in FILE_NAMES:
		if n.begins_with("save_") or n.begins_with("autosave_"):
			if d.file_exists(n):
				d.remove(n)

func _initialize() -> void:
	g = root.get_node("Game")
	mt = root.get_node("Meta")
	ctl = root.get_node("Controls")
	snap_files()
	wipe_saves()
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 3:
		run_tests()
	elif f == 8:
		finish()

func finish() -> void:
	restore_files()
	main.state = "menu"
	print("ALL PASS" if fails == 0 else "FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

func run_tests() -> void:
	main.set_process(false)
	var saved_tut: bool = main.set_tutorial
	var saved_seen: Dictionary = mt.tut_seen.duplicate(true)

	# 1. order + counter
	var order_ok: bool = main.TUT_ORDER.size() == 6
	for id in main.TUT_ORDER:
		if not main.TUT_CARDS.has(id) or id == main.TUT_ASK:
			order_ok = false
	var hints_in_cards := 0
	for id in main.TUT_CARDS:
		if id != main.TUT_ASK:
			hints_in_cards += 1
	check("TUT_ORDER covers every hint card", order_ok and hints_in_cards == main.TUT_ORDER.size(), true)
	check("counter thruster = 1 of 6", main.tut_counter("thruster"), [1, 6])
	check("counter pu_weapon = 2 of 6", main.tut_counter("pu_weapon"), [2, 6])
	check("counter pu_hole = 6 of 6", main.tut_counter("pu_hole"), [6, 6])
	check("counter ask = 0 of 6", main.tut_counter(main.TUT_ASK), [0, 6])

	# 2. slide/fade animation values
	main.tut_show = "pu_weapon"
	main.tut_at = 1000
	var a0: Array = main.tut_anim(1000)
	check("anim start alpha 0", a0[0], 0.0)
	check("anim start slide 22", a0[1], 22.0)
	var a1: Array = main.tut_anim(1090)
	check("anim mid alpha in (0,1)", float(a1[0]) > 0.3 and float(a1[0]) < 1.0, true)
	check("anim mid slide in (0,22)", float(a1[1]) > 0.0 and float(a1[1]) < 22.0, true)
	var a2: Array = main.tut_anim(1180)
	check("anim settled alpha 1", a2[0], 1.0)
	check("anim settled slide 0", a2[1], 0.0)
	var a3: Array = main.tut_anim(1000 + 9000 - 175)
	check("anim fades out near timeout", float(a3[0]) > 0.3 and float(a3[0]) < 0.8, true)
	main.tut_show = main.TUT_ASK
	main.tut_at = 1000
	var a4: Array = main.tut_anim(1000 + 9000)
	check("ask card lasts past 9 s", a4[0], 1.0)
	var a5: Array = main.tut_anim(1000 + 20000 - 175)
	check("ask card fades near 20 s", float(a5[0]) > 0.3 and float(a5[0]) < 0.8, true)
	main.tut_show = ""

	# 3. keycap tokens in card bodies resolve to real bindings
	var tok_ok := true
	var tok_count := 0
	for id in main.TUT_CARDS:
		var body := str(main.TUT_CARDS[id]["body"])
		var i := 0
		while true:
			var o := body.find("{", i)
			if o < 0:
				break
			var e := body.find("}", o)
			if e < 0:
				tok_ok = false
				break
			var tok := body.substr(o + 1, e - o - 1)
			if not tok.begins_with("!"):
				tok_count += 1
				if not ctl.is_bound(tok):
					tok_ok = false
			i = e + 1
	check("card key tokens all bound", tok_ok, true)
	check("thruster + nuke tokens present", tok_count >= 2 and str(main.TUT_CARDS["thruster"]["body"]).find("{thruster}") >= 0 and str(main.TUT_CARDS["pu_pow"]["body"]).find("{nuke}") >= 0, true)

	# 4. card pacing: warp / boss block the pop, clear field lets it pop
	main.start_game()
	main.music_on = false
	main.set_tutorial = true
	mt.tut_seen = {}
	main.tut_show = ""
	main.tut_queue.clear()
	main.tut_retrigger = ""
	main._tut("thruster")
	check("hint queued", main.tut_queue.size(), 1)
	main.warp_t = 1.0
	main.step_game()
	check("warp holds the card", main.tut_show, "")
	main.warp_t = 0.0
	main.boss = Node.new()
	check("boss blocks card pop", main._tut_can_pop(), false)
	main.boss.queue_free()
	main.boss = null
	check("no boss + no warp: can pop", main._tut_can_pop(), true)
	main.step_game()
	check("card pops once clear", main.tut_show, "thruster")
	main.tut_show = ""
	main.tut_queue.clear()

	# 5. re-trigger after 2 wipes on the same wave
	main.state = "game"
	main.set_tutorial = true
	mt.tut_seen = {"thruster": true, "fuel": true}
	main.tut_retrigger = ""
	main.tut_wipe_level = 0
	main.tut_wipe_count = 0
	main.level = 3
	main._note_wipe()
	check("1 wipe: no re-trigger", main.tut_retrigger, "")
	check("1 wipe: count 1", main.tut_wipe_count, 1)
	main._note_wipe()
	check("2 wipes same wave: retrigger first seen", main.tut_retrigger, "thruster")
	check("retrigger re-arms the card", mt.tut_seen.has("thruster"), false)
	check("other seen cards stay seen", mt.tut_seen.has("fuel"), true)
	check("wipe counter resets after retrigger", main.tut_wipe_count, 0)
	# different wave resets the count
	main.tut_retrigger = ""
	main.tut_wipe_level = 5
	main.tut_wipe_count = 1
	main.level = 6
	main._note_wipe()
	check("new wave: count restarts at 1", main.tut_wipe_count, 1)
	check("new wave: no retrigger", main.tut_retrigger, "")
	# give-up / non-crash game over never counts
	main.tut_wipe_level = 0
	main.tut_wipe_count = 0
	main.level = 7
	main._game_over(false)
	check("give-up does not count as a wipe", main.tut_wipe_count, 0)
	# real crash game over wiring
	main.state = "game"
	main.tut_retrigger = ""
	main.tut_wipe_level = 0
	main.tut_wipe_count = 0
	main.level = 5
	mt.tut_seen = {"fuel": true}
	main._game_over(true)
	check("crash 1: counted", main.tut_wipe_count, 1)
	main.state = "game"
	main._game_over(true)
	check("crash 2 same wave: retrigger", main.tut_retrigger, "fuel")
	# continue queues the retrigger immediately
	main.state = "game"
	main.tut_show = ""
	main.tut_queue.clear()
	main.tut_retrigger = "fuel"
	mt.tut_seen.erase("fuel")
	main._do_continue()
	check("continue queues retrigger", main.tut_queue.has("fuel"), true)
	check("continue clears retrigger", main.tut_retrigger, "")
	# ask card YES queues it, NO drops it
	main.tut_show = main.TUT_ASK
	main.tut_queue.clear()
	main.tut_retrigger = "thruster"
	mt.tut_seen.erase("thruster")
	main._tut_ask(true)
	check("ask YES queues retrigger", main.tut_queue, ["thruster"])
	check("ask YES clears retrigger", main.tut_retrigger, "")
	check("ask YES marks card seen", mt.tut_seen.has("thruster"), true)
	main.tut_show = main.TUT_ASK
	main.tut_queue.clear()
	main.tut_retrigger = "thruster"
	mt.tut_seen.erase("thruster")
	main._tut_ask(false)
	check("ask NO drops retrigger", main.tut_retrigger, "")
	check("ask NO leaves queue empty", main.tut_queue.is_empty(), true)
	main.set_tutorial = true

	# 6. HINTS re-read screen
	main.state = "menu"
	main.menu_mode = "main"
	main.hint_index = 0
	check("title has HINT CARDS row", main.title_options().has("hints"), true)
	check("title keeps no tutorial toggle row", main.title_options().has("tutorial"), false)
	mt.tut_seen = {"pu_weapon": true, "pu_hole": true}
	main._select_option("hints")
	check("select opens hints screen", main.menu_mode, "hints")
	check("hints starts at row 0", main.hint_index, 0)
	var rows: Array = main.hint_rows()
	check("hint_rows size 6", rows.size(), 6)
	var ids_ok := true
	for i in rows.size():
		if str(rows[i]["id"]) != str(main.TUT_ORDER[i]):
			ids_ok = false
	check("hint_rows follow TUT_ORDER", ids_ok, true)
	check("row 0 title", rows[0]["title"], "THRUSTER")
	check("seen flags", [rows[0]["seen"], rows[1]["seen"], rows[2]["seen"], rows[3]["seen"], rows[4]["seen"], rows[5]["seen"]], [false, true, false, false, false, true])
	main._handle_hints_acts(["move_up"])
	check("up wraps to last", main.hint_index, 5)
	main._handle_hints_acts(["move_down"])
	check("down wraps to first", main.hint_index, 0)
	main._handle_hints_acts(["move_down"])
	check("down moves to 1", main.hint_index, 1)
	main._list_select("hints", 3)
	check("mouse list select row 3", main.hint_index, 3)
	check("mouse list index reads back", main._list_index("hints"), 3)
	main._list_confirm("hints")
	check("mouse confirm stays on hints", main.menu_mode, "hints")
	main._handle_hints_acts(["back"])
	check("back returns to title", main.menu_mode, "main")
	main._select_option("hints")
	main._handle_hints_acts(["confirm"])
	check("confirm returns to title", main.menu_mode, "main")

	# restore in-memory tutorial state
	mt.tut_seen = saved_seen
	main.set_tutorial = saved_tut
	main._save_settings()
	main.state = "menu"
