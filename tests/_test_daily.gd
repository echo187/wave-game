extends SceneTree
# Daily seed runs + local ghost replay (2026-12-17) checks:
#   A. DailyRun pure helpers: key/format/seed/step_seed/sample_at pinned
#   B. daily.save persistence: best-score replace, lower-score reject, junk
#      tolerance, newer-ver refusal, 14-day pruning, frame sanitising
#   C. main/hud/world3d: title DAILY row + two-press confirm, deterministic
#      per-step seeding, same-key digest equality + different-day digest,
#      ghost record on gameover, ghost load + world3d mesh show/hide,
#      daily retry keeps the day, normal runs stay non-daily
# Pre-existing user:// .save/.bak/.tmp files are backed up and restored.
# Rec writes go to a temp records file so the real records.save is untouched.

const TEST_REC := "user://records_test_daily.save"

var fails := 0
var f := 0
var main
var DS
var rec
var backups := []
var last_enemy_count := 0

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-54s %s" % [label, "OK" if cond else "**FAIL**"])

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
	DS = load("res://daily_run.gd")
	rec = root.get_node("Rec")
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
	if f == 1:
		main.set_tutorial = false
	if f == 5:
		run_checks()
		print("DAILY FAILS: %d" % fails)
		print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
		if process_frame.is_connected(_on_frame):
			process_frame.disconnect(_on_frame)
		restore_all()
		rec.save_path = "user://records.save"
		quit(0 if fails == 0 else 1)

func _prep() -> void:
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	main.state = "game"

func _remember_clear() -> void:
	if main.daily_mode:
		main.daily_saved = true
	var d := DirAccess.open("user://")
	if d:
		d.remove("daily.save")

func _daily_digest(key: String, steps: int) -> String:
	_remember_clear()
	main.start_daily_run(key)
	_prep()
	for i in steps:
		main.step_game()
	var en: Array = []
	for e in main.enemies:
		en.append("%s:%.3f,%.3f" % [str(e.get("kind")), e.position.x, e.position.y])
	en.sort()
	last_enemy_count = main.enemies.size()
	return "seed=%d tick=%d score=%d lvl=%d lives=%d p=%.3f,%.3f eb=%d en=%s" % [
		main.daily_seed, main.daily_sim_tick, main.score, main.level, main.lives,
		main.player.position.x, main.player.position.y, main.enemy_bullets.size(), ",".join(en)]

