extends SceneTree
# BLACK HOLE (#36) sim coverage: state gate, drag field, flee-AI wobble gating
# (zero tangential when panic=0, small wobble near core), core grind kill,
# entities w/o check_hit skipped, bullet vaporise in-range / survive out-of-
# range, collapse + reap via step_game. Deterministic: the hole is stepped by
# hand (bh._physics_process(1/60)) with the engine physics tick disabled on it;
# the sim itself is driven by main.step_game() (pattern: _test_p5_drops_sim).
# Boss drag path is NOT covered here (needs a full boss rig; _test_r8_bosses).

var fails := 0
var main
var f := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_range(label: String, got: float, lo: float, hi: float) -> void:
	var ok := got >= lo and got <= hi
	if not ok:
		fails += 1
	print("%-46s got %-9.3f want [%.1f..%.1f] %s" % [label, got, lo, hi, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	main.set_tutorial = false  # TUT cards freeze step_game (main.gd:3897) - the reap check needs real stepping
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 2:
		main.start_game()
		main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
		main.tut_queue.clear()
		main.set_process(false)  # we drive the steps
		await process_frame
		run_checks()
		main.queue_free()
		quit(1 if fails > 0 else 0)
	await process_frame

func mk_dart(at: Vector2):
	# runtime load(): static OctaDart refs poison -s compilation (ROADMAP §4 rule 3).
	# NOTE: OctaDart._ready resets position on tree entry -> set it AFTER add_world.
	var d = load("res://octa_dart.gd").new()
	d.game = main
	main.add_world(d)
	d.position = at
	main.enemies.append(d)
	return d

func run_checks() -> void:
	check("state gate open", main.state, "game")
	var bh = load("res://blackhole.gd").new()
	bh.game = main
	main.add_world(bh)
	bh.position = Vector2(500.0, 300.0)
	main.blackholes.append(bh)
	bh.set_physics_process(false)  # hand-step only; no engine double-tick

	# --- 1) drag: rim enemy is pulled inward (net, flee-AI included) ---
	var rim = mk_dart(Vector2(750.0, 300.0))          # d = 250, panic = 0
	var d0: float = rim.position.distance_to(bh.position)
	for _i in 6:
		bh._physics_process(1.0 / 60.0)
	var moved: float = d0 - rim.position.distance_to(bh.position)
	# pure pull at d=250 is 240*(1.2-250/300) ~= 88 px/s -> ~8.8 px in 0.1 s
	check_range("rim enemy dragged inward (0.1s)", moved, 5.0, 12.0)
	check("no wobble when panic=0", absf(rim.position.y - 300.0) < 0.001, true)
	check("rim enemy still alive", rim.active, true)

	# --- 2) flee-AI near core: struggle wobble stays tangential + small ---
	var near = mk_dart(Vector2(600.0, 300.0))         # d = 100, panic ~0.72
	var y0: float = near.position.y
	for _i in 12:
		bh._physics_process(1.0 / 60.0)
	check("near-core enemy still drawn in", near.position.distance_to(bh.position) < 95.0, true)
	check("wobble stays tangential", absf(near.position.y - y0) <= 5.0, true)

	# --- 3) core grind: anything crossing CORE_R is chewed up ---
	var doomed = mk_dart(Vector2(540.0, 300.0))       # d = 40, inside CORE_R
	for _i in 3:
		bh._physics_process(1.0 / 60.0)
	check("core enemy destroyed", doomed.active, false)

	# --- 4) entities without check_hit are ignored (wall-like) ---
	var dummy = Node2D.new()
	main.add_world(dummy)
	dummy.position = Vector2(505.0, 305.0)
	main.enemies.append(dummy)
	for _i in 6:
		bh._physics_process(1.0 / 60.0)
	check("no-check_hit entity untouched", dummy.position, Vector2(505.0, 305.0))
	main.enemies.erase(dummy)   # bare Node2D has no update(): out before step_game
	dummy.queue_free()

	# --- 5) enemy fire vaporises inside PULL_R, survives outside ---
	var eb_in = load("res://enemy_bullet.gd").new()
	eb_in.game = main
	main.add_world(eb_in)
	eb_in.position = Vector2(600.0, 320.0)            # d ~ 102 < 300
	main.enemy_bullets.append(eb_in)
	var eb_out = load("res://enemy_bullet.gd").new()
	eb_out.game = main
	main.add_world(eb_out)
	eb_out.position = Vector2(900.0, 300.0)           # d = 400 > 300
	main.enemy_bullets.append(eb_out)
	bh._physics_process(1.0 / 60.0)
	check("in-range bullet erased", main.enemy_bullets.has(eb_in), false)
	check("out-of-range bullet survives", main.enemy_bullets.has(eb_out), true)

	# --- 6) collapse: life out -> inactive; step_game reaps it ---
	bh.life = 0.01
	bh._physics_process(1.0 / 60.0)
	check("hole collapses at life 0", bh.active, false)
	main.step_game()
	check("collapsed hole reaped", main.blackholes.has(bh), false)
	check("collapse sfx player exists", main.sfx.has("hole_collapse"), true)
	check("spawn sfx player exists", main.sfx.has("hole"), true)
