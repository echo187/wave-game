extends Node

var main

func _ready() -> void:
	main = get_node("Main")
	await get_tree().process_frame
	main.start_game()
	main.set_process(false)
	await get_tree().process_frame

	# T1: spawn Aegis boss directly
	var aegis = main.BOSS_AEGIS.new()
	main.add_child(aegis)
	main.boss = aegis
	aegis.setup(3)
	aegis.position = Vector2(600, 400)
	await get_tree().process_frame
	print("T1 aegis spawned: hp=", aegis.hp, " weapon=", aegis.weapon_id)

	# T2: let it enter + fight a bit, fire patterns
	for i in 90:
		aegis.update(Vector2(200, 400))
		await get_tree().process_frame
	print("T2 aegis after 90 frames: state=", aegis.state, " phase=", aegis.phase, " bullets=", main.enemy_bullets.size())

	# T3: force each pattern
	for pat in ["pent_wave", "aimed_lance", "homing_swarm", "aegis_vortex"]:
		var before: int = main.enemy_bullets.size()
		aegis.current_pattern = pat
		aegis._execute_pattern(Vector2(200, 400))
		await get_tree().process_frame
		print("T3 pattern ", pat, ": fired ", main.enemy_bullets.size() - before)

	# T4: homing enemy bullet steering
	var eb = main.enemy_bullets[0] if main.enemy_bullets.size() > 0 else null
	if eb:
		eb.homing = 0.1
		var p0 = eb.position
		for i in 30:
			eb.update(Vector2(100, 100))
			await get_tree().process_frame
		print("T4 homing bullet: start=", p0, " end=", eb.position, " moved_toward=", eb.position.distance_to(Vector2(100,100)) < p0.distance_to(Vector2(100,100)))

	# T5: homing lance player bullet
	main.player.equipped_weapon = "homing_lance"
	main._shoot_homing_lance(0.0)
	await get_tree().process_frame
	var lance = main.bullets[0]
	lance.vel = Vector2(10, 0)
	var lp0 = lance.position
	for i in 30:
		lance.homing_target = Vector2(300, 300)
		lance.update()
		await get_tree().process_frame
	print("T5 lance: start=", lp0, " end=", lance.position, " curved=", lance.position.y != lp0.y)

	# T6: 2x damage vs aegis with matching weapon
	var hp0: int = aegis.hp
	aegis.check_hit(aegis.position, 5, "homing_lance")
	print("T6 dmg vs aegis with lance: ", hp0 - aegis.hp, " (expect 10)")
	var hp1: int = aegis.hp
	aegis.check_hit(aegis.position, 5, "twin_fang")
	print("T6 dmg vs aegis with fang: ", hp1 - aegis.hp, " (expect 5)")

	# T7: boss rotation (trigger needs score % 600 == 0)
	main.boss = null
	main.boss_count = 0
	for k in 3:
		main.score = 600 * (k + 1)
		main.step_game()
		var b = main.boss
		print("T7 boss#", k + 1, ": ", b.get_class(), " ", b.weapon_id)
		b.queue_free()
		main.boss = null

	# T8: BOSS_WEAPONS entry
	print("T8 lance in BOSS_WEAPONS: ", Game.BOSS_WEAPONS.has("homing_lance"), " name=", Game.BOSS_WEAPONS["homing_lance"]["name"])

	get_tree().quit(0)
