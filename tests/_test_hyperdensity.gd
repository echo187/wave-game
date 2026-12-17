extends SceneTree
# Tier 2 #19 (2026-12-16) — Hyper density patterns:
#   - Game.HYPER_ECHO_EXTRA 2 / HYPER_ECHO_SPREAD 0.16 / HYPER_ECHO_SPEED 0.88 /
#     HYPER_RING_EVERY 24 / HYPER_RING_COUNT 8 / HYPER_RING_SPEED 0.80
#   - standard mode: spawn_enemy_bullet stays exactly one raw bullet, the
#     hyper shot counter does not move (any difficulty)
#   - hyper mode: every shot = base + 2 flanking echoes at ±0.16 rad, 0.88x
#     speed, same homing/life; stationary shots stay a single bullet
#   - every 24th hyper shot blooms a radial 8-shot ring at 0.80x speed
#   - start_game resets the counter; mode switch back restores single shots
#   - every enemy shooter + boss calls spawn_enemy_bullet (source check), so
#     the hyper layer applies to all of them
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

func check_near(label: String, got: float, want: float, eps: float = 0.001) -> void:
	var ok := absf(got - want) <= eps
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

func _clear_eb() -> void:
	for eb in main.enemy_bullets.duplicate():
		eb.queue_free()
	main.enemy_bullets.clear()

# Fire one hostile shot and return the bullets it added.
func _shoot(vel: Vector2, homing: float = 0.0, life: int = 240) -> Array:
	var before: int = main.enemy_bullets.size()
	main.spawn_enemy_bullet(Vector2(100.0, 100.0), vel, homing, life)
	var out: Array = []
	for i in range(before, main.enemy_bullets.size()):
		out.append(main.enemy_bullets[i])
	return out

func _count_speed(list: Array, spd: float) -> int:
	var n := 0
	for b in list:
		if absf(b.vel.length() - spd) <= 0.01:
			n += 1
	return n

