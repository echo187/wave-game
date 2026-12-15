extends SceneTree
# Scenario driver - CONVERTED 2026-12-14 to a proper -s harness (extends
# SceneTree) after the "Can't load the script ... doesn't inherit from
# SceneTree or MainLoop" alert: the old form was a Node run through
# tests/_driver_run.tscn (now retired), and any `run_test.bat _test_driver`
# or sweep that fed it to `-s` tripped the modal. Prints T1-T6 diagnostics.
# tests/_test_lint.gd enforces "every tests/*.gd extends SceneTree" forever. Repaired 2026-12-10:
#  - removed the stray indented `func bullet` (parse error, was line 27)
#  - enemies are placed via main.place_at() (base_y must follow, or each
#    enemy's _ready edge-spawn + sine weave overwrites the test position)
#  - _spawn_of() appends to main.enemies itself and returns void; the old
#    "append + re-place" double-spawn left Nil/dup entries that poisoned
#    step_game (check_hit on Nil) and hung the run
#  - classes loaded via load() + duck-typing (§4 rules: no class_name refs)
#  - T6 asserts spawn script paths, not get_class() (Node2D subclasses
#    report "Node2D"); the pool is level-gated (lvl 1: wall/chaser/mine/dart)
#  - shard checks use an 80px radius (spawn_shards spreads ±14 by default)

var main

func bullet(pos: Vector2) -> void:
	var b = load("res://projectile.gd").new()
	b.vel = Vector2(1, 0)
	b.position = pos
	main.add_child(b)
	main.bullets.append(b)

func spawn_enemy_at(kind: String, at: Vector2) -> Node2D:
	main._spawn_of(kind, at)          # appends to main.enemies + place_at inside
	return main.enemies[main.enemies.size() - 1]

func _step(n: int = 1) -> void:
	for _i in n:
		main.step_game()
		await process_frame

func nearest_shard_value(center: Vector2) -> int:
	# value of the shard closest to `center` within 80px. Shards spawn at the
	# DEATH position (±14 spread, ~2px/step drift) — callers must pass the
	# enemy's last-known position, NOT the spawn point: every weaver's sine
	# amplitude is large (spinner ±140, dart ±70) with a random phase, so the
	# death spot can be far from where the enemy was placed.
	var best := -1
	var best_d := 80.0
	for s in main.shards:
		var d: float = s.position.distance_to(center)
		if d < best_d:
			best_d = d
			best = s.value
	return best

func clear_shards() -> void:
	# shards live 600 frames — leftover drops from an earlier test sit inside
	# a later test's search window and get picked up (T1 dart value 2 was
	# read as T2 spinner's shard). Each kill test starts shard-clean.
	for s in main.shards:
		s.queue_free()
	main.shards.clear()

