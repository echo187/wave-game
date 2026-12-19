extends SceneTree
# N7 enemy tactics test - headless deterministic harness (lint-enforced
# pattern: extends SceneTree, -s runnable, NO autoload identifiers - they are
# invisible to -s scripts; everything goes through main.* here).
#
# Covers: spawn-time registration, squadron grouping + deterministic patterns,
# flank lanes + peel-to-pursuit, squadron lead aim (focus fire), volley snap,
# hurt-and-back-off retreat (eligibility, cooldown, thrust), elite tiers
# riding the N2 promotion, promotion junk-proofing, live step_game smoke, and
# the start_game reset.

var main
var tac
var f := 0
var fails := 0


func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)


func _check(what: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-10s want %-10s %s" % [what, str(got), str(want), "OK" if ok else "**FAIL**"])


func _on_frame():
	f += 1
	if f == 4:
		run()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)


func run() -> void:
	main.start_game()
	main.state = "game"
	main.tut_show = ""
	main.tut_queue.clear()
	main.director_cd = 100000000    # no ambient drip / set pieces inside the test
	main.elite_force = ""
	main._clear_field()
	tac = main.tactics
	main.player.position = Vector2(300.0, 360.0)
	seed(20261215)

	# --- A/B: registration + squadron grouping --------------------------------
	var a = main._spawn_of("chaser")            # edge spawn -> joins a squadron
	var b = main._spawn_of("chaser")
	var c = main._spawn_of("chaser")
	var d = main._spawn_of("chaser")            # 4th opener -> fresh squadron
	_check("A: spawn registers tactics", tac.tac.has(a.get_instance_id()), true)
	_check("B: first three share squad 1", int(tac.tac[a.get_instance_id()].squad), 1)
	_check("B: squad size 3", int(tac.squads[1].members.size()), 3)
	_check("B: fourth opens squad 2", int(tac.tac[d.get_instance_id()].squad), 2)
	_check("B: pincer lanes alternate", "%d/%d/%d" % [int(tac.tac[a.get_instance_id()].lane), \
			int(tac.tac[b.get_instance_id()].lane), int(tac.tac[c.get_instance_id()].lane)], "-1/1/-1")
	_check("B: column lane shared", int(tac.tac[d.get_instance_id()].lane), 0)
	_check("B: pattern cycle", "%s/%s" % [tac.squads[1].pattern, tac.squads[2].pattern], "pincer/column")

	# --- C: flank lanes + peel-to-pursuit ----------------------------------------
	main.player.position = Vector2(300.0, 360.0)
	a.position = Vector2(1100.0, 360.0)        # far: rides lane -1 (above)
	var aim_a: Vector2 = tac.aim(a, main.player.position)
	_check("C: far flanker rides lane", "%d/%d" % [int(aim_a.x), int(aim_a.y)], "300/210")
	a.position = Vector2(450.0, 360.0)         # inside FLANK_HOME: peels to pursuit
	aim_a = tac.aim(a, main.player.position)
	_check("C: close flanker pursues", "%d/%d" % [int(aim_a.x), int(aim_a.y)], "300/360")
	d.position = Vector2(1100.0, 360.0)        # column member (lane 0): no lane ride
	aim_a = tac.aim(d, main.player.position)
	_check("C: column never lanes", "%d/%d" % [int(aim_a.x), int(aim_a.y)], "300/360")
	var solo = main._spawn_of("chaser", Vector2(700.0, 360.0))   # explicit -> solo flyer
	_check("C: solo has no squad", int(tac.tac[solo.get_instance_id()].squad), -1)

	# --- D: squadron lead aim (focus fire) ----------------------------------------
	main._clear_field()
	tac.reset()
	var s1 = main._spawn_of("sniper")
	var s2 = main._spawn_of("nova")
	_check("D: shooter pair shares squad", int(tac.tac[s1.get_instance_id()].squad), \
			int(tac.tac[s2.get_instance_id()].squad))
	main.player.vel = Vector2(0.0, 6.0)
	var aim_s: Vector2 = tac.aim(s1, main.player.position)
	_check("D: squadron shooter leads", "%d/%d" % [int(aim_s.x), int(aim_s.y)], "300/432")
	main.player.vel = Vector2.ZERO
	aim_s = tac.aim(s1, main.player.position)
	_check("D: no lead when player still", "%d/%d" % [int(aim_s.x), int(aim_s.y)], "300/360")

	# --- E: volley snap ------------------------------------------------------------
	s1.state = "aim"          # sniper mid-charge
	s1.charge = 20
	s2.fire_timer = 15.0      # nova near-ready
	tac.on_shot(s2)           # nova fires... (in real play its timer resets, so emulate)
	s2.fire_timer = 95.0      # ...outside the snap window
	tac.step()                # snap pass runs on the next fixed step
	_check("E: near-ready charge snaps", int(s1.charge), 0)
	_check("E: firer stays outside window", float(s2.fire_timer), 95.0)
	s1.charge = 90            # far from ready
	tac.on_shot(s2)
	tac.step()
	_check("E: far charge not snapped", int(s1.charge), 90)

	# --- F: hurt-and-back-off ----------------------------------------------------------
	main._clear_field()
	tac.reset()
	var r1 = main._spawn_of("nova")            # BALANCE2: (12+2*lvl)*4 = 56 at level 1 / normal
	_check("F: nova registers denominator", float(tac.tac[r1.get_instance_id()].maxhp), 56.0)
	r1.position = Vector2(700.0, 300.0)
	r1.hp = 1                                  # 33% <= 40% threshold
	tac.on_hurt(r1)
	_check("F: hurt triggers disengage", int(tac.tac[r1.get_instance_id()].hurt_t) > 0, true)
	for _i in range(5):
		tac.post_step(r1)
	_check("F: disengage pushes back", r1.position.x, 707.5)
	var ht := int(tac.tac[r1.get_instance_id()].hurt_t)
	tac.on_hurt(r1)                            # on cooldown: no re-trigger
	_check("F: cooldown blocks re-trigger", int(tac.tac[r1.get_instance_id()].hurt_t), ht)
	var r2 = main._spawn_of("bulwark")         # tanks are committed
	r2.hp = 1
	tac.on_hurt(r2)
	_check("F: tank never disengages", int(tac.tac[r2.get_instance_id()].hurt_t), 0)

	# --- G: elite tiers ride the N2 promotion ---------------------------------------------
	main._clear_field()
	tac.reset()
	main.elite_force = "champion"
	var g1 = main._spawn_of("chaser")
	main.elite_force = ""
	_check("G: ambient elite is tier 1", int(tac.tac[g1.get_instance_id()].tier), 1)
	main.player.position = Vector2(300.0, 360.0)
	g1.position = Vector2(1100.0, 360.0)
	var aim_g: Vector2 = tac.aim(g1, main.player.position)
	_check("G: tier widens the lane", "%d/%d" % [int(aim_g.x), int(aim_g.y)], "300/165")
	var hp_before := int(g1.hp)
	main._promote_elite(g1)
	_check("G: promotion sets tier 2", int(tac.tac[g1.get_instance_id()].tier), 2)
	_check("G: promotion heals", int(g1.hp), int(ceil(float(hp_before) * 1.6)))
	g1.hp = 1
	tac.on_hurt(g1)
	_check("G: tier 2 recovers faster", int(tac.tac[g1.get_instance_id()].hurt_t), 63)

	# --- H: promotion is junk-proof (no max_hp field on ambient enemies) ----------------------
	var bare = load("res://triangle_chaser.gd").new()
	bare.hp = 5
	bare.position = Vector2(600.0, 300.0)
	main._promote_elite(bare)
	_check("H: bare enemy promotes", int(bare.hp), 8)
	_check("H: bare enemy keeps no max_hp", "max_hp" in bare, false)
	_check("H: bare enemy tier 2", int(tac.tac[bare.get_instance_id()].tier), 2)

	# --- I: live step_game smoke ----------------------------------------------------------------
	main._clear_field()
	tac.reset()
	for k in ["chaser", "dart", "sniper", "nova", "skitter"]:
		main._spawn_of(k)
	main.player.invuln = 100000
	for _i in range(150):
		main.step_game()
	var finite := true
	for e in main.enemies:
		if not is_finite(e.position.x) or not is_finite(e.position.y):
			finite = false
	_check("I: 150 live steps stay finite", finite, true)
	for e in main.enemies.duplicate():
		e.queue_free()
		main.enemies.erase(e)
	for _i in range(3):
		main.step_game()
	_check("I: dead field prunes squadrons", tac.squads.is_empty(), true)
	_check("I: dead field prunes states", tac.tac.is_empty(), true)

	# --- J: start_game reset ----------------------------------------------------------------------
	main.start_game()
	_check("J: new run rewinds the clock", tac.step_i, 0)
	var all_reg := true
	for e in main.enemies:
		if not tac.tac.has(e.get_instance_id()):
			all_reg = false
	_check("J: fresh spawns register clean", all_reg, true)
