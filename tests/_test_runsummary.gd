extends SceneTree
# Tier 3 #23 (2026-12-16) — end-of-run summary / sparkline + PB toast:
#   A. run tracking: start_game resets clock/hist/summary/PB state; play clock
#      (60 fixed steps = 1 s) increments run_seconds and appends score samples;
#      history compresses by halving past RUN_HIST_MAX (spans whole run)
#   B. gameover summary: _game_over snapshots score, kills, bosses, shards,
#      essence, wave, time, best chain, unlocks, PB flag + margin, hist;
#      first run = PB (prev 0), lower run clears new_record + toast, higher
#      run sets margin text + toast timer; toast timer decays to 0
#   C. HUD helpers: run_summary_rows formatting (8 rows, time m:ss); sparkline
#      point mapping (empty, single, flat, rising endpoints, monotonic)
#   D. live PB toast: crossing run_prev_best once in register_kill raises the
#      golden toast + sound, second crossing does not repeat
#   E. source wiring for main.gd + hud.gd
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.
# Rec writes go to a temp records file so the real records.save is untouched.

const TEST_REC := "user://records_test23.save"

var fails := 0
var f := 0
var main
var mt
var rec
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.001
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
			mt.new_game()
			main.state = "title"
			rec.run_start()
			rec.save_path = "user://records.save"
			restore_all()
			quit(1 if fails > 0 else 0)

func _row_val(rows: Array, label: String) -> String:
	for r in rows:
		if str(r[0]) == label:
			return str(r[1])
	return ""