func alive_in(enemies: Array, e) -> bool:
	# true while e is still tracked AND its node is valid
	return is_instance_valid(e) and enemies.has(e)

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_game()
	main.set_process(false)  # we drive the steps; no double-stepping
	for e in main.enemies.duplicate(): e.queue_free()
	main.enemies.clear()
	for b in main.bullets.duplicate(): b.queue_free()
	main.bullets.clear()
	await process_frame

	# T1: dart dies in 1 hit, drops 2 shards (base 2)
	clear_shards()
	var d = spawn_enemy_at("dart", Vector2(500, 300))
	var ok1 := false
	var d_pos: Vector2 = d.position   # death position tracker (dart weaves ±70)
	for _i in 10:
		if not alive_in(main.enemies, d): ok1 = true; break
		d_pos = d.position
		bullet(d_pos)
		await _step()
	var v1 := nearest_shard_value(d_pos)
	print("T1 dart: ok=", ok1, " shards=", main.shards.size(), " value=", v1)

	# T2: spinner needs 2 hits, shards base 3
	clear_shards()
	var sp = spawn_enemy_at("spinner", Vector2(500, 400))
	var sp_pos: Vector2 = sp.position   # death position tracker (spinner weaves ±140!)
	for _k in 2:
		if alive_in(main.enemies, sp):
			sp_pos = sp.position
			bullet(sp_pos)
		await _step()
	var ok2 := not alive_in(main.enemies, sp)
	var v2 := nearest_shard_value(sp_pos)
	print("T2 spinner: ok=", ok2, " shard_value=", v2)

	# T3: nova fires at player, dies in 3 hits, shards base 5
	clear_shards()
	var nv = spawn_enemy_at("nova", Vector2(600, 300))
	var fired := false
	for _i in 400:
		if main.enemy_bullets.size() > 0: fired = true; break
		await _step()
	print("T3a nova fired: ", fired)
	var nv_pos: Vector2 = nv.position   # death position tracker (nova weaves ±40)
	for _k in 3:
		if alive_in(main.enemies, nv):
			nv_pos = nv.position
			bullet(nv_pos)
			await _step()
	var ok3 := not alive_in(main.enemies, nv)
	var v3 := nearest_shard_value(nv_pos)
	print("T3b nova: ok=", ok3, " shard_value=", v3)

	# T4: golem tank (6 hp), splits into 2 darts, shards base 6
	clear_shards()
	var gl = spawn_enemy_at("golem", Vector2(400, 500))
	var gl_pos: Vector2 = gl.position   # death position tracker
	for _k in 6:
		if alive_in(main.enemies, gl):
			gl_pos = gl.position
			bullet(gl_pos)
		await _step()
	var ok4 := not alive_in(main.enemies, gl)
	var darts := 0
	for e in main.enemies:
		if e.get_script() != null and e.get_script().resource_path.ends_with("octa_dart.gd"): darts += 1
	var v4 := nearest_shard_value(gl_pos)
	print("T4 golem: ok=", ok4, " split_darts=", darts, " shard_value=", v4)

	# T5: enemy bullet hits player -> aegis drops
	var p = main.player
	var sh_before: int = p.shield_hp
	p.position = Vector2(300, 300)
	p.invuln = 0
	p.invincible = 0
	var eb = load("res://enemy_bullet.gd").new()
	eb.game = main
	eb.vel = Vector2(1, 0)
	main.add_child(eb)
	main.enemy_bullets.append(eb)
	eb.position = p.position
	await _step()
	print("T5 bullet hit: aegis ", sh_before, " -> ", p.shield_hp, " bullets_left=", main.enemy_bullets.size())

	# T6: spawn table produces valid enemies over 60 rolls (level 1 pool:
	# wall/chaser/mine/dart only — spinner lvl>=2, nova lvl>=3, etc.)
	var seen := {}
	for _k in 60:
		main.spawn_enemy()
		var e = main.enemies[main.enemies.size() - 1]
		var path: String = e.get_script().resource_path.get_file() if e.get_script() != null else "?"
		seen[path] = true
		for e2 in main.enemies.duplicate():
			e2.queue_free()
		main.enemies.clear()
		await process_frame
	print("T6 spawn table (lvl 1): ", seen.keys())
	print("ALL DONE")
	# Clean shutdown. start_game() spins up the music players + Sfx voices,
	# and every AudioStreamPlayer holds a STRONG ref to its AudioStreamWAV;
	# quit() exits immediately, so those streams survived to the leak check
	# (5 leaked instances: 2 AudioStreamWAV + 3 AudioStreamPlaybackWAV).
	# Freeing the players drops the stream refs; the audio server then needs
	# a few frames to release the playbacks it created via play() — hence
	# the 10-frame yield before quit(). (Freeing Main itself instead also
	# silences audio but trips NavMesh/PagedAllocator RID leaks in the 3D
	# backdrop teardown — don't.)
	main.music_tracks.clear()   # release the stream refs main holds
	for ap in main.get_children():
		if ap is AudioStreamPlayer:
			ap.stop()
			ap.free()   # instant: drops the player's strong stream ref too
	for _i in 10:
		await process_frame
	quit(0)
