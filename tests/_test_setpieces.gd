extends SceneTree
# #18 set-piece additions: ambush_warp, mini_rush, cache_vault.
# Covers: brain tables (10 archetypes, banner copy, sorted scripts, pool
# gates), ambush warp rings land INSIDE the arena (not the right edge) and
# spawn every scripted wave, mini rush is short and spawns its fast stream,
# cache vault is L4-gated and its bulwark/golem guards always drop while the
# escorts keep normal drop odds. Deterministic manual stepping; no saves.

var fails := 0
var main
var done := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-42s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func is_kind(e, file: String) -> bool:
	var s = e.get_script()
	return s != null and str(s.resource_path).get_file() == file

func count_of(file: String) -> int:
	var n := 0
	for e in main.enemies:
		if is_kind(e, file):
			n += 1
	return n

func last_of(file: String):
	for e in main.enemies:
		if is_kind(e, file):
			return e
	return null

func step(n: int) -> void:
	for i in n:
		if main.player != null:
			main.player.invincible = 100000   # keep the run alive while we step
		main.step_game()

func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	for b in main.enemy_bullets.duplicate():
		b.queue_free()
	main.enemy_bullets.clear()
	main.setpiece = ""

func force_setpiece(kind: String) -> bool:
	main.setpiece = ""
	main.last_setpiece = "unrelated"
	var guard := 0
	while main.setpiece != kind:
		main._start_setpiece()
		guard += 1
		if guard > 120:
			print("TIMEOUT forcing " + kind)
			return false
	return true

func _finish() -> void:
	if fails == 0:
		print("ALL PASS")
	quit(1 if fails > 0 else 0)

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	main.set_tutorial = false
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	if done:
		return
	done = true
	var G = root.get_node("Game")
	var MT = root.get_node("Meta")
	G.difficulty = "normal"
	G.mode = "standard"
	G.overclock = false
	G.overclock_tokens = 0
	G.ng_plus = 0
	MT.ng_plus = 0
	MT.overclock_tokens = 0
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.state = "game"
	main.level = 2
	main.director_cd = 1000000
	main.next_boss_score = 100000000
	main.setpiece = ""
	main.set_process(false)
	clear_field()
	brain_checks()
	ambush_warp()
	mini_rush()
	cache_vault()
	_finish()

func brain_checks() -> void:
	var sd = main.spawn_dir
	check("10 setpieces", sd.SETPIECES.size(), 10)
	for k in ["ambush_warp", "mini_rush", "cache_vault"]:
		check(k + " listed", sd.SETPIECES.has(k), true)
		var rows: Array = sd.script(k)
		check(k + " script has rows", rows.size() > 0, true)
		check(k + " banner title", str(sd.banner(k)["title"]), k.to_upper().replace("_", " "))
		check(k + " banner sub", str(sd.banner(k)["sub"]) != "", true)
		var sorted_ok := true
		var prev := -1.0
		for r in rows:
			if r.size() != 4 or float(r[0]) < prev:
				sorted_ok = false
			prev = float(r[0])
		check(k + " rows sorted [f,k,x,y]", sorted_ok, true)
	# pool gates: ambush/mini from L2 (director gate), cache_vault L4 like clockwork
	var p2: Array = sd.setpiece_pool(2, "")
	check("L2 has ambush_warp + mini_rush", p2.has("ambush_warp") and p2.has("mini_rush"), true)
	check("L2 gates cache_vault", p2.has("cache_vault"), false)
	var p4: Array = sd.setpiece_pool(4, "ambush_warp")
	check("L4 offers cache_vault", p4.has("cache_vault"), true)
	check("last setpiece excluded", p4.has("ambush_warp"), false)
	check("delegator pool matches brain", main._setpiece_pool().size(), sd.setpiece_pool(main.level, main.last_setpiece).size())

