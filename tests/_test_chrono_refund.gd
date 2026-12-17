extends SceneTree
# Tier 1 #10 (2026-12-16) — chrono kill-streak refund + time trails:
#   - Game.CHRONO_KILL_REFUND / CHRONO_KILL_REFUND_TIER + trail constants
#   - chrono_kill_refund(): 0 outside play / chrono off; base 5 + 2.5 per
#     combo tier (combo_mult - 1)
#   - register_kill during bullet-time refunds the drain, clamps at chrono_max,
#     adds to chrono_refund_total; no refund with chrono off or paused
#   - start_game resets the refund stat + trail cadence
#   - time trails: _step_chrono_trails spawns one cyan trail per moving ship /
#     enemy / hostile shot every CHRONO_TRAIL_EVERY steps; none when chrono is
#     off, none for a stationary ship, none for a WaveWall
#   - player ghost_decay() halves during chrono (slower afterimage fade)
#   - source wiring for register_kill, step_game, start_game
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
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
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
			main.spawn_timer = -99999
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func clear_field() -> void:
	for e in main.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()
	for eb in main.enemy_bullets.duplicate():
		if is_instance_valid(eb):
			eb.queue_free()
	main.enemy_bullets.clear()
	for p in main.particles.duplicate():
		if is_instance_valid(p):
			p.queue_free()
	main.particles.clear()

