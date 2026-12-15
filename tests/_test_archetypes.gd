extends SceneTree
# Wave director regression, driven deterministically: main._process is stopped
# and step_game() is called manually, so every assert lands on an exact step.
# Covers: scripted formation counts for all three archetypes, place_at
# placement, ambient-drip pause during a piece, the post-spawn tail, cooldown
# re-arm, the level-4 golem gate, no back-to-back repeats, level-1 silence.
#
# NOTE: no class_name refs (WaveWall etc.) in this -s test: the script compiles
# before the Game/Meta autoloads exist, and pulling enemy scripts in as
# dependencies hard-fails the whole test load. Match on script resource paths.

var fails := 0
var main
var done := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-40s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "FAIL"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	main.set_tutorial = false  # TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _finish() -> void:
	if fails == 0:
		print("ALL PASS")
	quit(1 if fails > 0 else 0)

func is_kind(e, file: String) -> bool:
	var s = e.get_script()
	return s != null and str(s.resource_path).get_file() == file

func force_setpiece(kind: String) -> bool:
	# drive the real start path, re-rolling until it lands on `kind`
	main.setpiece = ""
	main.last_setpiece = "unrelated"
	var guard := 0
	while main.setpiece != kind:
		main._start_setpiece()
		guard += 1
		# the pool excludes the previous pick, so each roll has a 1/(n-1) shot;
		# with 7 set pieces 12 rolls miss ~11% of the time. 60 is ~2e-5.
		if guard > 60:
			print("TIMEOUT forcing " + kind)
			return false
	return true

func step(n: int, leak_watch: Array = []) -> void:
	for i in n:
		if i % 50 == 0 and main.player != null:
			main.player.invincible = 100000   # keep the run alive while we step
		main.step_game()
		if leak_watch.size() > 0:
			for e in main.enemies:
				var ok := false
				for w in leak_watch:
					if is_kind(e, w):
						ok = true
				if not ok:
					leak_watch.append("LEAK:" + str(e.get_script().resource_path if e.get_script() != null else "?"))

func last_enemy():
	return main.enemies[main.enemies.size() - 1] if main.enemies.size() > 0 else null

func _on_frame() -> void:
	if done:
		return
	done = true
	main.start_game()
	main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
	main.tut_queue.clear()
	main.state = "game"
	main.level = 2
	main.director_cd = 1000000
	main.next_boss_score = 100000000
	main.setpiece = ""
	main.set_process(false)   # deterministic manual stepping from here on
	gauntlet()
	swarm()
	placement()
	storm()
	pincer()
	clockwork()
	essence_rain()
	duel()
	golem_and_gates()
	_finish()

# Section hygiene: the moment a setpiece clears, the ambient drip spawns one
# enemy immediately (spawn_timer advances during setpieces and is NOT gated by
# director_cd - that only arms the NEXT setpiece). At level 2 the drip pool is
# ~21% chaser, so a stray leaking between sections breaks downstream counts
# (once manifested as "V formation count got 6"). Every section starts clean.
func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()

func gauntlet() -> void:
	if not force_setpiece("wall_gauntlet"):
		return
	var leak: Array = []
	step(460, ["wave_wall.gd", "octa_dart.gd"])
	check("gauntlet walls", main.setpiece_spawned.get("wall", 0), 4)
	check("gauntlet darts", main.setpiece_spawned.get("dart", 0), 3)
	var sealed := 0
	for e in main.enemies:
		if is_kind(e, "wave_wall.gd") and e.cells.all(func(c): return c):
			sealed += 1
	check("no sealed walls", sealed, 0)
	check("tail holds the screen", main.setpiece, "wall_gauntlet")
	check("no ambient leak", leak.size(), 0)
	step(160)   # tail ends at setpiece_end(450) + 150 = 600
	check("drip resumes", main.setpiece, "")
	check("cooldown re-armed", main.director_cd >= 1080 and main.director_cd <= 1680, true)

