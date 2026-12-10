extends SceneTree
# Boss-pacing regression: no chains, real waves between bosses,
# region advances with wave, save/load never insta-spawns a boss.

var fails := 0
var f := 0
var main
var phase := 0
var wait := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-34s got %-7s want %-7s %s" % [label, got, want, "OK" if ok else "FAIL"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func kill_boss() -> void:
	if main.boss != null:
		main.boss.hp = 0
		main.boss.active = false

func _on_frame() -> void:
	f += 1
	match phase:
		0:
			main.start_game()
			main.state = "game"
			main.score = 600
			phase = 1
		1:
			if main.boss != null:
				check("boss1 spawned", true, true)
				check("boss_count", main.boss_count, 1)
				wait = 6; phase = 2
			elif f > 300:
				print("boss1 never spawned"); quit(2)
		2:
			wait -= 1
			if wait == 4:
				kill_boss()
			if main.boss == null and wait < 0:
				var gap := mini(3000, 600 + 60 * main.level)
				check("level after boss1", main.level, 2)
				check("threshold re-anchored", main.next_boss_score - main.score, gap)
				phase = 3; wait = 240
		3:
			wait -= 1
			if wait == 0:
				check("no boss chain (240f)", main.boss == null, true)
				main.score = main.next_boss_score
				phase = 4
		4:
			if main.boss != null and main.boss_count == 2:
				wait = 6; phase = 5
			elif f > 700:
				print("boss2 never spawned"); quit(2)
		5:
			wait -= 1
			if wait == 4:
				kill_boss()
			if main.boss == null and wait < 0:
				check("level after boss2", main.level, 3)
				var bg = main.bg
				check("bg node exists", bg != null, true)
				if bg != null:
					check("region at wave3", bg.region_idx, bg.region_for_wave(3))
					check("region advanced", bg.region_idx != 0, true)
				phase = 6; wait = 60
		6:
			wait -= 1
			if wait == 0:
				var bg = main.bg
				if bg != null:
					check("crossfade running", bg.fade > 0.0, true)
				# legacy-format save (no pacing fields) must not insta-chain
				var mn = root.get_node_or_null("Meta")
				if mn == null:
					mn = load("res://meta.gd").new()
					root.add_child(mn)
				mn._apply({"score": 5000, "level": 6}, main)
				main.state = "game"
				check("legacy load: thresh>score", main.next_boss_score > main.score, true)
				check("legacy load: boss_count", main.boss_count, 5)
				phase = 7; wait = 150
		7:
			wait -= 1
			if wait == 0:
				check("load: no insta-boss", main.boss == null, true)
				check("load: threshold > score", main.next_boss_score > main.score, true)
				if root.has_node("Meta"):
					root.get_node("Meta").delete_autosave()  # test wrote none, but be safe
				if fails == 0:
					print("PACING PASS")
				else:
					print("PACING FAILURES: ", fails)
				quit(1 if fails > 0 else 0)
	if f > 4000:
		print("stalled at phase ", phase); quit(2)
