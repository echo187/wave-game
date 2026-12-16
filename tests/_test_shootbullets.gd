extends SceneTree
# Shootable enemy bullets:
#   - a player bolt that sweeps into a hostile shot destroys it and is spent
#   - charge / piercing bolts destroy it and keep flying
#   - a bolt that misses leaves the enemy shot alive
#   - one normal bolt pops only the first shot on its path
# Deterministic: main._process is off and the sim is driven by hand through
# main.step_game() (pattern: _test_parry).

var fails := 0
var main
var p
var f := 0

func check(label: String, got, want) -> void:
	var ok: bool
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 2:
		main.start_game()
		main.set_process(false)
		await process_frame
		await run_checks()
		main.queue_free()
		quit(1 if fails > 0 else 0)
	await process_frame

func step(n: int = 1) -> void:
	for _i in n:
		main.step_game()

func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	for eb in main.enemy_bullets.duplicate():
		eb.queue_free()
	main.enemy_bullets.clear()
	for b in main.bullets.duplicate():
		b.queue_free()
	main.bullets.clear()
	main.spawn_timer = 0

func fire_bolt(at: Vector2, type: String = "normal") -> void:
	# fire to the right from `at`
	main.add_bullet(at, 0.0, type)
	var b = main.bullets[main.bullets.size() - 1]
	b.position = at
	b.vel = Vector2(18.0 if type != "charge" else 26.0, 0.0)

func run_checks() -> void:
	p = main.player
	p.position = Vector2(640.0, 420.0)
	p.invuln = 100000
	p.invincible = 0
	p.air_h = 0.0
	main.tut_show = ""
	main.tut_queue.clear()
	clear_field()

	# --- 1) normal shot pops a stationary enemy shot and is spent ---
	main.spawn_enemy_bullet(Vector2(740.0, 420.0), Vector2.ZERO, 0.0, 600)
	fire_bolt(Vector2(640.0, 420.0), "normal")
	step(10)
	check("enemy shot destroyed by normal bolt", main.enemy_bullets.is_empty(), true)
	check("normal bolt spent on the pop", main.bullets.is_empty(), true)

	# --- 2) a miss leaves both alive ---
	clear_field()
	main.spawn_enemy_bullet(Vector2(740.0, 520.0), Vector2.ZERO, 0.0, 600)
	fire_bolt(Vector2(640.0, 420.0), "normal")
	step(8)
	check("miss: enemy shot survives", main.enemy_bullets.size(), 1)
	check("miss: player bolt survives", main.bullets.size(), 1)

	# --- 3) charge shot pops the shot and keeps flying ---
	clear_field()
	main.spawn_enemy_bullet(Vector2(740.0, 420.0), Vector2.ZERO, 0.0, 600)
	fire_bolt(Vector2(640.0, 420.0), "charge")
	step(8)
	check("charge: enemy shot destroyed", main.enemy_bullets.is_empty(), true)
	check("charge: bolt keeps flying", main.bullets.size(), 1)
	if main.bullets.size() == 1:
		check("charge: bolt passed the pop point", main.bullets[0].position.x > 740.0, true)

	# --- 4) one normal bolt pops only the first shot on its path ---
	clear_field()
	main.spawn_enemy_bullet(Vector2(720.0, 420.0), Vector2.ZERO, 0.0, 600)
	main.spawn_enemy_bullet(Vector2(800.0, 420.0), Vector2.ZERO, 0.0, 600)
	fire_bolt(Vector2(640.0, 420.0), "normal")
	step(12)
	check("first shot popped", main.enemy_bullets.size(), 1)
	check("second shot survives a normal bolt", main.enemy_bullets.size() == 1 and main.enemy_bullets[0].position.x == 800.0, true)

	# --- 5) enemy shot moving toward the bolt still gets hit ---
	clear_field()
	main.spawn_enemy_bullet(Vector2(760.0, 420.0), Vector2(-6.0, 0.0), 0.0, 600)
	fire_bolt(Vector2(640.0, 420.0), "normal")
	step(10)
	check("head-on moving shot destroyed", main.enemy_bullets.is_empty(), true)

	if fails > 0:
		print("SHOOTABLE BULLETS TEST FAILS: %d" % fails)
	else:
		print("SHOOTABLE BULLETS TEST ALL PASS")
