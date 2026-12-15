extends SceneTree
# Boss-pacing retune (2026-12-09) verification:
#   1. first boss / gap constants + boss_gap() formula
#   2. charge-shot damage to bosses halved (boss_damage_for), floor of 1,
#      normal bullets untouched
#   3. escalation ladder (2026-12-09 retune #2): bosses 1-3 solo, no
#      escorts; escorts from the 4th boss; duos from BOSS_DUO_LEVEL (10)
#      with the FIRST duo escort-free; boss elites in the standard pool
#      from BOSS_ELITE_LEVEL (15)

var fails := 0
var f := 0
var main
var phase := 0
var wait := 0
var base_enemies := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-40s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	main.set_tutorial = false  # TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f > 2400 and phase < 90:
		print("TIMEOUT in phase ", phase); quit(2); return
	match phase:
		0:
			main.start_game()
			main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
			main.tut_queue.clear()
			main.state = "game"
			phase = 1
		1:
			check("first boss threshold", main.next_boss_score, 1400)
			check("gap L1", main.boss_gap(), 1550)          # 1400+150*1
			# boss_gap() reads the DIRECTOR level (main.level)
			main.level = 8
			check("gap L8", main.boss_gap(), 2600)          # 1400+1200
			main.level = 60
			check("gap capped", main.boss_gap(), 6000)
			main.level = 1
			phase = 2
		2:
			# charge halving via the helper - dict bullets are fine (duck-typed)
			# R8: stubs carry "pierce" too - boss_damage_for reads b.pierce
			# (dot access on a Dict without the key is a hard error, and the
			# normal/hyper dicts fall through to it; charge short-circuits).
			check("charge 10 -> 5", main.boss_damage_for({"type": "charge", "dmg": 10, "pierce": true}), 5)
			check("charge 45 -> 22", main.boss_damage_for({"type": "charge", "dmg": 45, "pierce": true}), 22)
			check("charge 1 -> 1 (floor)", main.boss_damage_for({"type": "charge", "dmg": 1, "pierce": true}), 1)
			check("normal 12 -> 12", main.boss_damage_for({"type": "normal", "dmg": 12, "pierce": false}), 12)
			check("hyper 4 -> 4", main.boss_damage_for({"type": "hyper", "dmg": 4, "pierce": false}), 4)
			phase = 3
		3:
			# first boss at director level 1: solo, no escorts
			main.level = 1
			main.score = main.next_boss_score
			phase = 4; wait = 30
		4:
			if main.boss != null:
				check("L1: no duo yet", main.boss2 == null, true)
				wait = 300
				base_enemies = main.enemies.size()
				phase = 5
		5:
			wait -= 1
			if wait == 0:
				check("boss1 L1: no spawns", main.enemies.size(), base_enemies)
				# jump to the duo gate as boss #4 (first duo must be escort-free)
				main.boss.queue_free()
				main.boss = null
				main.boss_count = 3
				main.level = 10
				main.score = main.next_boss_score
				phase = 6; wait = 30
		6:
			if main.boss != null and main.boss2 != null and main.boss_count == 4:
				check("duo partners differ", main.boss.boss_name != main.boss2.boss_name, true)
				check("first duo tracked", main.duo_count, 1)
				wait = 400
				base_enemies = main.enemies.size()
				phase = 7
		7:
			wait -= 1
			if wait == 0:
				check("first duo: no escorts", main.enemies.size(), base_enemies)
				# clear the duo and re-trigger: second duo DOES draw escorts
				main.boss.queue_free()
				main.boss = null
				main.boss2.queue_free()
				main.boss2 = null
				main.score = main.next_boss_score
				phase = 8; wait = 30
		8:
			if main.boss != null and main.boss2 != null and main.boss_count == 5:
				check("second duo tracked", main.duo_count, 2)
				wait = 700
				base_enemies = main.enemies.size()
				phase = 9
		9:
			wait -= 1
			if wait == 0:
				check("second duo: escorts spawn", main.enemies.size() > 0, true)
				# boss archetypes join the standard pool at BOSS_ELITE_LEVEL
				main.level = 15
				for _i in 400:
					main.spawn_enemy()
				# duck-typed on the elite flag: class_name refs here would create
				# a static dep on boss.gd, which the -s loader compiles before
				# autoloads exist (poisons the boss script for the whole run)
				var seen := 0
				for e in main.enemies:
					if e.get("elite") == true:
						seen += 1
				check("L15 pool: boss elites appear", seen > 0, true)
				# ...and never below it
				main.level = 10
				for _i in 400:
					main.spawn_enemy()
				var seen_lo := 0
				for e in main.enemies:
					if e.get("elite") == true:
						seen_lo += 1
				check("L10 pool: no new elites", seen_lo, seen)
				print("---")
				print("FAILS: ", fails)
				quit(0 if fails == 0 else 1)
