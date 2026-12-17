extends SceneTree
# Tier 2 #17 (2026-12-16) — soft dynamic difficulty band + pacing debug overlay:
#   - Game.DDA_MIN 0.90 / DDA_MAX 1.10 / DDA_KILL_STEP 25 / DDA_RISE 0.01 /
#     DDA_BOSS_RISE 0.03 / DDA_LIFE_DROP 0.06
#   - band starts at 1.0 each run (start_game reset), rises every 25 kills and
#     on boss kills, drops on a lost life, clamps inside [MIN, MAX]
#   - spawn_interval_steps() folds the band in (higher band = faster spawns);
#     _spawn_of enemy hp folds dda_hp_mult() in (higher band = tougher regulars)
#   - hooks: register_kill -> _dda_note_kill, _lose_life -> _dda_note_life_lost,
#     both boss death blocks -> _dda_note_boss_kill (live step_game check)
#   - pacing debug overlay: toggle_pacing_debug, F3 input handling, read-only
#     lines from pacing_debug_lines(), HUD _draw_pacing_debug() wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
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
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func _spawn_chaser():
	var n0: int = main.enemies.size()
	main._spawn_of("chaser", Vector2(-1.0, -1.0))
	if main.enemies.size() == n0:
		return null
	var e = main.enemies[main.enemies.size() - 1]
	main.enemies.erase(e)
	return e

func _clear_tut() -> void:
	main.tut_show = ""
	main.tut_queue.clear()

