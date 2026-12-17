extends SceneTree
# Tier 1 #11 (2026-12-16) — graze phase meter + PHANTOM AIM upgrade:
#   - Game constants: GRAZE_RADIUS 34, GRAZE_NEED 6, PHANTOM_AIM_DMG_BONUS 1,
#     PHANTOM_AIM_CD_STEP 6, PHANTOM_AIM_CD_MIN 18
#   - Game.LEVEL_BUFFS row phantom_aim (PHANTOM AIM, desc, color), pool 9
#   - player.add_graze(): accumulates points, banks one phase charge every
#     GRAZE_NEED, keeps the remainder, holds at cap (phase_max), rejects <= 0
#   - main._register_graze(): play only, sparks, bank toast + ring
#   - live enemy-bullet path in step_game: near-miss (26 px) = 1 graze once per
#     shot, 36 px = no graze, point-blank hit (10 px) = no graze
#   - player PHANTOM AIM API: stacks, dmg bonus, fire interval per stack + floor
#   - main._phantom_volley(): 0 stacks = both phantoms aim at the same target;
#     stacks = each phantom aims at its own nearest target, damage 1 + stacks
#   - step_game volley interval uses phantom_fire_interval()
#   - HUD graze bar wiring + source wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
	fw.store_string(text)
	fw.close()

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak") or fn.ends_with(".tmp"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			if fr:
				backups.append(["user://" + fn, fr.get_as_text()])
				fr.close()
			d.remove(fn)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak") or fn.ends_with(".tmp"):
				d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _initialize() -> void:
	mt = root.get_node("Meta")
	_snapshot_all()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
			main.spawn_timer = -99999
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func clear_field() -> void:
	for e in main.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()
	for eb in main.enemy_bullets.duplicate():
		if is_instance_valid(eb):
			eb.queue_free()
	main.enemy_bullets.clear()
	for b in main.bullets.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	main.bullets.clear()