func run_checks() -> void:
	print("=== daily seed runs + local ghost replay ===")
	main.set_process(false)
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	var wsrc := FileAccess.get_file_as_string("res://world3d.gd")

	# --- A. pure helpers --------------------------------------------------
	check("key_for_date", DS.key_for_date(2026, 12, 17), "20261217")
	check("format_key", DS.format_key("20261217"), "2026-12-17")
	check("format_key short passthrough", DS.format_key("abc"), "abc")
	check("seed pinned", DS.seed_for_key("20261217"), 72967292)
	check("seed next day pinned", DS.seed_for_key("20261218"), 723873046)
	check("seed stable", DS.seed_for_key("20261217"), DS.seed_for_key("20261217"))
	check_true("seed positive", DS.seed_for_key("20261217") > 0 and DS.seed_for_key("99999999") > 0)
	check("step_seed tick0 pinned", DS.step_seed(72967292, 0), 502617008)
	check("step_seed tick1 pinned", DS.step_seed(72967292, 1), 350018609)
	check_true("step_seed varies by tick", DS.step_seed(123, 0) != DS.step_seed(123, 1))
	check_true("step_seed varies by base", DS.step_seed(123, 0) != DS.step_seed(124, 0))
	check_true("today key 8 digits", DS.today_key().length() == 8)
	var frames0 := [[0.0, 0.0, 0.0], [40.0, 20.0, 1.0], [80.0, 0.0, 2.0]]
	check("sample tick0", str(DS.sample_at(frames0, 0)), str([0.0, 0.0, 0.0]))
	check("sample tick2 midpoint", str(DS.sample_at(frames0, 2)), str([20.0, 10.0, 0.5]))
	check("sample tick4 exact", str(DS.sample_at(frames0, 4)), str([40.0, 20.0, 1.0]))
	check("sample tick8 last", str(DS.sample_at(frames0, 8)), str([80.0, 0.0, 2.0]))
	check("sample tick9 past end", str(DS.sample_at(frames0, 9)), "[]")
	check("sample empty frames", str(DS.sample_at([], 0)), "[]")
	check("sample short frames", str(DS.sample_at([[0.0, 0.0, 0.0]], 0)), "[]")
	check("sample negative tick", str(DS.sample_at(frames0, -1)), "[]")

	# --- B. persistence ---------------------------------------------------
	var store := "user://daily.save"
	check("no ghost initially", DS.ghost_for("20261217").is_empty(), true)
	check_true("record first ghost", DS.record_ghost("20261217", 1200, 4, 30, "merkaba", 72967292, frames0))
	var g = DS.ghost_for("20261217")
	check("ghost score", g.get("score", -1), 1200)
	check("ghost level", g.get("level", -1), 4)
	check("ghost time", g.get("time", -1), 30)
	check("ghost hull", g.get("hull", ""), "merkaba")
	check("ghost seed", g.get("seed", -1), 72967292)
	check("ghost frames", g.get("frames", []).size(), 3)
	check_true("lower score rejected", not DS.record_ghost("20261217", 1199, 9, 99, "sierpinski", 1, frames0))
	check("lower score keeps best", DS.ghost_for("20261217").get("score", -1), 1200)
	check_true("same score shorter rejected", not DS.record_ghost("20261217", 1200, 4, 29, "sierpinski", 1, frames0))
	check_true("same score longer accepted", DS.record_ghost("20261217", 1200, 4, 35, "sierpinski", 1, frames0))
	check("same score updates hull/time", DS.ghost_for("20261217").get("hull", ""), "sierpinski")
	check_true("higher score accepted", DS.record_ghost("20261217", 5000, 7, 12, "octa", 72967292, frames0))
	check("higher score stored", DS.ghost_for("20261217").get("score", -1), 5000)
	# junk tolerance + recovery
	_write(store, "{not json at all")
	check("junk file -> no ghosts", DS.load_ghosts().size(), 0)
	check_true("junk file recovered by record", DS.record_ghost("20261218", 10, 1, 1, "sierpinski", 1, frames0))
	check("recovered ghost present", DS.ghost_for("20261218").get("score", -1), 10)
	# malformed entries are skipped, valid ones kept
	_write(store, "{\"ver\":1,\"ghosts\":{\"bad\":{\"score\":\"x\",\"frames\":[]},\"ok\":{\"score\":5,\"frames\":[[1,2,3]]},\"short\":{\"score\":1,\"frames\":[[1,2]]},\"num\":{\"score\":2,\"frames\":[[1,\"a\",3]]}}}")
	var lg = DS.load_ghosts()
	check("junk entries skipped, valid kept", lg.size(), 1)
	check_true("valid entry survives", lg.has("ok") and not lg.has("bad") and not lg.has("short") and not lg.has("num"))
	# newer version file is frozen, not clobbered
	var future := "{\"ver\":99,\"ghosts\":{\"x\":{\"score\":1,\"frames\":[[0,0,0]]}}}"
	_write(store, future)
	check("newer ver loads empty", DS.load_ghosts().size(), 0)
	check_true("newer ver refuses record", not DS.record_ghost("20261217", 9, 1, 1, "sierpinski", 1, frames0))
	check("newer ver file untouched", FileAccess.get_file_as_string(store), future)
	# keep at most KEEP_DAYS (14), oldest keys pruned
	var d := DirAccess.open("user://")
	if d:
		d.remove("daily.save")
	for i in range(16):
		var k := "202611%02d" % (i + 1)
		DS.record_ghost(k, i + 1, 1, 1, "sierpinski", i, frames0)
	var pruned = DS.load_ghosts()
	check("pruned to KEEP_DAYS", pruned.size(), 14)
	check_true("oldest keys pruned", not pruned.has("20261101") and not pruned.has("20261102"))
	check_true("newest key kept", pruned.has("20261116"))
	# frame sanitiser drops bad rows + caps length
	var bad_frames := [[1.0, 2.0, 3.0], ["x", 1.0, 2.0], [1.0, 2.0], "nope", [4.0, 5.0, 6.0]]
	DS.record_ghost("20261219", 1, 1, 1, "sierpinski", 1, bad_frames)
	check("sanitised frames", DS.ghost_for("20261219").get("frames", []).size(), 2)
	if d:
		d.remove("daily.save")

	# --- C. title + main integration --------------------------------------
	check("title option daily at index 1", main.title_options().find("daily"), 1)
	check_true("hud title daily label", hsrc.find("\"daily\": [\"DAILY RUN\"") >= 0)
	check_true("hud title 11-row layout", hsrc.find("_draw_option_rows(opts, labels, 190.0, 35.0, \"main\")") >= 0)
	check_true("hud daily desc wired", hsrc.find("game.daily_menu_desc()") >= 0)
	check_true("hud gameover daily tag", hsrc.find("DAILY \" + game.daily_date()") >= 0)
	check_true("hud gameplay daily tag", hsrc.find("DAILY %s  \\u00b7  NO GHOST") >= 0)
	check_true("world3d ghost api", wsrc.find("func set_ghost(") >= 0)
	check_true("main title has daily branch", FileAccess.get_file_as_string("res://main.gd").find("\"daily\":\n\t\t\tif confirm_opt == \"daily\"") >= 0)

	var today: String = DS.today_key()
	main.state = "menu"
	main.menu_mode = "main"
	main.menu_index = 0
	main.confirm_opt = ""
	main._select_option("daily")
	check("daily first press arms confirm", main.confirm_opt, "daily")
	check("daily first press stays in menu", main.state, "menu")
	main._select_option("daily")
	check("daily second press starts", main.state, "game")
	check("daily second press mode", main.daily_mode, true)
	check("daily second press key is today", main.daily_key, today)
	check("daily run starts unsaved", main.daily_saved, false)
	check("daily run starts with spawn sample", main.daily_rec_frames.size(), 1)
	check_true("daily menu desc has date", main.daily_menu_desc().find(DS.format_key(today)) >= 0)
	check_true("daily menu desc no ghost yet", main.daily_menu_desc().find("no ghost yet") >= 0)
	# a zero-score ghost still counts as a ghost in the title description
	DS.record_ghost(today, 0, 1, 1, "sierpinski", 1, frames0)
	main._refresh_daily_menu()
	check_true("daily menu desc shows 0 ghost", main.daily_menu_desc().find("ghost best 0") >= 0)
	var du := DirAccess.open("user://")
	if du:
		du.remove("daily.save")
	main._refresh_daily_menu()

	# deterministic daily run, recording, and gameover ghost commit
	main.start_daily_run("20261217")
	_prep()
	check("daily mode on", main.daily_mode, true)
	check("daily key override", main.daily_key, "20261217")
	check("daily date formatted", main.daily_date(), "2026-12-17")
	check("daily seed matches key", main.daily_seed, DS.seed_for_key("20261217"))
	check("daily tick reset", main.daily_sim_tick, 0)
	check("daily no ghost first run", main.daily_ghost_on, false)
	for i in range(9):
		main.step_game()
	check("daily sim tick advances once per step", main.daily_sim_tick, 9)
	check("daily play ticks", main.daily_play_ticks, 9)
	check("daily recorded at 15 Hz", main.daily_rec_frames.size(), 3)
	main.score = 4321
	main.level = 3
	main.run_seconds = 17
	main._game_over(false)
	check("gameover state", main.state, "gameover")
	check("gameover commits ghost", main.daily_saved, true)
	var saved = DS.ghost_for("20261217")
	check("saved ghost score", saved.get("score", -1), 4321)
	check("saved ghost level", saved.get("level", -1), 3)
	check("saved ghost time", saved.get("time", -1), 17)
	check("saved ghost seed", saved.get("seed", -1), main.daily_seed)
	check("saved ghost frames", saved.get("frames", []).size(), 3)

	# second run same day loads the ghost and drives world3d ghost mesh
	main.start_daily_run("20261217")
	_prep()
	check("second daily run ghost active", main.daily_ghost_on, true)
	check("second daily run ghost score", main.daily_ghost_score, 4321)
	check("second daily run ghost frames", main.daily_ghost_frames.size(), 3)
	for i in range(4):
		main.step_game()
	var w3d = main.world3d
	check_true("world3d exists", w3d != null)
	if w3d != null:
		check_true("ghost mesh shown at tick 4", w3d._ghost_mi != null and w3d._ghost_mi.visible)
		check_true("ghost mesh has geometry", w3d._ghost_mi != null and w3d._ghost_mi.mesh != null)
		check("ghost hull tracked", w3d._ghost_hull, main.daily_ghost_hull)
		for i in range(4):
			main.step_game()
		check_true("ghost visible at last sample tick 8", w3d._ghost_mi.visible)
		main.step_game()
		check_true("ghost hidden after ghost ends", not w3d._ghost_mi.visible)
		w3d.set_ghost("merkaba", Vector2(120.0, 80.0), 0.5, true)
		check_true("ghost hull swap visible", w3d._ghost_mi.visible and w3d._ghost_hull == "merkaba")
		w3d.set_ghost("", Vector2.ZERO, 0.0, false)
		check_true("ghost off hides", not w3d._ghost_mi.visible)

	# retry from a daily gameover keeps the same day
	main.score = 100
	main._game_over(false)
	main.confirm_opt = ""
	main.state = "gameover"
	main._retry_run()
	check("daily retry stays daily", main.daily_mode, true)
	check("daily retry keeps key", main.daily_key, "20261217")

	# same key + same inputs = same fixed-step sim; another day differs
	var d1 := _daily_digest("20261217", 180)
	var e1 := last_enemy_count
	var d2 := _daily_digest("20261217", 180)
	var d3 := _daily_digest("20261218", 180)
	check_true("daily run spawned enemies", e1 > 0)
	check_true("same key digest identical", d1 == d2)
	check_true("different day digest differs", d3 != d1)
	check("digest day seed matches key", main.daily_seed, DS.seed_for_key("20261218"))

	# normal run is not daily and does not seed the sim or record frames
	main.start_game()
	_prep()
	check("normal run daily off", main.daily_mode, false)
	check("normal run key empty", main.daily_key, "")
	check("normal run no recording", main.daily_rec_frames.is_empty(), true)
	check("normal run ghost off", main.daily_ghost_on, false)
	for i in range(3):
		main.step_game()
	check("normal run does not advance daily tick", main.daily_sim_tick, 0)
	check("normal run keeps no samples", main.daily_rec_frames.is_empty(), true)
	if w3d != null:
		check_true("normal run hides ghost", w3d._ghost_mi == null or not w3d._ghost_mi.visible)
