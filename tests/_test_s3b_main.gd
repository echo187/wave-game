extends SceneTree
# ROADMAP §3b deferred v2 main/hud/meta integration checks (2026-12-17):
#   N1(c) skill-adaptive heat hook, N1(d) boss phase-3 c-theme wiring
#   N2 v2 essence-fed forced fallen visit + crown meta + tell phase FX
#   N9 v2 hull trait shield bonus in Meta.recompute + mid-run hull swap (F6)
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_FLOAT, TYPE_INT] and typeof(want) in [TYPE_FLOAT, TYPE_INT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-20s want %-20s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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

func _vcount(mesh) -> int:
	return mesh.surface_get_array_len(0) if mesh else -1

func _initialize() -> void:
	_snapshot_all()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 4:
		run_checks()
		restore_all()
		print("S3B MAIN FAILS: %d" % fails)
		print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
		if process_frame.is_connected(_on_frame):
			process_frame.disconnect(_on_frame)
		quit(0 if fails == 0 else 1)

func run_checks() -> void:
	print("=== §3b v2 main integration (N1/N2/N9) ===")
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	var meta = root.get_node("Meta")
	var w3d = main.world3d
	check_true("world3d exists", w3d != null)

	# --- N1(c)/(d) source + live hooks ------------------------------------
	check_true("main heat hook uses heat_step_skill", msrc.find("heat_step_skill(heat_level, want, delta, skill)") >= 0)
	check_true("main heat hook uses heat_volume_db", msrc.find("heat_volume_db(heat_level, skill)") >= 0)
	check_true("main boss phase uses v2 tracks", msrc.find("boss_track_path(boss_music_idx, phase)") >= 0 and msrc.find("boss_track_path_fallback(boss_music_idx, phase)") >= 0)
	main.boss_music_idx = 1
	main.music_on = true
	main.boss_phase_music(3)
	var M = load("res://music.gd")
	var cst = M.load_wav("res://assets/music/boss_1_c.wav")
	var got_c := false
	for pl in [main.music_boss_a, main.music_boss_b]:
		if pl != null and pl.stream != null and cst != null:
			if pl.stream.data == cst.data:
				got_c = true
	check_true("boss phase 3 loads boss_1_c.wav", got_c)
	main.stop_boss_music()
	main.boss_phase_kick = 0.0
	main.sfx_duck_left = 0.0
	main.sfx_duck_db = 0.0

	# --- N9 v2 start state + hull swap require a live run ----------------
	var old_hull: String = meta.ship_hull
	meta.ship_hull = "sierpinski"
	main.start_game()
	check("start: sierpinski hull", main.player.hull, "sierpinski")
	var sm0: int = main.player.shield_max
	var pm0: int = main.player.proj_max
	var dmg0: float = main.player.dmg_mult()
	var spd0: float = main.player.speed_mult()

	# N1(c) skill floor: high combo/lives raises heat even when the field clears
	main.combo = 12
	main.lives = 3
	main.enemies.clear()
	main.heat_level = 0.0
	main._update_music_heat(0.1)
	check_true("skill floor lifts heat on a calm field", main.heat_level > 0.0)
	check_true("current_skill reads live combo/lives", main._music_dir().current_skill() > 0.0)
	main.combo = 0
	main.heat_level = 0.0

	# --- N2 v2 essence feeding -> forced fallen visit ---------------------
	main.fallen_bosses = [2]
	main.fallen_feed = 55.0
	main.level = 7
	var sh = load("res://essence_shard.gd").new()
	sh.value = 20
	sh.position = Vector2(400.0, 300.0)
	main._collect_shard(sh, false)
	check("essence feeding clamps at 60", main.fallen_feed, 60.0)
	var before: int = main.enemies.size()
	main.spawn_enemy()
	check("forced visit spawns an enemy", main.enemies.size() - before, 1)
	var fe = main.enemies[main.enemies.size() - 1]
	check_true("forced visit is a fallen champion", fe.get("boss_name") != null and fe.get("elite") == true)
	check("feeding consumed", main.fallen_feed, 0.0)
	check_true("fallen crown meta set before add_world", fe.has_meta("fallen_crown") and bool(fe.get_meta("fallen_crown")))
	if w3d != null:
		check_true("world3d crown rig attached", w3d.has_fallen_crown(fe))
	check_true("fallen champion starts in tell phase", fe.has_method("is_tell_phase") and fe.is_tell_phase())
	var tl0: float = float(fe.tell_left)
	var tx0: float = fe.position.x
	fe.update(main.player.position)
	check_true("tell phase ticks down on fixed step", float(fe.tell_left) < tl0)
	check_true("tell slides edge spawn inward", fe.position.x < tx0)
	for _i in 120:
		if not is_instance_valid(fe) or not fe.is_tell_phase():
			break
		fe.update(main.player.position)
	check_true("tell phase ends into fight", is_instance_valid(fe) and not fe.is_tell_phase())

	# --- N9 v2 mid-run hull swap (F6 API) ---------------------------------
	check_true("swap to merkaba returns true", main.swap_ship_hull("merkaba"))
	check("hull is merkaba", main.player.hull, "merkaba")
	check("meta ship_hull follows swap", meta.ship_hull, "merkaba")
	check("hull_swaps counted", main.hull_swaps, 1)
	check_true("merkaba speed mult raised", main.player.speed_mult() > spd0)
	var pmi = w3d._ents.get(main.player) if w3d != null else null
	check_true("proxy rebuilt after swap", pmi != null)
	if pmi != null:
		check("proxy mesh is merkaba", _vcount(pmi.mesh), _vcount(w3d._ship_mesh("merkaba")))
	check_true("same-hull swap rejected", not main.swap_ship_hull("merkaba"))
	check_true("junk hull swap rejected", not main.swap_ship_hull("nope"))
	check("hull stays merkaba after rejects", main.player.hull, "merkaba")
	check_true("swap to stellated returns true", main.swap_ship_hull("stellated"))
	check("hull is stellated", main.player.hull, "stellated")
	check("stellated shield_max -1", main.player.shield_max, maxi(1, sm0 - 1))
	check("stellated proj_max -1", main.player.proj_max, maxi(2, pm0 - 1))
	check_true("stellated damage mult raised", main.player.dmg_mult() > dmg0)
	check_true("shield_hp clamped to new max", main.player.shield_hp <= main.player.shield_max)
	check_true("cycle wraps stellated -> sierpinski", main.cycle_ship_hull())
	check("cycle back to sierpinski", main.player.hull, "sierpinski")
	# apply_to_player order: start a run with THORN selected -> recompute sees it
	meta.ship_hull = "stellated"
	main.start_game()
	check("run start: stellated hull", main.player.hull, "stellated")
	check("run start: THORN shield trait in recompute", main.player.shield_max, maxi(1, sm0 - 1))
	check_true("hud hull picker shows trait summary", hsrc.find("Game.hull_trait_summary") >= 0)
	check_true("F6 mid-run hull key bound", msrc.find("KEY_F6") >= 0 and msrc.find("cycle_ship_hull()") >= 0)
	meta.ship_hull = old_hull