func run_checks() -> void:
	print("=== Tier 3 #23 end-of-run summary / sparkline + PB toast ===")
	var G = root.get_node("Game")
	var hud = main.hud

	# --- A. run tracking ---------------------------------------------------
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	check("start_game resets hist", main.score_hist.size(), 0)
	check("start_game resets run_seconds", main.run_seconds, 0)
	check("start_game resets summary", main.last_run_summary.is_empty(), true)
	check("start_game resets last_run_pb", main.last_run_pb, false)
	check("start_game resets pb toast t", main.pb_toast_t, 0.0)
	check("start_game resets pb crossed", main.pb_crossed, false)
	check("start_game resets play_tick", main.play_tick, 0)
	# clock: 59 steps = no second, 60th = 1 s + one sample
	main.play_tick = 0
	main.run_seconds = 0
	main.score_hist.clear()
	main.score = 321
	for i in 59:
		main._step_play_tick()
	check("59 steps: still 0 s", main.run_seconds, 0)
	check("59 steps: no sample", main.score_hist.size(), 0)
	main._step_play_tick()
	check("60 steps: 1 s", main.run_seconds, 1)
	check("60 steps: tick wraps", main.play_tick, 0)
	check("60 steps: one sample", main.score_hist.size(), 1)
	check("60 steps: sample = score", main.score_hist[0], 321)
	main._step_play_tick()
	check("next step starts next second", main.play_tick, 1)
	# sampling + compression
	main.score_hist.clear()
	for i in 80:
		main.score = i * 10
		main._note_run_sample()
	check("hist full at RUN_HIST_MAX", main.score_hist.size(), main.RUN_HIST_MAX)
	check("hist keeps newest sample", main.score_hist[79], 790)
	for i in 20:
		main.score = 800 + i * 10
		main._note_run_sample()
	check("past max: compressed", main.score_hist.size(), 60)
	check("compressed keeps first", main.score_hist[0], 0)
	check("compressed keeps newest", main.score_hist[59], 990)
	check("compressed stays capped", main.score_hist.size() <= main.RUN_HIST_MAX, true)

	# --- B. gameover summary / PB toast -----------------------------------
	# first run (no saved best yet)
	main.score = 5000
	main.run_essence = 77
	main.level = 3
	main.boss_count = 2
	main.combo_max = 11
	main.run_seconds = 125
	main.score_hist.clear()
	main.score_hist.append(0)
	main.score_hist.append(1200)
	main.score_hist.append(5000)
	rec.run = {"kills_run": 21, "shards": 45, "level_peak": 4, "combo_peak": 17}
	rec.run_unlocked = [{"id": "first_blood"}, {"id": "deep_diver"}]
	main._game_over(false)
	check("gameover state", main.state, "gameover")
	var s1: Dictionary = main.last_run_summary
	check("summary score", s1.get("score", -1), 5000)
	check("summary prev_best 0", s1.get("prev_best", -1), 0)
	check("summary new_pb true", s1.get("new_pb", false), true)
	check("summary pb_margin 5000", s1.get("pb_margin", -1), 5000)
	check("summary kills", s1.get("kills", -1), 21)
	check("summary bosses", s1.get("bosses", -1), 2)
	check("summary shards", s1.get("shards", -1), 45)
	check("summary essence", s1.get("essence", -1), 77)
	check("summary wave max(level, peak)", s1.get("wave", -1), 4)
	check("summary time", s1.get("time", -1), 125)
	check("summary best chain", s1.get("combo", -1), 17)
	check("summary unlocks", s1.get("unlocks", -1), 2)
	var hist1: Array = s1.get("hist", [])
	check("summary hist ends on score", hist1[hist1.size() - 1], 5000)
	check("summary hist kept samples", hist1.size(), 3)
	check("last_run_pb true", main.last_run_pb, true)
	check("hud new_record true", hud.new_record, true)
	check("pb toast text names PB", main.pb_toast_text.find("NEW PERSONAL BEST") >= 0, true)
	check("pb toast text shows score", main.pb_toast_text.find("5000") >= 0, true)
	check("pb toast t armed", main.pb_toast_t, main.PB_TOAST_DUR)
	check("pb toast no margin suffix at 0", main.pb_toast_text.find("+") < 0, true)

	# HUD summary formatting
	var rows: Array = hud.run_summary_rows(s1)
	check("rows count", rows.size(), 8)
	check("row KILLS", _row_val(rows, "KILLS"), "21")
	check("row BOSSES", _row_val(rows, "BOSSES"), "2")
	check("row WAVE", _row_val(rows, "WAVE"), "4")
	check("row SHARDS", _row_val(rows, "SHARDS"), "45")
	check("row ESSENCE", _row_val(rows, "ESSENCE"), "+77")
	check("row TIME m:ss", _row_val(rows, "TIME"), "2:05")
	check("row BEST CHAIN", _row_val(rows, "BEST CHAIN"), "17")
	check("row NEW ACHIEVEMENTS", _row_val(rows, "NEW ACHIEVEMENTS"), "2")

	# sparkline point mapping
	check("spark empty -> no points", hud.sparkline_points(Rect2(100, 50, 200, 100), []).size(), 0)
	var one: PackedVector2Array = hud.sparkline_points(Rect2(100, 50, 200, 100), [123])
	check("spark single -> 1 point", one.size(), 1)
	check("spark single x left", one[0].x, 100.0)
	check("spark single y mid", one[0].y, 100.0)
	var flat: PackedVector2Array = hud.sparkline_points(Rect2(100, 50, 200, 100), [500, 500, 500])
	check("spark flat -> mid line", flat[0].y == 100.0 and flat[2].y == 100.0, true)
	var rise: PackedVector2Array = hud.sparkline_points(Rect2(100, 50, 200, 100), [0, 5000])
	check("spark rising first bottom-left", [rise[0].x, rise[0].y], [100.0, 150.0])
	check("spark rising last top-right", [rise[1].x, rise[1].y], [300.0, 50.0])
	var rise_hist: Array = []
	for v in hist1:
		rise_hist.append(int(v))
	var pts1: PackedVector2Array = hud.sparkline_points(Rect2(100, 50, 200, 100), rise_hist)
	check("spark summary hist -> 3 points", pts1.size(), 3)
	check("spark summary newest at score top", pts1[2].y, 50.0)
	check("spark x evenly spaced", pts1[1].x, 200.0)

	# toast timer decays and stops at 0
	var t0: float = main.pb_toast_t
	main._decay_pb_toast(1.0)
	check("pb toast decays by dt", main.pb_toast_t, t0 - 1.0)
	main._decay_pb_toast(999.0)
	check("pb toast floors at 0", main.pb_toast_t, 0.0)
	check("pb toast text stays after decay", main.pb_toast_text.find("NEW PERSONAL BEST") >= 0, true)

	# second run: lower score -> no PB; clears previous record/toast
	rec.run = {"kills_run": 5}
	rec.run_unlocked = []
	main.score = 3000
	main.run_essence = 12
	main.run_seconds = 40
	main._game_over(false)
	var s2: Dictionary = main.last_run_summary
	check("lower run: prev_best 5000", s2.get("prev_best", -1), 5000)
	check("lower run: new_pb false", s2.get("new_pb", true), false)
	check("lower run: margin 0", s2.get("pb_margin", -1), 0)
	check("lower run: last_run_pb false", main.last_run_pb, false)
	check("lower run: hud new_record cleared", hud.new_record, false)
	check("lower run: pb toast cleared", main.pb_toast_t, 0.0)
	check("lower run: pb toast text cleared", main.pb_toast_text, "")
	check("lower run: summary uses new time", s2.get("time", -1), 40)

	# third run: higher score -> PB with margin over 5000
	rec.run = {"kills_run": 30}
	main.score = 6500
	main._game_over(false)
	var s3: Dictionary = main.last_run_summary
	check("higher run: prev_best 5000", s3.get("prev_best", -1), 5000)
	check("higher run: new_pb true", s3.get("new_pb", false), true)
	check("higher run: margin 1500", s3.get("pb_margin", -1), 1500)
	check("higher run: toast names score", main.pb_toast_text.find("6500") >= 0, true)
	check("higher run: toast names margin", main.pb_toast_text.find("+1500") >= 0, true)
	check("higher run: toast armed", main.pb_toast_t > 0.0, true)
	check("higher run: hud new_record true", hud.new_record, true)

	# --- C. live PB crossing toast ----------------------------------------
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	check("start_game loads saved best", main.run_prev_best >= 6500, true)
	check("start_game clears old toast", main.pb_toast_t, 0.0)
	main.run_prev_best = 1000
	main.pb_crossed = false
	main.score = 900
	main.toast_text = ""
	main.register_kill(50, Vector2(300, 300), Color.WHITE)
	check("below PB: score 950", main.score, 950)
	check("below PB: no toast", main.toast_text, "")
	check("below PB: not flagged", main.pb_crossed, false)
	main.score = 990
	main.register_kill(20, Vector2(300, 300), Color.WHITE)
	check("crossing PB: score 1010", main.score, 1010)
	check("crossing PB: flag set", main.pb_crossed, true)
	check("crossing PB: toast shown", main.toast_text.find("NEW PERSONAL BEST") >= 0, true)
	check("crossing PB: toast names score", main.toast_text.find("1010") >= 0, true)
	check("crossing PB: toast timer set", main.toast_t > 0.0, true)
	main.toast_text = ""
	main.score = 1020
	main.register_kill(10, Vector2(300, 300), Color.WHITE)
	check("second crossing: no repeat toast", main.toast_text, "")
	check("score cap const reachable", G.SCORE_CAP > 0, true)

	# --- D. source wiring -------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("main: RUN_HIST_MAX const", msrc.find("const RUN_HIST_MAX := 80") >= 0, true)
	check("main: PB toast dur const", msrc.find("const PB_TOAST_DUR := 3.2") >= 0, true)
	check("main: note sample fn", msrc.find("func _note_run_sample") >= 0, true)
	check("main: play tick helper", msrc.find("func _step_play_tick") >= 0, true)
	check("main: step_game calls play tick", msrc.find("_step_play_tick()") >= 0, true)
	check("main: build summary fn", msrc.find("func _build_run_summary") >= 0, true)
	check("main: gameover builds summary", msrc.find("last_run_summary = _build_run_summary") >= 0, true)
	check("main: gameover clears PB flags", msrc.find("hud.new_record = false") >= 0, true)
	check("main: live PB toast", msrc.find("NEW PERSONAL BEST  %d\" % score") >= 0, true)
	check("main: process decays PB toast", msrc.find("_decay_pb_toast(delta)") >= 0, true)
	check("main: start_game clears hist", msrc.find("score_hist.clear()") >= 0, true)
	check("hud: rows helper", hsrc.find("func run_summary_rows") >= 0, true)
	check("hud: sparkline helper", hsrc.find("func sparkline_points") >= 0, true)
	check("hud: sparkline draw", hsrc.find("func _draw_sparkline") >= 0, true)
	check("hud: summary panel title", hsrc.find("RUN SUMMARY") >= 0, true)
	check("hud: graph title", hsrc.find("SCORE OVER TIME") >= 0, true)
	check("hud: PB toast drawn", hsrc.find("game.pb_toast_t > 0.0 or new_record") >= 0, true)
	check("hud: pb toast text fallback", hsrc.find("NEW PERSONAL BEST  %d\" % game.score") >= 0, true)

	print("RUN SUMMARY FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