func run_checks() -> void:
	print("=== Tier 1 #11 graze phase meter + PHANTOM AIM upgrade ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")
	# --- constants ------------------------------------------------------------
	check("GRAZE_RADIUS", G.GRAZE_RADIUS, 34.0)
	check("GRAZE_NEED", G.GRAZE_NEED, 6)
	check("PHANTOM_AIM_DMG_BONUS", G.PHANTOM_AIM_DMG_BONUS, 1.0)
	check("PHANTOM_AIM_CD_STEP", G.PHANTOM_AIM_CD_STEP, 6)
	check("PHANTOM_AIM_CD_MIN", G.PHANTOM_AIM_CD_MIN, 18)
	check("graze radius > hit radius 18", G.GRAZE_RADIUS > 18.0, true)

	# --- buff table -----------------------------------------------------------
	check("LEVEL_BUFFS has phantom_aim", G.LEVEL_BUFFS.has("phantom_aim"), true)
	var row: Dictionary = G.LEVEL_BUFFS.get("phantom_aim", {})
	check("card name PHANTOM AIM", str(row.get("name", "")), "PHANTOM AIM")
	check("card has desc", str(row.get("desc", "")) != "", true)
	check("card has color", row.has("color"), true)
	check("pool has 9 buffs", G.LEVEL_BUFFS.size(), 9)

	# --- player graze API -----------------------------------------------------
	var p0 = P.new()
	check_near("fresh graze meter 0", p0.graze_meter, 0.0)
	check("zero/negative graze rejected", p0.add_graze(0.0), false)
	check("negative graze rejected", p0.add_graze(-2.0), false)
	check_near("meter stays 0 after rejects", p0.graze_meter, 0.0)
	for i in 5:
		check("graze %d: no bank yet" % (i + 1), p0.add_graze(1.0), false)
	check_near("5 grazes = meter 5", p0.graze_meter, 5.0)
	check("6th graze banks a charge", p0.add_graze(1.0), true)
	check("charges 1 after bank", p0.phase_charges, 1)
	check_near("meter reset to 0", p0.graze_meter, 0.0)
	# remainder is kept (partial meter carries over)
	p0.graze_meter = 5.5
	check("partial over needs banks", p0.add_graze(1.0), true)
	check_near("remainder 0.5 kept", p0.graze_meter, 0.5)
	check("charges 2", p0.phase_charges, 2)
	p0.graze_meter = 0.0
	for i in 6:
		p0.add_graze(1.0)
	check("charges 3 (at max)", p0.phase_charges, 3)
	# at cap the meter holds full and banks nothing until a charge is spent
	p0.graze_meter = 0.0
	for i in 5:
		p0.add_graze(1.0)
	check("at cap: 6th graze does not bank", p0.add_graze(1.0), false)
	check("at cap: charges stay 3", p0.phase_charges, 3)
	check_near("at cap: meter holds at GRAZE_NEED", p0.graze_meter, float(G.GRAZE_NEED))
	p0.phase_charges = 2
	p0.graze_meter = 5.0
	check("spent charge: next graze banks immediately", p0.add_graze(1.0), true)
	check("charges back to 3", p0.phase_charges, 3)
	check_near("meter reset after bank", p0.graze_meter, 0.0)

	# --- player PHANTOM AIM API -----------------------------------------------
	var p1 = P.new()
	check("no stacks", p1.phantom_aim_stacks(), 0)
	check_near("no stacks: dmg bonus 0", p1.phantom_dmg_bonus(), 0.0)
	check("no stacks: interval 42", p1.phantom_fire_interval(), 42)
	for s in range(1, 5):
		p1.run_buffs = {"phantom_aim": s}
		check("stacks %d" % s, p1.phantom_aim_stacks(), s)
		check_near("stacks %d: dmg bonus %d" % [s, s], p1.phantom_dmg_bonus(), float(s))
		check("stacks %d: interval" % s, p1.phantom_fire_interval(), maxi(G.PHANTOM_AIM_CD_MIN, 42 - 6 * s))
	p1.run_buffs = {"phantom_aim": 10}
	check("stacks 10: interval floors at 18", p1.phantom_fire_interval(), 18)

	# --- main._register_graze (state guard + FX) ------------------------------
	var p = main.player
	p.position = Vector2(400.0, 300.0)
	p.vel = Vector2.ZERO
	p.phase_charges = 0
	p.phase_max = 3
	p.graze_meter = 0.0
	main.state = "paused"
	check("paused: graze refused", main._register_graze(p.position), false)
	check_near("paused: meter untouched", p.graze_meter, 0.0)
	main.state = "game"
	main.toast_text = ""
	check("play: graze accepted", main._register_graze(p.position), false)
	check_near("play: meter 1", p.graze_meter, 1.0)
	p.graze_meter = 5.0
	main.toast_text = ""
	main.toast_t = 0.0
	check("play: 6th graze banks", main._register_graze(p.position), true)
	check("play: charge 1", p.phase_charges, 1)
	check("play: bank toast", main.toast_text, "GRAZE - PHASE CHARGE BANKED")
	check("play: toast timer armed", main.toast_t > 0.0, true)

	# --- live enemy-bullet graze path in step_game ----------------------------
	clear_field()
	main.state = "game"
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	main.spawn_timer = -99999
	main.director_cd = 100000000
	main.setpiece = ""
	main.setpiece_script = []
	main.score = 0
	main.next_boss_score = 999999
	p.position = Vector2(400.0, 300.0)
	p.vel = Vector2.ZERO
	p.invincible = 0
	p.invuln = 0
	p.phase_timer = 0.0
	p.phase_charges = 0
	p.graze_meter = 0.0
	p.shield_hp = 3
	p.overshield = 0
	main.lives = 3
	main.spawn_enemy_bullet(p.position + Vector2(26.0, 0.0), Vector2.ZERO)
	main.step_game()
	check_near("near-miss 26 px: 1 graze", p.graze_meter, 1.0)
	check("near-miss: no hit (invuln 0)", p.invuln, 0)
	main.step_game()
	check_near("same shot again: still 1 graze", p.graze_meter, 1.0)
	clear_field()
	main.spawn_enemy_bullet(p.position + Vector2(36.0, 0.0), Vector2.ZERO)
	main.step_game()
	check_near("36 px (outside): no graze", p.graze_meter, 1.0)
	clear_field()
	main.spawn_enemy_bullet(p.position + Vector2(10.0, 0.0), Vector2.ZERO)
	main.step_game()
	check_near("point-blank 10 px hit: no graze", p.graze_meter, 1.0)
	check("point-blank hit landed", p.invuln > 0, true)
	# bank through the live path
	clear_field()
	p.invuln = 0
	p.graze_meter = 5.0
	main.toast_text = ""
	main.spawn_enemy_bullet(p.position + Vector2(26.0, 0.0), Vector2.ZERO)
	main.step_game()
	check("live bank: charge 1", p.phase_charges, 1)
	check_near("live bank: meter 0", p.graze_meter, 0.0)
	check("live bank: toast", main.toast_text, "GRAZE - PHASE CHARGE BANKED")
	clear_field()

	# --- phantom volley: default vs PHANTOM AIM -------------------------------
	p.position = Vector2(400.0, 300.0)
	p.facing = 0.0
	p.phase_timer = p.PHASE_DUR
	p.phase_charges = 1
	p.run_buffs = {}
	p.invincible = 999999
	main.state = "game"
	main._spawn_of("dart", Vector2(390.0, 100.0))
	main._spawn_of("dart", Vector2(390.0, 500.0))
	# 0 stacks: both phantoms fire the SAME angle (at the player's nearest target)
	check("volley fires 2 shots (0 stacks)", main._phantom_volley(), 2)
	check("bullets spawned 2", main.bullets.size(), 2)
	var a0: float = main.bullets[0].vel.angle()
	var a1: float = main.bullets[1].vel.angle()
	check_near("0 stacks: both shots same angle", absf(wrapf(a0 - a1, -PI, PI)), 0.0, 0.001)
	check("0 stacks: dmg 1", main.bullets[0].dmg, 1)
	check("0 stacks: bullet type normal", str(main.bullets[0].type), "normal")
	# 1 stack: each phantom aims at its OWN nearest target (one up, one down)
	for b in main.bullets.duplicate():
		b.queue_free()
	main.bullets.clear()
	p.run_buffs = {"phantom_aim": 1}
	check("volley fires 2 shots (1 stack)", main._phantom_volley(), 2)
	check("bullets spawned 2 (1 stack)", main.bullets.size(), 2)
	var up := false
	var down := false
	for b in main.bullets:
		if b.vel.y < 0.0:
			up = true
		if b.vel.y > 0.0:
			down = true
	check("1 stack: one shot aims up", up, true)
	check("1 stack: one shot aims down", down, true)
	check("1 stack: dmg 2", main.bullets[0].dmg, 2)
	# 2 stacks: dmg 3
	for b in main.bullets.duplicate():
		b.queue_free()
	main.bullets.clear()
	p.run_buffs = {"phantom_aim": 2}
	check("volley fires 2 shots (2 stacks)", main._phantom_volley(), 2)
	check("2 stacks: dmg 3", main.bullets[0].dmg, 3)
	# no targets: hold fire
	for b in main.bullets.duplicate():
		b.queue_free()
	main.bullets.clear()
	clear_field()
	check("no targets: no volley", main._phantom_volley(), 0)
	check("no targets: no bullets", main.bullets.size(), 0)

	# --- step_game volley cadence uses phantom_fire_interval() -----------------
	clear_field()
	p.run_buffs = {"phantom_aim": 1}
	p.phase_timer = 100.0
	p.invincible = 999999
	main.phantom_fire_cd = 1
	main.spawn_timer = -99999
	main.step_game()
	check("step_game: 1-stack interval 36", main.phantom_fire_cd, 36)
	p.run_buffs = {}
	p.phase_timer = 0.0
	main.phantom_fire_cd = 0
	clear_field()

	# --- source wiring ---------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("graze meta stamped in bullet loop", msrc.contains("eb.set_meta(\"grazed\", true)"), true)
	check("graze calls _register_graze", msrc.contains("_register_graze(eb.position)"), true)
	check("volley helper used in step_game", msrc.contains("phantom_fire_cd = player.phantom_fire_interval()   # #11 PHANTOM AIM"), true)
	check("volley helper called", msrc.contains("_phantom_volley()"), true)
	check("hud draws graze meter bar", hsrc.contains("p.graze_meter / float(Game.GRAZE_NEED)"), true)

	main.reset_combo()
	main.state = "title"
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