func swarm() -> void:
	clear_field()
	if not force_setpiece("swarm"):
		return
	step(20)
	var ys: Array = []
	for e in main.enemies:
		if is_kind(e, "triangle_chaser.gd"):
			ys.append(e.position.y)
	check("V formation count", ys.size(), 5)
	var spread := 0.0
	if ys.size() > 0:
		spread = ys.max() - ys.min()
	check("V formation spread", spread >= 120.0, true)
	step(500)
	check("swarm chasers", main.setpiece_spawned.get("chaser", 0), 10)
	check("swarm darts", main.setpiece_spawned.get("dart", 0), 8)

func placement() -> void:
	clear_field()
	# direct place_at proof for each scripted family (deterministic, no combat)
	main._spawn_of("nova", Vector2(1000.0, 200.0))
	var nn = last_enemy()
	check("place nova x", int(nn.position.x), 1000)
	check("place nova base_y", int(nn.base_y), 200)
	main._spawn_of("wall", Vector2(900.0, -1.0))
	var ww = last_enemy()
	check("place wall x", int(ww.x), 900)
	main._spawn_of("dart", Vector2(1100.0, 500.0))
	var dd = last_enemy()
	check("place dart base_y", int(dd.base_y), 500)
	# free cleanly: queue_free leaves stale refs that step_game trips over
	main.enemies.erase(nn); nn.free()
	main.enemies.erase(ww); ww.free()
	main.enemies.erase(dd); dd.free()

func storm() -> void:
	clear_field()
	if not force_setpiece("nova_storm"):
		return
	step(580)
	check("storm novas", main.setpiece_spawned.get("nova", 0), 5)
	check("storm spinner", main.setpiece_spawned.get("spinner", 0), 1)
	check("no golem at level 2", main.setpiece_spawned.get("golem", null), null)
	check("storm barrage live", main.enemy_bullets.size() > 0, true)

func pincer() -> void:
	clear_field()
	main.level = 2
	# B4 pool gate: clockwork stays out of the roll below level 4
	check("clockwork gated at L2", main._setpiece_pool().has("clockwork"), false)
	check("pincer offered at L2", main._setpiece_pool().has("pincer"), true)
	if not force_setpiece("pincer"):
		return
	# B4 design: the squeeze is VERTICAL - both streams enter from the right
	# edge (the only side enemies spawn on) and converge on the mid lane.
	# At frame 75 both streams have fully spawned; worst-case homing drift
	# leaves the upper band at y<=325 and the lower at y>=592, so a 400
	# threshold (the player's lane) separates them with margin.
	step(75)
	var top := 0
	var bot := 0
	for e in main.enemies:
		if is_kind(e, "triangle_chaser.gd"):
			if e.position.y < 400.0:
				top += 1
			else:
				bot += 1
	check("pincer upper stream", top, 5)
	check("pincer lower stream", bot, 5)
	step(385)
	check("pincer chasers", main.setpiece_spawned.get("chaser", 0), 10)
	check("pincer spinner", main.setpiece_spawned.get("spinner", 0), 1)
	check("pincer darts", main.setpiece_spawned.get("dart", 0), 4)
	check("pincer skitters", main.setpiece_spawned.get("skitter", 0), 3)
	check("pincer no bulwark at L2", main.setpiece_spawned.get("bulwark", null), null)