func ambush_warp() -> void:
	clear_field()
	main.level = 2
	if not force_setpiece("ambush_warp"):
		return
	check("ambush banner set", main.setpiece, "ambush_warp")
	check("ambush frame end", main.setpiece_end, 96)
	step(1)
	check("first ring: 4 skitters", count_of("hex_skitter.gd"), 4)
	var inside := 0
	for e in main.enemies:
		if is_kind(e, "hex_skitter.gd"):
			# y band includes the skitter's +-24 sine weave around its landing row
			if e.position.x > 380.0 and e.position.x < 900.0 and e.position.y > 140.0 and e.position.y < 580.0:
				inside += 1
	check("skitters warp inside arena", inside, 4)
	step(24)
	check("second ring: 4 darts", count_of("octa_dart.gd"), 4)
	var darts_in := 0
	for e in main.enemies:
		if is_kind(e, "octa_dart.gd"):
			# y band includes the dart's +-70 sine weave around its landing row
			if e.position.x > 240.0 and e.position.x < 1040.0 and e.position.y > 40.0 and e.position.y < 700.0:
				darts_in += 1
	check("darts warp inside arena", darts_in, 4)
	step(72)
	check("ambush skitters spawned", main.setpiece_spawned.get("skitter", 0), 4)
	check("ambush darts spawned", main.setpiece_spawned.get("dart", 0), 4)
	check("ambush chasers spawned", main.setpiece_spawned.get("chaser", 0), 3)
	check("ambush spinner spawned", main.setpiece_spawned.get("spinner", 0), 1)

func mini_rush() -> void:
	clear_field()
	main.level = 2
	if not force_setpiece("mini_rush"):
		return
	check("mini_rush frame end", main.setpiece_end, 136)
	var sw: Array = main._setpiece_script("swarm")
	var swarm_end := float(sw[sw.size() - 1][0])
	check("mini_rush shorter than swarm", float(main.setpiece_end) < swarm_end, true)
	step(150)
	check("rush darts", main.setpiece_spawned.get("dart", 0), 6)
	check("rush zigzaggers", main.setpiece_spawned.get("zigzagger", 0), 4)
	check("rush chasers", main.setpiece_spawned.get("chaser", 0), 5)
	check("rush spinner", main.setpiece_spawned.get("spinner", 0), 1)
	check("rush skitters", main.setpiece_spawned.get("skitter", 0), 3)

func cache_vault() -> void:
	clear_field()
	main.level = 3
	check("cache_vault gated at L3", main._setpiece_pool().has("cache_vault"), false)
	main.level = 4
	check("cache_vault offered at L4", main._setpiece_pool().has("cache_vault"), true)
	if not force_setpiece("cache_vault"):
		return
	check("cache_vault frame end", main.setpiece_end, 150)
	step(1)
	check("vault bulwark #1 spawned", count_of("tetra_bulwark.gd"), 1)
	var b1 = last_of("tetra_bulwark.gd")
	check("vault door #1 interior", b1 != null and absf(b1.position.x - 793.6) < 40.0 and absf(b1.position.y - 244.8) < 20.0, true)
	check("vault door #1 guaranteed drop", b1.drop_chance, 1.0)
	step(10)
	check("vault bulwark doors", count_of("tetra_bulwark.gd"), 2)
	var b2 = null
	for e in main.enemies:
		if is_kind(e, "tetra_bulwark.gd") and e != b1:
			b2 = e
	check("vault door #2 guaranteed drop", (b2.drop_chance if b2 != null else -1.0), 1.0)
	step(20)
	check("vault golem spawned", count_of("dodeca_golem.gd"), 1)
	var go = last_of("dodeca_golem.gd")
	check("vault core interior", go != null and absf(go.position.x - 716.8) < 40.0 and absf(go.position.y - 360.0) < 20.0, true)
	check("vault golem guaranteed drop", go.drop_chance, 1.0)
	step(130)
	check("vault chasers", main.setpiece_spawned.get("chaser", 0), 4)
	check("vault darts", main.setpiece_spawned.get("dart", 0), 3)
	check("vault spinner", main.setpiece_spawned.get("spinner", 0), 1)
	check("vault bulwarks total", main.setpiece_spawned.get("bulwark", 0), 2)
	check("vault golem total", main.setpiece_spawned.get("golem", 0), 1)
	var escort = last_of("triangle_chaser.gd")
	check("escort keeps normal drop odds", escort != null and escort.drop_chance < 1.0, true)
