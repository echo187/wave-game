extends SceneTree
# B1 (powerup rarity tiers) + B3 (archetypes 8-10) regression, headless.
# Mirrors _test_archetypes.gd: main._process is stopped and step_game() is
# driven manually so every assert lands on an exact frame.
# Covers: tier table + mult() clamping, _roll_tier distribution/limits,
# _spawn_drop tier stamping, tier-scaled collection grants (with caps),
# ambient-pool level gates and weights for orbiter/sniper/decoy/splitter,
# _spawn_of wiring, and per-archetype behaviour: orbiter spiral, sniper
# charge/fire cadence, splitter drift + hp, splinter homing + burnout,
# decoy lure emission (cap 3, fake shards) and the no-essence collect path.
#
# NOTE: no class_name refs at parse time (script compiles before autoloads);
# enemy/powerup scripts load via res:// paths at runtime.

var fails := 0
var main
var done := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "FAIL"])

func rng_check(label: String, v, lo, hi) -> void:
	var ok := float(v) >= float(lo) and float(v) <= float(hi)
	if not ok:
		fails += 1
	print("%-44s got %-10s in [%s..%s] %s" % [label, v, lo, hi, "OK" if ok else "FAIL"])

func yes(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-44s %s" % [label, "OK" if cond else "FAIL"])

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

func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free(); main.enemies.erase(e)
	for p in main.powerups.duplicate():
		p.queue_free(); main.powerups.erase(p)
	for s in main.shards.duplicate():
		s.queue_free(); main.shards.erase(s)
	for b in main.enemy_bullets.duplicate():
		b.queue_free(); main.enemy_bullets.erase(b)

func free_node(n) -> void:
	if n != null and is_instance_valid(n):
		n.free()

func step(n: int) -> void:
	for i in n:
		main.step_game()

func _on_frame() -> void:
	if done:
		return
	done = true
	seed(20261213)
	main.start_game()
	main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
	main.tut_queue.clear()
	main.state = "game"
	main.set_process(false)   # deterministic manual stepping from here on
	main.director_cd = 1000000
	main.next_boss_score = 100000000
	main.setpiece = ""

	tier_table()
	tier_rolls()
	tier_spawn_and_grant()
	pool_gates()
	spawn_of_wiring()
	orbiter_behaviour()
	sniper_behaviour()
	splitter_behaviour()
	splinter_behaviour()
	decoy_behaviour()
	fake_shard_collect()
	world3d_proxies()
	clear_field()
	_finish()

# ---------------------------------------------------------------- B1: table

func tier_table() -> void:
	var PU = load("res://powerup.gd")
	var pu = PU.new()
	check("TIER_MULT", str(PU.TIER_MULT), "[1, 2, 3, 5]")
	check("TIER_NAME size", PU.TIER_NAME.size(), 4)
	check("TIER_COL size", PU.TIER_COL.size(), 4)
	pu.type = "shield"
	for t in [0, 1, 2, 3]:
		pu.tier = t
		check("mult tier %d" % t, pu.mult(), PU.TIER_MULT[t])
	pu.tier = 9
	check("mult clamps high", pu.mult(), 5)
	pu.tier = -2
	check("mult clamps low", pu.mult(), 1)
	# 3-D tint shifts with tier
	pu.tier = 0
	var c0: Color = pu.entity_visual()["col"]
	pu.tier = 3
	var c3: Color = pu.entity_visual()["col"]
	yes("tier tints visual", c0 != c3)
	free_node(pu)

# ------------------------------------------------------------ B1: rolls

func tier_rolls() -> void:
	var counts := {}
	for i in 6000:
		var t = main._roll_tier(0.0)
		counts[t] = counts.get(t, 0) + 1
	yes("no epic at 0%", counts.get(3, 0) == 0)
	rng_check("rare ~8%", counts.get(2, 0), 360, 600)     # 480 +/- ~25%
	rng_check("uncommon ~22%", counts.get(1, 0), 1050, 1590)
	rng_check("common rest", counts.get(0, 0), 3800, 5500)
	var all_epic := true
	for i in 60:
		if main._roll_tier(100.0) != 3:
			all_epic = false
	yes("epic 100% -> always epic", all_epic)
	var ep := 0
	for i in 3000:
		if main._roll_tier(50.0) == 3:
			ep += 1
	rng_check("epic ~50% when passed 50", ep, 1350, 1650)

# -------------------------------------------------- B1: spawn + collection

func tier_spawn_and_grant() -> void:
	clear_field()
	main._spawn_drop("shield", Vector2(200.0, 200.0), 2)
	var pu = main.powerups[main.powerups.size() - 1]
	check("_spawn_drop stamps tier", pu.tier, 2)
	check("stamped mult", pu.mult(), 3)
	pu.queue_free(); main.powerups.erase(pu)

	# stamina tier-1: full refill + chrono top-up of 24 * (m-1) = 24
	main.player.chrono = 0.0
	main.player.stamina = 0.0
	main._spawn_drop("stamina", main.player.position, 1)
	step(1)
	check("tier stamina refills", main.player.stamina >= main.player.stamina_max - 0.5, true)
	yes("tier stamina adds chrono", main.player.chrono >= 20.0)

	# invincible: tier 0 banks 300, tier 3 banks 300*5 capped at 1500.
	# (maxi() means the big one must be tested second.)
	clear_field()
	main.player.invincible = 0
	main._spawn_drop("invincible", main.player.position, 0)
	step(1)
	rng_check("tier0 invincible ~300", main.player.invincible, 250, 305)
	main._spawn_drop("invincible", main.player.position, 3)
	step(1)
	yes("tier3 invincible hits 1500 cap", main.player.invincible >= 1400)

# ------------------------------------------------------------ B3: pools

func pool_gates() -> void:
	var saved_bg = main.bg
	main.bg = null   # strip regional bias so weights read exact
	var lv0 = main.level
	for lvl in [2, 3, 4, 5]:
		main.level = lvl
		var pool: Array = main.ambient_pool()
		var has := {}
		for entry in pool:
			has[entry[0]] = float(entry[1])
		match lvl:
			2:
				yes("L2 no orbiter", not has.has("orbiter"))
				yes("L2 no sniper/decoy/splitter",
						not has.has("sniper") and not has.has("decoy") and not has.has("splitter"))
			3:
				rng_check("L3 orbiter weight", has.get("orbiter", -1.0), 2.0, 2.0)
				yes("L3 no sniper/decoy/splitter",
						not has.has("sniper") and not has.has("decoy") and not has.has("splitter"))
			4:
				rng_check("L4 sniper weight", has.get("sniper", -1.0), 1.5, 1.5)
				rng_check("L4 decoy weight", has.get("decoy", -1.0), 1.5, 1.5)
				yes("L4 no splitter", not has.has("splitter"))
			5:
				rng_check("L5 splitter weight", has.get("splitter", -1.0), 1.0, 1.0)
	main.level = lv0
	main.bg = saved_bg

# --------------------------------------------------------- B3: spawn wiring

func spawn_of_wiring() -> void:
	clear_field()
	var expect := {"orbiter": "orbiter.gd", "sniper": "sniper.gd",
			"splitter": "splitter.gd", "decoy": "decoy.gd"}
	for kind in expect.keys():
		main._spawn_of(kind, Vector2(600.0, 300.0))
		var e = last_enemy()
		yes("spawn " + kind, is_kind(e, expect[kind]))
		if is_kind(e, expect[kind]):
			check(kind + " placed", str(e.position), "(600.0, 300.0)")
			var s = e.get_script()
			e.free()
			main.enemies.erase(e)
	clear_field()

func last_enemy():
	return main.enemies[main.enemies.size() - 1] if main.enemies.size() > 0 else null

# -------------------------------------------------------- B3: orbiter unit

func orbiter_behaviour() -> void:
	var OS = load("res://orbiter.gd")
	var o = OS.new()
	o.setup(1)
	check("orbiter hp L1", o.hp, 28)  # BALANCE2: (12+2*lvl)*2
	o.position = Vector2(700.0, 300.0)
	var target := Vector2(400.0, 300.0)
	var guard := 0
	while o.state == "enter" and guard < 300:
		o.update(target); guard += 1
	check("orbiter locks on", o.state, "orbit")
	rng_check("orbit radius sane", o.radius, 80.0, 170.0)
	check("orbit ttl armed", o.ttl, 420)
	var r0 = o.radius
	for i in 60:
		o.update(target)
	yes("orbit spirals inward", o.radius < r0)
	yes("orbit respects floor", o.radius >= 60.0)
	guard = 0
	while o.state == "orbit" and guard < 600:
		o.update(target); guard += 1
	check("orbit window expires", o.state, "exit")
	guard = 0
	while o.active and guard < 600:
		o.update(target); guard += 1
	yes("orbiter peels off", not o.active)
	# two hits kill it at L1
	var o2 = OS.new()
	o2.position = Vector2(500.0, 300.0)
	var b = o2.position
	o2.check_hit(b); o2.check_hit(b)
	yes("orbiter dies in 2", not o2.active)
	free_node(o); free_node(o2)

# -------------------------------------------------------- B3: sniper unit

func sniper_behaviour() -> void:
	var SS = load("res://sniper.gd")
	var s = SS.new()
	s.setup(1)
	check("sniper hp L1", s.hp, 42)  # BALANCE2: (12+2*lvl)*3
	check("charge frames", SS.CHARGE_FRAMES, 90)
	s.game = null   # orphaned: _fire() must bail to exit, no crash
	s.position = Vector2(1340.0, 300.0)
	var guard := 0
	while s.state == "enter" and guard < 300:
		s.update(Vector2(400.0, 300.0)); guard += 1
	check("sniper holds station", s.state, "aim")
	check("charge armed", s.charge, 90)
	for i in 91:
		s.update(Vector2(400.0, 300.0))
	check("orphan fire bails out", s.state, "exit")
	check("orphan fired nothing", s.shots_fired, 0)

	# with a game back-ref: one charge -> one aimed bullet, then reposition
	var s2 = SS.new()
	s2.game = main
	s2.position = Vector2(1181.0, 300.0)
	s2.update(Vector2(400.0, 300.0))          # enter -> aim
	check("s2 aiming", s2.state, "aim")
	s2.charge = 1
	var nb = main.enemy_bullets.size()
	s2.update(Vector2(400.0, 300.0))          # fire #1
	check("bullet spawned", main.enemy_bullets.size() - nb, 1)
	check("shots_fired", s2.shots_fired, 1)
	check("shots remaining", s2.shots, 2)
	check("repositions between shots", s2.state, "hold")
	for b in main.enemy_bullets.duplicate():
		if is_kind(b, "enemy_bullet.gd"):
			b.queue_free(); main.enemy_bullets.erase(b)
	free_node(s); free_node(s2)

# ------------------------------------------------------- B3: splitter unit

func splitter_behaviour() -> void:
	var SP = load("res://splitter.gd")
	var sp = SP.new()
	sp.setup(4)
	check("splitter hp L4", sp.hp, 60)  # BALANCE2: (12+2*lvl)*3
	check("splitter drop type", sp.drop_type, "shield")
	sp.position = Vector2(800.0, 300.0)
	sp.base_y = 300.0
	var x0 = sp.position.x
	var in_bounds := true
	for i in 300:
		sp.update()
		if sp.position.y < 30.0 or sp.position.y > Game.HEIGHT - 30.0:
			in_bounds = false
	yes("splitter drifts left", sp.position.x < x0)
	yes("splitter stays in bounds", in_bounds)
	check("splitter still alive", sp.active, true)
	var b = sp.position
	for i in 60:  # BALANCE2: hp is 60 at L4 now - sustained fire still kills
		sp.check_hit(b)
	yes("splitter dies under sustained fire", not sp.active)
	free_node(sp)

# ------------------------------------------------------- B3: splinter unit

func splinter_behaviour() -> void:
	var SF = load("res://splinter.gd")
	var f = SF.new()
	f.setup(1)
	check("splinter one-hp", f.hp, 1)
	check("splinter no drops", f.drop_type, "")
	f.position = Vector2(400.0, 300.0)
	for i in 20:
		f.update(Vector2(500.0, 300.0))
	yes("splinter homes toward player", f.position.x > 400.0)
	f.check_hit(f.position)
	yes("splinter dies in 1", not f.active)
	# burnout: fresh splinter expires after `life` frames
	var f2 = SF.new()
	f2.position = Vector2(400.0, 300.0)
	var guard := 0
	while f2.active and guard < 400:
		f2.update(Vector2(400.0, 100.0)); guard += 1
	yes("splinter burns out", not f2.active)
	rng_check("burnout ~= life frames", guard, 295, 305)
	free_node(f); free_node(f2)

# --------------------------------------------------------- B3: decoy unit

func decoy_behaviour() -> void:
	clear_field()
	var DC = load("res://decoy.gd")
	var d = DC.new()
	d.game = main
	d.position = Vector2(700.0, 300.0)
	d.base_y = 300.0
	d.emit_cd = 60
	for i in 70:
		d.update()
	check("first lure after ~60f", d.lures.size(), 1)
	var lure = d.lures[0]
	yes("lure is fake", lure.fake)
	check("lure value", lure.value, 3)
	yes("lure joins main.shards", main.shards.has(lure))
	for i in 190:
		d.update()
	check("lure cap is 3", d.lures.size(), 3)
	for s in d.lures.duplicate():
		s.queue_free(); main.shards.erase(s)
	d.lures.clear()
	free_node(d)

func fake_shard_collect() -> void:
	clear_field()
	var ess0 = main.run_essence
	var ES = load("res://essence_shard.gd")
	var f = ES.new()
	f.game = main
	f.fake = true
	f.value = 50
	f.position = main.player.position
	main.shards.append(f)
	step(1)
	yes("fake shard collected+removed", not main.shards.has(f))
	check("fake pays no essence", main.run_essence, ess0)

# -------------------------------------------------------- world3d proxies

func world3d_proxies() -> void:
	var w3 = main.world3d
	if w3 == null:
		yes("world3d present", false)
		return
	for kind in ["orbiter", "sniper", "splitter", "splinter"]:
		var m = w3._solid_mesh(kind)
		yes("3-D mesh for " + kind, m != null and m is ArrayMesh)