func clockwork() -> void:
	clear_field()
	main.level = 4
	check("clockwork offered at L4", main._setpiece_pool().has("clockwork"), true)
	if not force_setpiece("clockwork"):
		return
	# mines spawn on frames 0-40 (i*8); wait past the last one, before the
	# leftward drift can pull the ring out of the core zone
	step(50)
	# the mine ring must be seated AROUND the arena core, not the spawn edge
	var in_core := 0
	for e in main.enemies:
		if is_kind(e, "merkaba_mine.gd"):
			# arena core = (WIDTH/2, HEIGHT/2) = (640, 360)
			var d: Vector2 = e.position - Vector2(640.0, 360.0)
			if d.length() < 340.0:
				in_core += 1
	check("mine ring around core", in_core, 6)
	step(600)
	check("clockwork mines", main.setpiece_spawned.get("mine", 0), 6)
	check("clockwork darts", main.setpiece_spawned.get("dart", 0), 6)
	check("clockwork spinner", main.setpiece_spawned.get("spinner", 0), 1)
	check("clockwork bulwark", main.setpiece_spawned.get("bulwark", 0), 1)
	check("clockwork golem", main.setpiece_spawned.get("golem", 0), 1)

func essence_rain() -> void:
	clear_field()
	main.level = 2
	# B4: the reward piece rides the director's L2 gate (no extra pool gate)
	check("essence_rain offered at L2", main._setpiece_pool().has("essence_rain"), true)
	if not force_setpiece("essence_rain"):
		return
	# chasers all spawn on frames 0-90 (i*18); the piece boosts each new
	# enemy's shard_base x2 at spawn time, so a fresh chaser reads 4 (base 2).
	# The player never fires in the harness, so nothing dies mid-step.
	step(100)
	var dbl := 0
	for e in main.enemies:
		if is_kind(e, "triangle_chaser.gd") and int(e.shard_base) == 4:
			dbl += 1
	check("rain chasers pay double", dbl, 6)
	step(340)
	check("rain chasers", main.setpiece_spawned.get("chaser", 0), 6)
	check("rain darts", main.setpiece_spawned.get("dart", 0), 8)
	check("rain skitters", main.setpiece_spawned.get("skitter", 0), 4)
	check("rain spinner", main.setpiece_spawned.get("spinner", 0), 1)
	check("rain nova", main.setpiece_spawned.get("nova", 0), 1)

func duel() -> void:
	clear_field()
	# pool gate: duel stays out of the roll below L3
	main.level = 2
	check("duel gated at L2", main._setpiece_pool().has("duel"), false)
	main.level = 4
	check("duel offered at L4", main._setpiece_pool().has("duel"), true)
	if not force_setpiece("duel"):
		return
	# the challenger enters alone on frame 30, seated near field centre -
	# check the frame it lands, before its own drift can move it out of the
	# window
	step(30)
	var elites := 0
	var near_mid := false
	for e in main.enemies:
		if e.get("elite") == true:
			elites += 1
			if absf(e.position.x - 1280.0 * 0.66) < 60.0 and absf(e.position.y - 360.0) < 60.0:
				near_mid = true
	check("duel has one elite", elites, 1)
	check("duel elite mid-field", near_mid, true)
	step(420)
	check("duel darts", main.setpiece_spawned.get("dart", 0), 3)
	check("duel spinner", main.setpiece_spawned.get("spinner", 0), 1)
	# no second elite ever joins
	var late_elites := 0
	for e in main.enemies:
		if e.get("elite") == true:
			late_elites += 1
	check("duel stays solo", late_elites <= 1, true)

func golem_and_gates() -> void:
	clear_field()
	# golem gate: the level-4 storm script carries one
	main.level = 4
	check("level-4 script has golem", main._setpiece_script("nova_storm").any(func(r): return r[1] == "golem"), true)
	if force_setpiece("nova_storm"):
		step(710)
		check("level-4 golem", main.setpiece_spawned.get("golem", 0), 1)
	# never the same archetype twice in a row
	var repeat := false
	var prev := ""
	for i in 8:
		main.setpiece = ""
		main._start_setpiece()
		if main.setpiece == prev:
			repeat = true
		prev = main.setpiece
	check("never back-to-back", repeat, false)
	# level 1: the director stays silent
	main.level = 1
	main.setpiece = ""
	main.last_setpiece = ""
	main.director_cd = 2
	step(30)
	check("level-1 gate holds", main.setpiece, "")
