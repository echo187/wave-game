extends SceneTree
# Enemy behavior depth regression (G4.1): strafe-burst striker, slow-tank
# bulwark, dodging skitter, the new hexa solid, and the director formations
# that showcase them. Deterministic manual stepping, mirroring the boot
# ritual of _test_archetypes.gd exactly (start_game in _on_frame, state,
# director/boss suppression, set_process(false)).
#
# HANG GUARD: the whole suite runs in ONE _on_frame call. If any step throws,
# the next frame notices `done and not finished` and force-quits, so a
# mid-test exception can never leave the SceneTree running forever.

var fails := 0
var main
var done := false
var finished := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-40s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "FAIL"])

func is_kind(e, file: String) -> bool:
	var s = e.get_script()
	return s != null and str(s.resource_path).get_file() == file

func last_of(file: String):
	for e in main.enemies:
		if is_kind(e, file):
			return e
	return null

func step(n: int) -> void:
	for i in n:
		if i % 50 == 0 and main.player != null:
			main.player.invincible = 100000   # keep the run alive while we step
		main.step_game()

func clear_enemies() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
		main.enemies.erase(e)

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	if done:
		if not finished:
			print("TEST ABORTED mid-run (exception in a step)")
			_finish()
		return
	done = true
	# --- boot ritual, copied from _test_archetypes.gd ---
	main.start_game()
	main.state = "game"
	main.tut_show = ""          # 2026-12-14: start_game opens with the TUT_ASK
	main.tut_queue.clear()      # card and step_game() freezes while it shows
	main.level = 1
	main.director_cd = 1000000        # no ambient spawns during behavior checks
	main.next_boss_score = 100000000
	main.setpiece = ""
	main.set_process(false)
	clear_enemies()

	hexa_solid()
	bulwark()
	striker()
	skitter()
	director_scripts()
	finished = true
	_finish()

func hexa_solid() -> void:
	var gd = load("res://fx3d.gd")
	var d: Dictionary = gd.solid_data("hexa")
	check("hexa verts", d["verts"].size(), 8)
	check("hexa edges", d["edges"].size(), 12)

func bulwark() -> void:
	main._spawn_of("bulwark")
	var bk = last_of("tetra_bulwark.gd")
	check("bulwark spawned", bk != null, true)
	check("bulwark hp (L1)", bk.hp, 98)  # BALANCE2: (12+2*lvl)*7
	check("bulwark drop", bk.drop_type, "health")
	var x0: float = bk.position.x
	step(60)
	var bdx: float = absf(x0 - bk.position.x)
	clear_enemies()
	main._spawn_of("chaser")
	var ch = last_of("triangle_chaser.gd")
	var cx0: float = ch.position.x
	step(60)
	var cdx: float = absf(cx0 - ch.position.x)
	check("bulwark slower than chaser", bdx * 3.0 < cdx, true)
	check("bulwark big hitbox", bk.check_col(bk.position + Vector2(40.0, 0.0)), true)

func striker() -> void:
	clear_enemies()
	main._spawn_of("striker")
	var sk = last_of("prism_striker.gd")
	check("striker spawned", sk != null, true)
	step(140)
	check("striker holds station", sk.position.x >= 1060.0, true)
	check("striker fires burst", sk.shots_fired >= 3, true)
	check("striker strafes", absf(sk.position.y - sk.base_y) > 5.0, true)

func skitter() -> void:
	clear_enemies()
	# clear the striker test's leftover shots: an enemy shot sitting on the lane
	# can pop the dodging bullet (player bolts destroy enemy shots) or collide
	# with it, which made this check flaky ~2/5 runs.
	for eb in main.enemy_bullets.duplicate():
		eb.queue_free()
	main.enemy_bullets.clear()
	for bb in main.bullets.duplicate():
		bb.queue_free()
	main.bullets.clear()
	main._spawn_of("skitter")
	var hk = last_of("hex_skitter.gd")
	check("skitter spawned", hk != null, true)
	check("skitter hp (L1)", hk.hp, 35)  # BALANCE2: (12+2*lvl)*2.5
	main.place_at(hk, Vector2(800.0, 360.0))
	# a player bullet inbound on its lane: the skitter must slip sideways
	var pgd = load("res://projectile.gd")
	var b = pgd.new()
	b.game = main
	b.position = Vector2(950.0, 360.0)
	b.vel = Vector2(-6.0, 0.0)
	main.add_world(b)
	main.bullets.append(b)
	step(20)
	check("skitter dodges", hk.dodges >= 1, true)
	check("skitter slipped off lane", absf(hk.base_y - 360.0) > 5.0, true)

func director_scripts() -> void:
	var sw: Array = main._setpiece_script("swarm")
	check("swarm carries skitter echelon", sw.any(func(r): return r[1] == "skitter"), true)
	var ns: Array = main._setpiece_script("nova_storm")
	check("storm carries striker anchor", ns.any(func(r): return r[1] == "striker"), true)

func _finish() -> void:
	if fails == 0 and finished:
		print("ALL PASS")
	quit(1 if (fails > 0 or not finished) else 0)