func run_checks() -> void:
	print("=== Tier 2 #19 Hyper density patterns ===")
	var G = root.get_node("Game")
	var om: String = G.mode
	var ooc: bool = G.overclock
	var odiff: String = G.difficulty
	_clear_eb()

	# --- constants ------------------------------------------------------------
	check("HYPER_ECHO_EXTRA", G.HYPER_ECHO_EXTRA, 2)
	check("HYPER_ECHO_SPREAD", G.HYPER_ECHO_SPREAD, 0.16)
	check("HYPER_ECHO_SPEED", G.HYPER_ECHO_SPEED, 0.88)
	check("HYPER_RING_EVERY", G.HYPER_RING_EVERY, 24)
	check("HYPER_RING_COUNT", G.HYPER_RING_COUNT, 8)
	check("HYPER_RING_SPEED", G.HYPER_RING_SPEED, 0.80)

	# --- standard mode: one raw bullet, counter untouched ---------------------
	G.mode = "standard"
	G.overclock = false
	main.hyper_shot_count = 0
	var arr: Array = _shoot(Vector2(-6.0, 2.0), 0.0, 240)
	check("standard: one bullet", arr.size(), 1)
	if arr.size() == 1:
		check("standard: vel unchanged", arr[0].vel, Vector2(-6.0, 2.0))
		check("standard: homing preserved", arr[0].homing, 0.0)
		check("standard: life preserved", arr[0].life, 240)
	check("standard: counter untouched", main.hyper_shot_count, 0)
	_clear_eb()
	G.difficulty = "hard"
	arr = _shoot(Vector2(-6.0, 0.0))
	check("standard+hard: still one bullet", arr.size(), 1)
	G.difficulty = odiff
	_clear_eb()

	# --- hyper mode: echo fan -------------------------------------------------
	G.mode = "hyper"
	G.overclock = false
	main.hyper_shot_count = 0
	arr = _shoot(Vector2(10.0, 0.0), 0.05, 300)
	check("hyper: base + 2 echoes", arr.size(), 3)
	check("hyper: counter 1", main.hyper_shot_count, 1)
	check("hyper: base speed 10 present", _count_speed(arr, 10.0), 1)
	check("hyper: echo speed 8.8 x2", _count_speed(arr, 10.0 * 0.88), 2)
	var angles: Array = []
	var same_homing_life := true
	for b in arr:
		if absf(b.vel.length() - 8.8) <= 0.01:
			angles.append(b.vel.angle())
		if absf(b.homing - 0.05) > 0.0001 or b.life != 300:
			same_homing_life = false
	angles.sort()
	check("hyper: echoes keep homing + life", same_homing_life, true)
	check("hyper: two echo angles", angles.size(), 2)
	if angles.size() == 2:
		check_near("hyper: echo left -0.16", angles[0], -0.16)
		check_near("hyper: echo right +0.16", angles[1], 0.16)
	_clear_eb()

	# --- hyper mode: stationary shot stays one bullet -------------------------
	main.hyper_shot_count = 0
	arr = _shoot(Vector2.ZERO)
	check("hyper zero vel: one bullet", arr.size(), 1)
	check("hyper zero vel: counter 1", main.hyper_shot_count, 1)
	_clear_eb()

	# --- hyper mode: every 24th shot blooms the 8-ring ------------------------
	G.mode = "hyper"
	main.hyper_shot_count = 0
	_clear_eb()
	for _i in 23:
		_shoot(Vector2(10.0, 0.0), 0.0, 300)
	check("23 shots: 69 bullets", main.enemy_bullets.size(), 69)
	check("23 shots: counter 23", main.hyper_shot_count, 23)
	check("before bloom: no ring shots", _count_speed(main.enemy_bullets, 8.0), 0)
	var before24: int = main.enemy_bullets.size()
	var added24: Array = _shoot(Vector2(10.0, 0.0), 0.0, 300)
	check("24th shot: adds 3 + 8", added24.size(), 11)
	check("24th shot: total 80", main.enemy_bullets.size() - before24 + 69, 80)
	check("24th shot: counter 24", main.hyper_shot_count, 24)
	check("24th shot: 8 ring bullets", _count_speed(main.enemy_bullets, 8.0), 8)
	var ring_ok := true
	var ring_seen := {}
	for b in main.enemy_bullets:
		if absf(b.vel.length() - 8.0) <= 0.01:
			var a: float = wrapf(b.vel.angle(), 0.0, TAU)
			if a >= TAU - 0.001:
				a = 0.0
			var k := int(round(a / (TAU / 8.0))) % 8
			ring_seen[k] = true
			if absf(angle_difference(a, TAU * float(k) / 8.0)) > 0.001:
				ring_ok = false
			if b.homing != 0.0:
				ring_ok = false
	check("ring: 8 evenly spaced angles 0..7", ring_seen.size(), 8)
	check("ring: angles exact + homing 0", ring_ok, true)
	var added25: Array = _shoot(Vector2(10.0, 0.0), 0.0, 300)
	check("25th shot: back to 3", added25.size(), 3)
	check("25th shot: counter 25", main.hyper_shot_count, 25)
	check("25th shot: still 8 ring bullets", _count_speed(main.enemy_bullets, 8.0), 8)
	_clear_eb()

	# --- switch back to standard: single bullet again -------------------------
	G.mode = "standard"
	arr = _shoot(Vector2(10.0, 0.0))
	check("back to standard: one bullet", arr.size(), 1)
	check("back to standard: counter frozen", main.hyper_shot_count, 25)
	_clear_eb()

	# --- start_game resets the cadence ----------------------------------------
	main.hyper_shot_count = 13
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	check("start_game resets hyper counter", main.hyper_shot_count, 0)

	# --- source wiring: layer + all shooters route through it -----------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	check("main: mode dispatch", msrc.contains("if Game.mode == \"hyper\":\n\t\t_spawn_hyper_pattern(pos, vel, homing, life)"), true)
	check("main: hyper pattern helper", msrc.contains("func _spawn_hyper_pattern(pos: Vector2, vel: Vector2, homing: float, life: int) -> void:"), true)
	check("main: ring cadence hook", msrc.contains("if hyper_shot_count % Game.HYPER_RING_EVERY == 0:"), true)
	check("main: run reset hook", msrc.contains("hyper_shot_count = 0   # #19: fresh ring-bloom cadence"), true)
	for shooter in ["star_nova.gd", "sniper.gd", "prism_striker.gd", "stella.gd", "boss.gd"]:
		var ssrc := FileAccess.get_file_as_string("res://" + shooter)
		check("shooter routes through spawn_enemy_bullet: " + shooter, ssrc.contains("spawn_enemy_bullet"), true)

	# --- restore shared mode state --------------------------------------------
	G.mode = om
	G.overclock = ooc
	G.difficulty = odiff
	_clear_eb()

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
