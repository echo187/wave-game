extends SceneTree
# P2 combat verification:
#  1. swept hits - a fast bullet that passes THROUGH a small enemy in one
#     frame still registers the hit (pre-P2: endpoint-only point test missed)
#  2. floor-space particles - mode_3d pools sparks/rings on the arena plane,
#     sparks ride a ballistic arc above the floor
#  3. shot altitude - bullet proxies fly above the enemy layer (FLOOR_LIFT)

var main
var done := false
var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-42s got %-8s want %-8s %s" % [label, str(got), str(want),
			"OK" if ok else "**FAIL**"])

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	if done:
		return
	done = true
	await process_frame
	await process_frame
	main.start_game()
	main.tut_show = ""        # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	main.set_process(false)
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	main.player.invincible = 100000
	main.director_cd = 1000000
	main.next_boss_score = 100000000
	main.setpiece = ""
	await process_frame
	swept_hit()
	particle_floor()
	shot_altitude()
	print("----")
	print("P2 FAILS: ", fails)
	for mp in [main.music_player, main.music_player_b,
			main.music_boss_a, main.music_boss_b]:
		if mp != null:
			mp.stop()
	await process_frame
	quit()

func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()

func swept_hit() -> void:
	clear_field()
	main.particles.clear()
	# chaser parked at (770,360); bullet crosses its whole hitbox in ONE step:
	# prev (700,360) -> post (840,360). Endpoint is 70px away (> 30 hit radius)
	# so the old point test misses; the swept segment goes straight through.
	main._spawn_of("chaser", Vector2(770.0, 360.0))
	var e = main.enemies.back()
	var hp0: int = e.hp
	var b := Projectile.new()
	b.position = Vector2(700.0, 360.0)
	b.vel = Vector2(140.0, 0.0)
	b.type = "hyper"
	b.game = main
	b.life = 10
	main.add_world(b)
	main.bullets.append(b)
	main.step_game()
	check("swept: pass-through hits", e.hp < hp0 or not e.active, true)
	b.queue_free()
	main.bullets.erase(b)

func particle_floor() -> void:
	main.spawn_sparks(Vector2(600.0, 300.0), Color(1.0, 0.4, 0.2), 6)
	main.spawn_ring(Vector2(600.0, 300.0), Color(1.0, 0.5, 0.5), 6.0)
	# age one step so the arc lift is non-zero, then sync the pools by hand
	main.step_game()
	var w3 = main.world3d
	w3._sync_particles()
	check("pools alive (mode_3d)",
			w3._pm_disc != null and w3._pm_disc.multimesh.visible_instance_count > 0,
			true)
	check("ring pooled flat", w3._pm_ring.multimesh.visible_instance_count > 0,
			true)
	# ballistic arc: verify the lift law directly. (Reading multimesh instance
	# transforms back in headless returns zeros — the headless renderer drops
	# them — so the old readback check only passes windowed. This is the
	# headless-safe equivalent: after one step the spark's arc lift must clear
	# the floor epsilon the pool adds, i.e. lift > 0.006 - 0.004.)
	var sp: Particle = null
	for p in main.particles:
		if p.as_spark:
			sp = p
			break
	var arc := 0.0
	if sp != null:
		arc = w3.particle_arc_lift(float(sp.life) / float(sp.max_life))
	check("spark arc lifts off floor", arc > 0.002, true)

func shot_altitude() -> void:
	var b := Projectile.new()
	b.position = Vector2(640.0, 360.0)
	b.vel = Vector2(0.0, -10.0)
	b.type = "charge"
	b.game = main
	b.life = 10
	main.add_world(b)
	main.world3d._sync_entity_proj()
	var mi: MeshInstance3D = main.world3d._ents.get(b)
	check("bullet proxy registered", mi != null, true)
	if mi != null:
		# FLOOR_LIFT (0.10) + bullet lift (0.05) = 0.15; floor is y=0
		check("bullet flies above floor", mi.global_position.y > 0.12, true)
	b.queue_free()
