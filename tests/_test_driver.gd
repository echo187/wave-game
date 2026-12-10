extends Node
var main

func bullet(pos: Vector2) -> void:
	var b := Projectile.new()
	b.vel = Vector2(1, 0)
	b.position = pos
	main.add_child(b)
	main.bullets.append(b)

func _step(n: int = 1) -> void:
	for _i in n:
		main.step_game()
		await get_tree().process_frame

func _ready() -> void:
	main = get_tree().root.get_node("Main")
	await get_tree().process_frame
	main.start_game()
	main.set_process(false)  # we drive the steps; no double-stepping
	for e in main.enemies.duplicate(): e.queue_free()
	main.enemies.clear()
	for b in main.bullets.duplicate(): b.queue_free()
	main.bullets.clear()
	await get_tree().process_frame

	func bullet(pos: Vector2) -> void:
		var b := Projectile.new()
		b.vel = Vector2(1, 0)
		b.position = pos
		main.add_child(b)
		main.bullets.append(b)

	# T1: dart dies in 1 hit, drops 2 shards (base 2)
	var d := OctaDart.new()
	main.add_child(d)
	main.enemies.append(d)
	d.setup(1)
	d.position = Vector2(500, 300)
	bullet(Vector2(500, 300))
	var ok1 := false
	for _i in 10:
		if not is_instance_valid(d): ok1 = true; break
		await _step()
	var v1 := -1
	for s in main.shards:
		if s.position.distance_to(Vector2(500, 300)) < 80: v1 = s.value
	print("T1 dart: ok=", ok1, " shards=", main.shards.size(), " value=", v1)

	# T2: spinner needs 2 hits, shards base 3
	var sp := IcoSpinner.new()
	main.add_child(sp)
	main.enemies.append(sp)
	sp.setup(1)
	sp.position = Vector2(500, 400)
	bullet(Vector2(500, 400))
	await _step()
	bullet(Vector2(500, 400))
	var ok2 := false
	for _i in 10:
		if not is_instance_valid(sp): ok2 = true; break
		await _step()
	var v2 := -1
	for s in main.shards:
		if s.position.distance_to(Vector2(500, 400)) < 80: v2 = s.value
	print("T2 spinner: ok=", ok2, " shard_value=", v2)

	# T3: nova fires at player, dies in 3 hits, shards base 5
	var nv := StarNova.new()
	main.add_child(nv)
	main.enemies.append(nv)
	nv.setup(1)
	nv.position = Vector2(600, 300)
	var fired := false
	for _i in 400:
		if main.enemy_bullets.size() > 0: fired = true; break
		await _step()
	print("T3a nova fired: ", fired)
	for _k in 3:
		bullet(Vector2(600, 300))
		await _step()
	var ok3 := not is_instance_valid(nv)
	var v3 := -1
	for s in main.shards:
		if s.position.distance_to(Vector2(600, 300)) < 80: v3 = s.value
	print("T3b nova: ok=", ok3, " shard_value=", v3)

	# T4: golem tank (6 hp), splits into 2 darts, shards base 6
	var gl := DodecaGolem.new()
	main.add_child(gl)
	main.enemies.append(gl)
	gl.setup(1)
	gl.position = Vector2(400, 500)
	for _k in 6:
		bullet(Vector2(400, 500))
		await _step()
	var ok4 := not is_instance_valid(gl)
	var darts := 0
	for e in main.enemies:
		if e is OctaDart: darts += 1
	var v4 := -1
	for s in main.shards:
		if s.position.distance_to(Vector2(400, 500)) < 80: v4 = s.value
	print("T4 golem: ok=", ok4, " split_darts=", darts, " shard_value=", v4)

	# T5: enemy bullet hits player -> shield drops
	var p: Player = main.player
	var sh_before: int = p.shield_hp
	p.position = Vector2(300, 300)
	p.invuln = 0
	p.invincible = 0
	var eb := EnemyBullet.new()
	eb.vel = Vector2(1, 0)
	main.add_child(eb)
	main.enemy_bullets.append(eb)
	eb.position = Vector2(300, 300)
	await _step()
	print("T5 bullet hit: shield ", sh_before, " -> ", p.shield_hp, " bullets_left=", main.enemy_bullets.size())

	# T6: spawn table produces valid enemies over 60 rolls
	var seen := {}
	for _k in 60:
		var before: int = main.enemies.size()
		main.spawn_enemy()
		if main.enemies.size() > before:
			seen[main.enemies[main.enemies.size() - 1].get_class()] = true
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		await get_tree().process_frame
	print("T6 spawn table: ", seen.keys())
	print("ALL DONE")
	get_tree().quit()
