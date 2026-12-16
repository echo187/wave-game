extends SceneTree
# #16 NG+ boss affixes:
#   affix table + count curve (NG+0 none, NG+1-3 one, NG+4-6 two, NG+7+ three),
#   distinct valid seeded rolls, BossBase hooks (FRENZY attack pause, ARMORED
#   damage taken, VITAL max hp, HASTE wind-up), title tags, and the live boss
#   trigger applying affixes only when Game.ng_plus > 0. No saves touched.

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-42s got %-18s want %-18s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 3:
		run_tests()
		main.state = "menu"
		print("ALL PASS" if fails == 0 else "FAILURES: %d" % fails)
		quit(1 if fails > 0 else 0)

func run_tests() -> void:
	var G = root.get_node("Game")
	# 1. table + count curve
	check("4 affixes defined", G.BOSS_AFFIXES.size(), 4)
	var shape_ok := true
	for id in G.BOSS_AFFIXES:
		var a = G.BOSS_AFFIXES[id]
		if str(a.get("name", "")) == "" or str(a.get("desc", "")) == "":
			shape_ok = false
	check("every affix has name + desc", shape_ok, true)
	check("count NG+0 = 0", G.boss_affix_count(0), 0)
	check("count NG+1 = 1", G.boss_affix_count(1), 1)
	check("count NG+3 = 1", G.boss_affix_count(3), 1)
	check("count NG+4 = 2", G.boss_affix_count(4), 2)
	check("count NG+6 = 2", G.boss_affix_count(6), 2)
	check("count NG+7 = 3", G.boss_affix_count(7), 3)
	check("count NG+9 = 3", G.boss_affix_count(9), 3)
	check("count negative = 0", G.boss_affix_count(-2), 0)
	# seeded rolls: right size, distinct, valid, and varied
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var roll_ok := true
	var seen := {}
	for _i in 40:
		var roll: Array = G.roll_boss_affixes(9, rng)
		var uniq := {}
		for id in roll:
			if not G.BOSS_AFFIXES.has(id):
				roll_ok = false
			uniq[id] = true
		if roll.size() != 3 or uniq.size() != 3:
			roll_ok = false
		seen[str(roll)] = true
	check("NG+9 roll = 3 distinct valid", roll_ok, true)
	check("rolls vary", seen.size() > 1, true)
	check("NG+0 roll empty", G.roll_boss_affixes(0, rng).is_empty(), true)
	check("NG+4 roll size 2", G.roll_boss_affixes(4, rng).size(), 2)

	# 2. BossBase hooks
	var b = main._make_boss(3)   # Hydra
	b.setup(2)
	var base_hp: int = b.hp
	b.apply_affixes(["vital"])
	check("vital: hp x1.35", b.hp, int(ceil(float(base_hp) * 1.35)))
	check("vital: max_hp follows", b.max_hp, b.hp)
	b.apply_affixes(["frenzy", "frenzy", "bogus"])
	check("dedupe + unknown dropped", str(b.affixes), str(["frenzy"]))
	check("has_affix frenzy", b.has_affix("frenzy"), true)
	check("affix_names", b.affix_names(), "FRENZY")
	check("boss title tagged", main._boss_title(b), str(b.boss_name) + " [FRENZY]")
	var cd0: int = b.post_attack_cd()
	check("frenzy shortens pause", b.attack_cd(), int(ceil(float(cd0) * 0.78)))
	b.apply_affixes([])
	check("no affix: attack_cd = base", b.attack_cd(), cd0)
	check("no affix: plain title", main._boss_title(b), str(b.boss_name))

	var b2 = main._make_boss(0)   # Solstice
	b2.setup(2)
	var hp_a: int = b2.hp
	b2.check_hit(b2.position, 20)
	check("plain hit -20", hp_a - b2.hp, 20)
	b2.apply_affixes(["armored"])
	var hp_b: int = b2.hp
	b2.check_hit(b2.position, 20)
	check("armored hit -14", hp_b - b2.hp, 14)
	var hp_c: int = b2.hp
	b2.check_hit(b2.position, 20, str(b2.weapon_id))
	check("armored weapon-match hit -28", hp_c - b2.hp, 28)

	var b3 = main._make_boss(5)   # Prism
	b3.setup(2)
	b3.state = "fight"
	b3._schedule_attack()
	check("plain wind-up 22f", b3.telegraph_timer, 22)
	b3.apply_affixes(["haste"])
	b3.state = "fight"
	b3._schedule_attack()
	check("haste wind-up 18f", b3.telegraph_timer, 18)

	# 3. live boss trigger: NG+2 rolls 1 affix, NG+0 rolls none
	main.start_game()
	main.set_process(false)
	main.state = "game"
	main.tut_show = ""
	main.tut_queue.clear()
	main.music_on = false
	main.level = 1
	G.ng_plus = 2
	main.score = main.next_boss_score + 1.0
	main.step_game()
	check("boss spawned", main.boss != null, true)
	if main.boss != null:
		check("NG+2 boss has 1 affix", main.boss.affixes.size(), 1)
		check("affix id is valid", main.boss.affixes.size() == 1 and G.BOSS_AFFIXES.has(str(main.boss.affixes[0])), true)
		check("affix names non-empty", main.boss.affix_names() != "", true)
		check("hp = max_hp", main.boss.hp, main.boss.max_hp)
		main.boss.queue_free()
	main.boss = null
	main.boss2 = null
	G.ng_plus = 0
	main.next_boss_score = main.score + 1000.0
	main.score = main.next_boss_score
	main.step_game()
	check("second boss spawned", main.boss != null, true)
	if main.boss != null:
		check("NG+0 boss has no affixes", main.boss.affixes.size(), 0)
		check("NG+0 title plain", main._boss_title(main.boss), str(main.boss.boss_name))
	G.ng_plus = 0
