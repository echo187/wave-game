extends SceneTree
# P8 - 3-D performance pass harness (WINDOWED, vsync OFF).
#
# Deterministic stress arena: 45 enemies (5x each common kind, topped back up
# every frame - they attrit on the invulnerable player) + a full-size Titan
# (sigil rig) + a saturated particle pool re-topped every frame.
#
# Variants measured ROUND-ROBIN over 3 passes (averaged) so GPU clock drift
# can't masquerade as a variant effect:
#   baseline | glow-off | stars-off | particles-off | baseline-light
# at 1280x720 and 2560x1440, plus an "empty" floor reference and a
# spawn-churn micro-benchmark (per-spawn proxy construction cost).
#
# Run: C:/tools/Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_perf_p8.gd

const ROSTER := ["chaser", "dart", "spinner", "skitter", "striker", "bulwark", "mine", "nova", "golem"]
const PER_KIND := 5
const TARGET_ENTS := 46   # 45 roster + boss
const PASSES := 3
const MEAS_N := 180
const VARIANTS := ["baseline", "glow-off", "stars-off", "particles-off", "baseline-light"]

var main
var f := 0
var watch := 0
var running := false
var boss

func _initialize():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	watch += 1
	if watch > 40000:
		print("PERF WATCHDOG TIMEOUT")
		quit(1)
		return
	if running:
		return
	f += 1
	if f == 6:
		running = true
		_run()

func _frames(n: int, hot: bool = false, light: bool = false) -> void:
	for i in n:
		if hot:
			_top_particles(light)
			_replenish()
		await process_frame

func _top_particles(light: bool = false) -> void:
	if not main.set_particles:
		return
	if light:
		# realistic heavy-fight level: ~200-300 live particles
		for i in 3:
			main.spawn_sparks(Vector2(randf_range(120.0, 1160.0), randf_range(120.0, 660.0)),
					Color(1.0, 0.6, 0.2), 4)
		if randi() % 8 == 0:
			main.spawn_ring(Vector2(randf_range(120.0, 1160.0), randf_range(120.0, 660.0)),
					Color(0.4, 0.8, 1.0), 9.0)
		return
	for i in 6:
		main.spawn_sparks(Vector2(randf_range(120.0, 1160.0), randf_range(120.0, 660.0)),
				Color(1.0, 0.6, 0.2), 8)
	if randi() % 3 == 0:
		main.spawn_ring(Vector2(randf_range(120.0, 1160.0), randf_range(120.0, 660.0)),
				Color(0.4, 0.8, 1.0), 9.0)

func _replenish() -> void:
	# constant load: respawn attrited enemies, trim runaway extras (shards etc.)
	while main.enemies.size() < TARGET_ENTS:
		var kind: String = ROSTER[randi() % ROSTER.size()]
		main._spawn_of(kind, Vector2(randf_range(120.0, 1160.0), randf_range(120.0, 660.0)))
	for arr in [main.shards, main.powerups, main.fuel_pickups]:
		while arr.size() > 40:
			var x = arr.pop_back()
			if is_instance_valid(x):
				x.queue_free()

func _clear_all() -> void:
	for arr in [main.bullets, main.enemies, main.powerups, main.fuel_pickups, \
			main.particles, main.shards, main.enemy_bullets]:
		for x in arr.duplicate():
			if is_instance_valid(x):
				x.queue_free()
		arr.clear()

func _stress_build() -> void:
	var i := 0
	for kind in ROSTER:
		for k in PER_KIND:
			main._spawn_of(kind, Vector2(140.0 + float((i * 173) % 1000), 140.0 + float((i * 271) % 480)))
			i += 1
	boss = main.BOSS_TITAN.new()
	boss.elite = true
	boss.setup(main.player.level)
	boss.game = main
	main.add_world(boss)
	main.enemies.append(boss)
	main.place_at(boss, Vector2(640.0, 180.0))

func _apply_variant(v: String) -> void:
	var w3 = main.world3d
	w3.we.environment.glow_enabled = (v != "glow-off")
	for c in w3.get_children():
		if c is MultiMeshInstance3D and str(c.name).begins_with("Stars"):
			c.visible = (v != "stars-off")
	if v == "particles-off":
		main.set_particles = false
		_clear_particles_only()
	else:
		main.set_particles = true

func _clear_particles_only() -> void:
	for p in main.particles.duplicate():
		if is_instance_valid(p):
			p.queue_free()
	main.particles.clear()

func _measure(lb: String, light: bool = false) -> float:
	var ds: Array = []
	for i in MEAS_N:
		_top_particles(light)
		_replenish()
		var t0 := Time.get_ticks_usec()
		await process_frame
		ds.append(Time.get_ticks_usec() - t0)
	ds.sort()
	var sum := 0
	for d in ds:
		sum += int(d)
	var avg := float(sum) / float(ds.size()) / 1000.0
	var p95 := float(ds[int(float(ds.size()) * 0.95)]) / 1000.0
	var worst := float(ds[ds.size() - 1]) / 1000.0
	print("PERF   %-16s avg %6.2f ms %5.0f fps p95 %6.2f worst %6.2f | ents=%d parts=%d" \
			% [lb, avg, 1000.0 / avg, p95, worst, main.enemies.size(), main.particles.size()])
	return avg

func _run_variants(tag: String) -> void:
	print("PERF %s: window=%s bg3d=%s gamevp=%s" % [tag, \
			str(DisplayServer.window_get_size()), str(main.bg3d_vp.size), \
			str(root.get_viewport().size)])
	await _frames(60)
	var acc := {}
	for pi in PASSES:
		for v in VARIANTS:
			_apply_variant(v)
			await _frames(40, true, v == "baseline-light")
			var a: float = await _measure(v + " p" + str(pi), v == "baseline-light")
			acc[v] = acc.get(v, 0.0) + a
	_apply_variant("baseline")
	for v in VARIANTS:
		print("PERF %s %-16s mean-of-%d: %6.2f ms (%4.0f fps)" \
				% [tag, v, PASSES, acc[v] / float(PASSES), 1000.0 / (acc[v] / float(PASSES))])
	# empty-floor reference (headroom: HUD + backdrop only)
	_clear_all()
	await _frames(30)
	await _measure(tag + " empty")
	_stress_build()
	await _frames(40, true)

func _churn(n: int) -> void:
	var t0 := Time.get_ticks_usec()
	for i in n:
		main._spawn_of(ROSTER[i % ROSTER.size()], \
				Vector2(160.0 + float((i * 91) % 960), 140.0 + float((i * 57) % 460)))
	var t1 := Time.get_ticks_usec()
	await _frames(2)
	_clear_all()
	await _frames(2)
	print("PERF churn-spawn %.3f ms/spawn (%d)" % [float(t1 - t0) / 1000.0 / float(n), n])

func _run() -> void:
	main.start_game()
	await _frames(4)
	main.player.invincible = 1000000
	main.player.position = Vector2(640.0, 420.0)
	main.director_cd = 1000000
	_clear_all()
	_stress_build()
	await _frames(30, true)
	await _run_variants("720p")
	DisplayServer.window_set_size(Vector2i(2560, 1440))
	await _frames(30)
	await _run_variants("1440p")
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(20)
	_clear_all()
	await _frames(10)
	await _churn(60)
	print("PERF DONE")
	quit(0)
