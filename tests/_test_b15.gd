extends SceneTree
# B15 (archetype trio: miner / bearer / zigzagger) regression, headless.
# Mirrors _test_b1b3.gd: main._process is stopped and the sim is driven by
# hand so every assert lands on an exact frame. Per-archetype behaviour runs
# on the raw script (update(target) called directly) for determinism; one
# step_game() per archetype proves the dispatch wiring in main.gd.
#
# NOTE: no class_name refs at parse time (scripts compile before autoloads);
# enemy scripts load via res:// paths at runtime (ROADMAP §4 rule 3).

var fails := 0
var main
var done := false
var gnode  # Game autoload, fetched at runtime (parse-time `Game.` refs poison -s compile)

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func yes(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-46s %s" % [label, "OK" if cond else "**FAIL**"])

func is_kind(e, file: String) -> bool:
	var s = e.get_script()
	return s != null and str(s.resource_path).ends_with(file)

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	main.set_tutorial = false  # sim suite: TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _finish() -> void:
	if fails == 0:
		print("ALL PASS")
	quit(1 if fails > 0 else 0)

func _on_frame() -> void:
	if done:
		return
	if main.get("frame_count") != null and main.frame_count < 2:
		return
	done = true
	gnode = root.get_node("Game")
	main.start_game()
	main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
	main.tut_queue.clear()
	main.set_process(false)   # we drive the steps
	test_pool()
	test_miner()
	test_bearer()
	test_zigzagger()
	main.queue_free()
	_finish()

func has_kind_in(pool: Array, kind: String) -> bool:
	for row in pool:
		if str(row[0]) == kind:
			return true
	return false

func weight_of(pool: Array, kind: String) -> float:
	for row in pool:
		if str(row[0]) == kind:
			return float(row[1])
	return -1.0

func mines_live() -> int:
	var n := 0
	for e in main.enemies:
		if is_kind(e, "merkaba_mine.gd"):
			n += 1
	return n

func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()

# --- pool gating -------------------------------------------------------------

func test_pool() -> void:
	yes("miner locked at L4", not has_kind_in(main._dir().ambient_pool(4), "miner"))
	var p5: Array = main._dir().ambient_pool(5)
	yes("miner unlocked at L5", has_kind_in(p5, "miner"))
	yes("miner weight positive", weight_of(p5, "miner") > 0.0)
	yes("zigzagger locked at L1", not has_kind_in(main._dir().ambient_pool(1), "zigzagger"))
	yes("zigzagger unlocked at L2", has_kind_in(main._dir().ambient_pool(2), "zigzagger"))
	yes("bearer locked at L3", not has_kind_in(main._dir().ambient_pool(3), "bearer"))
	yes("bearer unlocked at L4", has_kind_in(main._dir().ambient_pool(4), "bearer"))

# --- miner -------------------------------------------------------------------

func test_miner() -> void:
	clear_field()
	# 1) _spawn_of wiring: placed exactly, hp scaled, proxy registered
	main._spawn_of("miner", Vector2(700.0, 300.0))
	var spawned = null
	for e in main.enemies:
		if is_kind(e, "miner.gd"):
			spawned = e
	yes("_spawn_of creates a MineMiner", spawned != null)
	if spawned == null:
		return
	check("spawned at the placed spot", spawned.position, Vector2(700.0, 300.0))
	yes("hp scaled (>= 3)", float(spawned.hp) >= 3.0)
	yes("3-D proxy registered", main.world3d.has_entity(spawned))
	# dispatch wiring: one real step moves it (update(target) path in step_game)
	var x0: float = spawned.position.x
	main.step_game()
	yes("step_game drives the miner (enter)", spawned.position.x < x0)
	main.step_game()

	# 2) behaviour arc on a clean field, driven by hand
	clear_field()
	var M: GDScript = load("res://miner.gd")
	var m = M.new()
	m.game = main
	main.add_world(m)
	main.enemies.append(m)
	m.position = Vector2(880.0, 300.0)   # AFTER add_world: _ready spawns at the edge
	var target: Vector2 = main.player.position
	var hold: float = float(gnode.WIDTH) * 0.68
	# enter -> work
	var f := 0
	while m.state == "enter" and f < 300:
		m.update(target); f += 1
	check("reaches the hold line", m.state, "work")
	yes("holds at/behind the line", m.position.x <= hold + 0.01)
	# first mine ~40 frames after settling
	for _i in 41:
		m.update(target)
	check("first mine laid", m.mines_laid, 1)
	check("one mine on the field", mines_live(), 1)
	# run out the station window: cap holds at 3, then exit
	f = 0
	while m.state == "work" and f < 600:
		m.update(target); f += 1
	check("mine cap holds at 3", m.mines_laid, 3)
	check("field carries 3 mines", mines_live(), 3)
	check("station window expires", m.state, "exit")
	f = 0
	while m.active and f < 400:
		m.update(target); f += 1
	check("miner peels off screen-left", m.active, false)
	# 3) damage model: hp 3 bites, then down
	var n = M.new()
	n.game = main
	main.add_world(n)
	main.enemies.append(n)
	n.position = Vector2(500.0, 300.0)
	var bites := 0
	while n.active and bites < 10:
		n.check_hit(n.position); bites += 1
	check("miner dies in 3 bites", bites, 3)
	check("hit radius 20", n.hit_radius(), 20.0)
	clear_field()

# --- bearer ------------------------------------------------------------------

func test_bearer() -> void:
	clear_field()
	# 1) _spawn_of wiring
	main._spawn_of("bearer", Vector2(700.0, 300.0))
	var spawned = null
	for e in main.enemies:
		if is_kind(e, "shield_bearer.gd"):
			spawned = e
	yes("_spawn_of creates a ShieldBearer", spawned != null)
	if spawned == null:
		return
	check("bearer placed exactly", spawned.position, Vector2(700.0, 300.0))
	check("bearer shield armed", spawned.shield, 3)
	yes("bearer 3-D proxy registered", main.world3d.has_entity(spawned))
	var x0: float = spawned.position.x
	main.step_game()
	yes("step_game drives the bearer", spawned.position.x < x0)
	clear_field()

	# 2) arc logic on a clean, elite-free instance
	var B: GDScript = load("res://shield_bearer.gd")
	var b = B.new()
	b.game = main
	b.setup(1)
	main.add_world(b)
	main.enemies.append(b)
	b.position = Vector2(600.0, 300.0)
	main.player.position = Vector2(300.0, 300.0)   # facing = (-1, 0), deterministic
	var hp0: int = b.hp
	# beyond hit radius: miss, nothing changes
	check("out-of-range miss", b.check_hit(Vector2(600.0, 340.0)), false)
	check("miss leaves shield", b.shield, 3)
	check("miss leaves hp", b.hp, hp0)
	# cone edge at 80 deg (cos 80 = 0.17 < cos 70): flank shot eats HP, shield holds
	var edge := Vector2(cos(deg_to_rad(260.0)), sin(deg_to_rad(260.0))) * 15.0   # 80 deg off facing (deg_to_rad, not radians!)
	check("cone-edge shot lands", b.check_hit(b.position + edge), true)
	check("cone edge bypasses shield", b.shield, 3)
	check("cone edge costs hp", b.hp, hp0 - 1)
	# three frontal hits drain the shield, hp untouched by absorbs
	for _i in 3:
		b.check_hit(b.position + Vector2(-15.0, 0.0))
	check("shield fully absorbed", b.shield, 0)
	check("absorbs cost no hp", b.hp, hp0 - 1)
	# shield down: rear shots now bite through to the kill
	var bites := 0
	while b.active and bites < 90:  # BALANCE2: bearer hp grew; cap follows
		b.check_hit(b.position + Vector2(15.0, 0.0)); bites += 1
	check("rear shots kill after break", bites, hp0 - 1)
	check("hit radius 24", b.hit_radius(), 24.0)
	clear_field()

# --- zigzagger ---------------------------------------------------------------

func test_zigzagger() -> void:
	clear_field()
	main._spawn_of("zigzagger", Vector2(760.0, 260.0))
	var spawned = null
	for e in main.enemies:
		if is_kind(e, "zigzagger.gd"):
			spawned = e
	yes("_spawn_of creates a ZigZagger", spawned != null)
	if spawned == null:
		return
	check("zig placed exactly", spawned.position, Vector2(760.0, 260.0))
	yes("zig 3-D proxy registered", main.world3d.has_entity(spawned))
	var x0: float = spawned.position.x
	main.step_game()
	yes("step_game drives the zig", spawned.position.x < x0)
	clear_field()

	var Z: GDScript = load("res://zigzagger.gd")
	var z = Z.new()
	z.game = main
	z.setup(1)
	main.add_world(z)
	main.enemies.append(z)
	z.position = Vector2(600.0, 55.0)   # just under the top wall, rising
	z.y_dir = -1.0
	var floor_y: float = float(gnode.HEIGHT) - 50.0
	var in_bounds := true
	var flipped_at := -1.0
	for _i in 30:
		z.update()
		if z.position.y < 50.0 - 0.01 or z.position.y > floor_y + 0.01:
			in_bounds = false
		if flipped_at < 0.0 and z.y_dir > 0.0:
			flipped_at = z.position.y   # capture y at the bounce frame, not after 27 more frames of falling
	check("bounce stays inside the walls", in_bounds, true)
	yes("top wall flips y_dir", flipped_at >= 0.0)
	check("clamped to the wall", flipped_at, 50.0)
	# 20 frames of cruise: x gives way at H_SPEED per frame
	var xb: float = z.position.x
	for _i in 20:
		z.update()
	check("cruises left at 3.2 px/f", snappedf(xb - z.position.x, 0.5), 64.0)
	check("zig hit radius 16", z.hit_radius(), 16.0)
	# BALANCE2: hits-to-kill model - zigzagger L1 carries 14 hp
	var bites := 0
	while z.active and bites < 20:
		z.check_hit(z.position); bites += 1
	check("zig dies in 14 bites", bites, 14)
	clear_field()