func run_checks() -> void:
	print("=== Tier 1 #10 chrono kill-streak refund + time trails ===")
	var G = root.get_node("Game")
	var p = main.player
	clear_field()
	main.state = "game"
	main.set_particles = true
	main.chrono_on = true
	main.chrono_active = true
	p.invincible = 999999
	p.vel = Vector2.ZERO

	# --- constants ------------------------------------------------------------
	check("CHRONO_KILL_REFUND", G.CHRONO_KILL_REFUND, 5.0)
	check("CHRONO_KILL_REFUND_TIER", G.CHRONO_KILL_REFUND_TIER, 2.5)
	check("CHRONO_TRAIL_EVERY", G.CHRONO_TRAIL_EVERY, 4)
	check("CHRONO_TRAIL_SIZE", G.CHRONO_TRAIL_SIZE, 1.3)
	check("CHRONO_TRAIL_LIFE", G.CHRONO_TRAIL_LIFE, 16)
	check("trail color is cyan-ish", G.CHRONO_TRAIL_COLOR.b > G.CHRONO_TRAIL_COLOR.r, true)

	# --- refund formula -------------------------------------------------------
	main.reset_combo()
	main.chrono_refund_total = 0.0
	check_near("combo 0 -> refund base 5", main.chrono_kill_refund(), 5.0)
	main.combo = 5
	check_near("combo 5 (x2) -> refund 7.5", main.chrono_kill_refund(), 7.5)
	main.combo = 10
	check_near("combo 10 (x3) -> refund 10", main.chrono_kill_refund(), 10.0)
	main.combo = 20
	check_near("combo 20 (x4) -> refund 12.5", main.chrono_kill_refund(), 12.5)
	main.combo = 35
	check_near("combo 35 (x5) -> refund 15", main.chrono_kill_refund(), 15.0)

	# --- no refund when chrono is off or outside play -------------------------
	main.reset_combo()
	main.chrono_active = false
	p.chrono = 100.0
	check_near("chrono off -> refund 0", main.chrono_kill_refund(), 0.0)
	main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check_near("chrono off: meter untouched", p.chrono, 100.0)
	check_near("chrono off: refund stat 0", main.chrono_refund_total, 0.0)
	main.chrono_active = true
	main.state = "paused"
	p.chrono = 100.0
	check_near("paused -> refund 0", main.chrono_kill_refund(), 0.0)
	main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check_near("paused: meter untouched", p.chrono, 100.0)
	main.state = "game"

	# --- live register_kill refunds during chrono -----------------------------
	main.reset_combo()
	main.chrono_refund_total = 0.0
	p.chrono = 100.0
	main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("combo 1 after kill", main.combo, 1)
	check_near("kill 1 (x1): meter +5", p.chrono, 105.0)
	for _i in 3:
		main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check_near("kills 2-4 (x1): meter 120", p.chrono, 120.0)
	main.register_kill(10, Vector2.ZERO, Color.WHITE)   # 5th -> x2
	check("combo 5 -> mult 2", main.combo_mult(), 2)
	check_near("kill 5 (x2): meter +7.5 -> 127.5", p.chrono, 127.5)
	for _i in 5:
		main.register_kill(10, Vector2.ZERO, Color.WHITE)   # 6..10 -> last at x3
	# 6..9 at x2 (+7.5 x4 = 30) and 10 at x3 (+10) -> 127.5 + 40 = 167.5
	check("combo 10 -> mult 3", main.combo_mult(), 3)
	check_near("kills 6-10: meter 167.5", p.chrono, 167.5)
	check_near("refund stat tracks gain", main.chrono_refund_total, 67.5)

	# --- clamp at chrono_max ---------------------------------------------------
	main.reset_combo()
	main.chrono_refund_total = 0.0
	p.chrono = p.chrono_max - 2.0
	main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check_near("clamp at chrono_max", p.chrono, p.chrono_max)
	check_near("refund stat counts actual gain", main.chrono_refund_total, 2.0)

	# --- time trails -----------------------------------------------------------
	clear_field()
	main.reset_combo()
	main.chrono_trail_tick = 0
	p.vel = Vector2(80.0, 0.0)
	main.chrono_active = false
	for _i in 5:
		main._step_chrono_trails()
	check("chrono off: no trails", main.particles.size(), 0)
	check("chrono off: cadence stays 0", main.chrono_trail_tick, 0)
	main.chrono_active = true
	for _i in 3:
		main._step_chrono_trails()
	check("cadence: step 3 has no trail yet", main.particles.size(), 0)
	check("cadence: tick counts 3", main.chrono_trail_tick, 3)
	main._step_chrono_trails()
	check("step 4: one ship trail", main.particles.size(), 1)
	var tr = main.particles[0]
	check("trail is a trail particle", tr.as_trail, true)
	check("trail color = chrono trail color", tr.col, G.CHRONO_TRAIL_COLOR)
	check_near("trail size", tr.size, G.CHRONO_TRAIL_SIZE)
	check("trail life", tr.life, G.CHRONO_TRAIL_LIFE)
	# enemies + hostile shots each leave a trail
	clear_field()
	main.chrono_trail_tick = 0
	main._spawn_of("dart", Vector2(400, 300))
	main.spawn_enemy_bullet(Vector2(500, 300), Vector2.ZERO)
	for _i in 4:
		main._step_chrono_trails()
	check("ship + enemy + shot = 3 trails", main.particles.size(), 3)
	# stationary ship with no enemies/bullets leaves nothing
	clear_field()
	main.chrono_trail_tick = 0
	p.vel = Vector2.ZERO
	for _i in 4:
		main._step_chrono_trails()
	check("stationary + empty field: no trails", main.particles.size(), 0)
	# WaveWall is terrain: no trail even while chrono is on
	clear_field()
	main.chrono_trail_tick = 0
	main._spawn_of("wall", Vector2(300, 300))
	for _i in 4:
		main._step_chrono_trails()
	check("WaveWall skipped: no trails", main.particles.size(), 0)
	clear_field()

	# --- reset on a fresh run --------------------------------------------------
	main.chrono_refund_total = 42.0
	main.chrono_trail_tick = 7
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	main.spawn_timer = -99999
	check("start_game resets refund stat", main.chrono_refund_total, 0.0)
	check("start_game resets trail cadence", main.chrono_trail_tick, 0)

	# --- player ghost decay halves in chrono -----------------------------------
	var P: GDScript = load("res://player.gd")
	var pl = P.new()
	pl.game = main
	main.chrono_active = false
	check_near("ghost decay normal 0.10", pl.ghost_decay(), 0.10)
	main.chrono_active = true
	check_near("ghost decay chrono 0.05", pl.ghost_decay(), 0.05)
	pl.vel = Vector2(100.0, 0.0)
	pl._process(0.016)
	check("ghost spawned while moving", pl.ghosts.size(), 1)
	var a_after_1: float = float(pl.ghosts[0]["a"])
	pl._process(0.016)
	var a_after_2: float = float(pl.ghosts[0]["a"])
	check_near("chrono ghost fades 0.05/frame", a_after_1 - a_after_2, 0.05)
	main.chrono_active = false
	pl._process(0.016)
	var a_after_3: float = float(pl.ghosts[0]["a"])
	check_near("normal ghost fades 0.10/frame", a_after_2 - a_after_3, 0.10)
	pl.game = null
	pl.queue_free()

	# --- source wiring ---------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	check("register_kill calls the refund", msrc.contains("_refund_chrono_on_kill()   # #10: kills during bullet-time give drain back"), true)
	check("step_game steps time trails", msrc.contains("_step_chrono_trails()\n\t# Particles"), true)
	check("start_game resets refund stat", msrc.contains("chrono_refund_total = 0.0   # #10: and the refund stat"), true)
	check("player _process uses ghost_decay()", psrc.contains("var gd := ghost_decay()"), true)

	main.reset_combo()
	main.chrono_active = false
	main.set_tutorial = true
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