func run_checks() -> void:
	print("=== Tier 2 #17 soft DDA band + pacing debug overlay ===")
	var G = root.get_node("Game")
	main.set_process(false)
	main.music_on = false
	main.director_cd = 100000000
	main.player.invuln = 100000

	# --- constants ------------------------------------------------------------
	check("DDA_MIN", G.DDA_MIN, 0.90)
	check("DDA_MAX", G.DDA_MAX, 1.10)
	check("DDA_KILL_STEP", G.DDA_KILL_STEP, 25)
	check("DDA_RISE", G.DDA_RISE, 0.01)
	check("DDA_BOSS_RISE", G.DDA_BOSS_RISE, 0.03)
	check("DDA_LIFE_DROP", G.DDA_LIFE_DROP, 0.06)

	# --- fresh run state + neutral band ---------------------------------------
	check("fresh: dda 1.0", main.dda_rating, 1.0)
	check("fresh: kill count 0", main.dda_kill_count, 0)
	check("fresh: hp mult 1.0", main.dda_hp_mult(), 1.0)
	check("fresh: spawn mult 1.0", main.dda_spawn_mult(), 1.0)
	check("fresh: pacing debug off", main.pacing_debug, false)
	check("fresh: level 1", main.level, 1)

	# --- spawn interval baseline + band effect --------------------------------
	main.level = 1
	main._dda_reset()
	var base_int: int = int(float(maxi(80, 140 - main.level * 6)) * G.total_mult("spawn_rate"))
	check("interval neutral L1", main.spawn_interval_steps(), base_int)
	main.level = 10
	main._dda_reset()
	check("interval neutral L10", main.spawn_interval_steps(), int(float(maxi(80, 140 - 60)) * G.total_mult("spawn_rate")))
	main.level = 1
	main.dda_rating = 1.10
	var hi_int: int = main.spawn_interval_steps()
	check("interval hi = base / 1.10", hi_int, int(float(maxi(80, 140 - 6)) * G.total_mult("spawn_rate") / 1.10))
	main.dda_rating = 0.90
	var lo_int: int = main.spawn_interval_steps()
	check("interval lo = base / 0.90", lo_int, int(float(maxi(80, 140 - 6)) * G.total_mult("spawn_rate") / 0.90))
	check("higher band = faster spawns", hi_int < base_int, true)
	check("lower band = slower spawns", lo_int > base_int, true)
	check("interval never below 1", main.spawn_interval_steps() >= 1, true)

	# --- band movement: kills / boss / life -----------------------------------
	main._dda_reset()
	for _i in 24:
		main._dda_note_kill()
	check("24 kills: still 1.0", main.dda_rating, 1.0)
	check("24 kills: count 24", main.dda_kill_count, 24)
	main._dda_note_kill()
	check("25th kill: 1.01", main.dda_rating, 1.01)
	check("25th kill: count 25", main.dda_kill_count, 25)
	for _i in 300:
		main._dda_note_kill()
	check("kills clamp at DDA_MAX", main.dda_rating, G.DDA_MAX)
	check("hp mult at max", main.dda_hp_mult(), G.DDA_MAX)
	check("spawn mult at max", main.dda_spawn_mult(), G.DDA_MAX)
	main._dda_note_life_lost()
	check("life lost: 1.10 -> 1.04", main.dda_rating, 1.04)
	for _i in 10:
		main._dda_note_life_lost()
	check("life loss clamps at DDA_MIN", main.dda_rating, G.DDA_MIN)
	main._dda_reset()
	main._dda_note_boss_kill()
	check("boss kill: 1.0 -> 1.03", main.dda_rating, 1.03)
	for _i in 10:
		main._dda_note_boss_kill()
	check("boss kills clamp at DDA_MAX", main.dda_rating, G.DDA_MAX)

	# --- enemy hp folds the band in -------------------------------------------
	main._dda_reset()
	main.level = 1
	main.player.level = 61   # chaser hp 21 here, so ±10% is visible above rounding
	main.state = "game"
	_clear_tut()
	var e0 = _spawn_chaser()
	check("plain chaser spawned", e0 != null, true)
	if e0 != null:
		var hp0: int = e0.hp
		e0.queue_free()
		main.dda_rating = 1.10
		var e_hi = _spawn_chaser()
		if e_hi != null:
			var hp_hi: int = e_hi.hp
			check("dda 1.10: chaser hp rises", hp_hi > hp0, true)
			check("dda 1.10: hp within 1 of ceil(hp0*1.1)", absi(hp_hi - int(ceil(float(hp0) * 1.10))) <= 1, true)
			e_hi.queue_free()
		else:
			check("dda hi chaser spawned", false, true)
		main.dda_rating = 0.90
		var e_lo = _spawn_chaser()
		if e_lo != null:
			var hp_lo: int = e_lo.hp
			check("dda 0.90: chaser hp drops", hp_lo < hp0, true)
			check("dda 0.90: hp within 1 of ceil(hp0*0.9)", absi(hp_lo - int(ceil(float(hp0) * 0.90))) <= 1, true)
			e_lo.queue_free()
		else:
			check("dda lo chaser spawned", false, true)
	main._dda_reset()

	# --- start_game resets the band -------------------------------------------
	main.dda_rating = 1.10
	main.dda_kill_count = 24
	main.start_game()
	main.state = "game"
	_clear_tut()
	main.music_on = false
	main.player.invuln = 100000
	check("start_game resets dda", main.dda_rating, 1.0)
	check("start_game resets kill count", main.dda_kill_count, 0)

	# --- register_kill / _lose_life hooks -------------------------------------
	main.dda_kill_count = 24
	main.dda_rating = 1.0
	main.register_kill(10, Vector2(100.0, 100.0), Color.WHITE)
	check("register_kill nudges the band", main.dda_rating, 1.01)
	check("register_kill counts the kill", main.dda_kill_count, 25)
	main.lives = 3
	main.dda_rating = 1.0
	main._lose_life()
	check("_lose_life drops the band", main.dda_rating, 0.94)
	check("_lose_life spends a life", main.lives, 2)

	# --- boss death hook (live step_game) -------------------------------------
	main.start_game()
	main.state = "game"
	_clear_tut()
	main.music_on = false
	main.director_cd = 100000000
	main.player.invuln = 100000
	main.score = main.next_boss_score + 1.0
	main.step_game()
	check("boss spawned for hook test", main.boss != null, true)
	if main.boss != null:
		main.dda_rating = 1.0
		main.dda_kill_count = 0
		main.boss.active = false
		main.step_game()
		check("boss death nudges the band", main.dda_rating, 1.03)
		check("boss death counts one kill", main.dda_kill_count, 1)
		main.boss = null
	main.boss = null
	main.boss2 = null

	# --- pacing debug overlay -------------------------------------------------
	main.start_game()
	main.state = "game"
	_clear_tut()
	main.music_on = false
	main.director_cd = 1234
	main.dda_rating = 1.0
	main.dda_kill_count = 0
	main.pacing_debug = false
	main.toggle_pacing_debug()
	check("toggle_pacing_debug on", main.pacing_debug, true)
	main.toggle_pacing_debug()
	check("toggle_pacing_debug off", main.pacing_debug, false)
	main.pacing_debug = true
	var lines: Array = main.pacing_debug_lines()
	check("overlay has >= 5 lines", lines.size() >= 5, true)
	check("overlay title has PACING", str(lines[0]).contains("PACING DEBUG"), true)
	var blob := ""
	for ln in lines:
		blob += str(ln) + "\n"
	check("overlay shows wave/score/next boss", blob.contains("wave ") and blob.contains("score ") and blob.contains("next boss in "), true)
	check("overlay shows field counts", blob.contains("enemies ") and blob.contains("shots ") and blob.contains("lives "), true)
	check("overlay shows dda + interval", blob.contains("dda 1.00") and blob.contains("interval "), true)
	check("overlay shows director + world speed", blob.contains("director 1234") and blob.contains("world x"), true)
	# F3 key handling: press toggles, echo does not
	var ev := InputEventKey.new()
	ev.keycode = KEY_F3
	ev.pressed = true
	ev.echo = false
	main.pacing_debug = false
	main._unhandled_input(ev)
	check("F3 press toggles overlay on", main.pacing_debug, true)
	var ev_echo := InputEventKey.new()
	ev_echo.keycode = KEY_F3
	ev_echo.pressed = true
	ev_echo.echo = true
	main._unhandled_input(ev_echo)
	check("F3 echo does not toggle", main.pacing_debug, true)
	var ev2 := InputEventKey.new()
	ev2.keycode = KEY_F3
	ev2.pressed = true
	ev2.echo = false
	main._unhandled_input(ev2)
	check("F3 press toggles overlay off", main.pacing_debug, false)

	# --- source wiring --------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("main: spawn code uses spawn_interval_steps()", msrc.contains("var spawn_interval := spawn_interval_steps()   # #17: DDA folds in"), true)
	check("main: escort code uses spawn_interval_steps()", msrc.contains("var escort_interval := spawn_interval_steps() * 3   # #17: DDA folds in"), true)
	check("main: enemy hp folds dda_hp_mult()", msrc.contains("Game.total_mult(\"enemy_hp\") * dda_hp_mult()"), true)
	check("main: register_kill hook", msrc.contains("_dda_note_kill()   # #17: kills nudge the difficulty band up"), true)
	check("main: _lose_life hook", msrc.contains("_dda_note_life_lost()   # #17: a lost life eases the band down"), true)
	check("main: two boss death hooks", msrc.count("_dda_note_boss_kill()   # #17") == 2, true)
	check("main: start_game reset hook", msrc.contains("_dda_reset()   # #17: every run starts in the neutral band"), true)
	check("main: F3 handled", msrc.contains("ka.keycode == KEY_F3"), true)
	check("hud: draws pacing overlay", hsrc.contains("_draw_pacing_debug()"), true)
	check("hud: reads pacing lines", hsrc.contains("game.pacing_debug_lines()"), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
