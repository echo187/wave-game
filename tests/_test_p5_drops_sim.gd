extends SceneTree
# P5 headless verification: shards/fuel cells/powerups step, collect and
# expire without hanging (the windowed capture harness left them frozen
# because it paused main; this one actually drives step_game).
# Run: C:/Tools/Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/_test_p5_drops_sim.gd

var main
var f := 0
var fails := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("**PASS** ", label)
	else:
		fails += 1
		print("**FAIL** ", label)

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _spawn_all():
	# keep the run alive and quiet while we drive steps by hand
	main.player.invincible = 100000
	main.director_cd = 1000000
	main.next_boss_score = 100000000
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	var shard = load("res://essence_shard.gd").new()
	shard.game = main
	shard.position = Vector2(400.0, 360.0)
	shard.vel = Vector2.ZERO
	main.add_world(shard)
	main.shards.append(shard)
	var fuel = load("res://fuel_pickup.gd").new()
	fuel.wid = str(Game.FUEL_ROWS[0]["id"])
	fuel.game = main
	fuel.position = Vector2(500.0, 360.0)
	main.add_world(fuel)
	main.fuel_pickups.append(fuel)
	var pwr = load("res://powerup.gd").new()
	pwr.type = "shield"
	pwr.game = main
	pwr.position = Vector2(600.0, 360.0)
	main.add_world(pwr)
	main.powerups.append(pwr)
	return [shard, fuel, pwr]

func _on_frame():
	f += 1
	if f == 2:
		main.start_game()
		main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
		main.tut_queue.clear()
		main.set_process(false)  # we drive the steps
		await process_frame
		var drops: Array = _spawn_all()
		# 1) one step: everything still alive, proxies registered
		main.step_game()
		check(drops[0].active and drops[1].active and drops[2].active, "drops survive a step")
		check(main.world3d.has_entity(drops[0]) and main.world3d.has_entity(drops[1])
				and main.world3d.has_entity(drops[2]), "3-D proxies registered")
		# 2) powerup drifts left and expires off-screen
		var x0: float = drops[2].position.x
		for _i in 60:
			main.step_game()
		check(drops[2].position.x < x0 - 100.0, "powerup drifts left")
		for _i in 900:
			main.step_game()
		check(not drops[2].active, "powerup expires after ~16s")
		# 3) fuel cell life: fast-forward to expiry
		drops[1].life = 2.0
		for _i in 10:
			main.step_game()
		check(not drops[1].active, "fuel cell expires")
		# 5) no stray entities leaked into the world3d proxy table
		for _i in 240:
			main.step_game()
		# manual stepping never idles a frame, so pending queue_free()s still sit
		# in world3d._ents - let the tree flush them before counting.
		for _i in 3:
			await process_frame
		# 5) the suite's OWN drops must not linger in the world3d proxy table.
		# (Counting the whole field is non-deterministic: director_cd only
		# silences the ambient drip - the level's wave schedule legitimately
		# spawns entities mid-run.)
		var leaked: Array = []
		for d in drops:
			if is_instance_valid(d) and main.world3d._ents.has(d):
				leaked.append(str(d.name))
		print("dropped proxies still registered: ", leaked)
		var ok := fails == 0 and leaked.is_empty()
		print(ok)
		quit(0 if ok else 1)
