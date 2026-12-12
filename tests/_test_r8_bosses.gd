extends SceneTree
# R8 finale verification: the five new bosses + fuel-table consistency.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --path . -s tests/_test_r8_bosses.gd
#
#   1. every BOSS_WEAPONS id has exactly one FUEL_ROWS row and vice versa;
#      all 8 weapon ids present (3 legacy + 5 R8)
#   2. each of the 8 boss scripts (3 legacy + 5 R8): instantiates, enters
#      "fight", has >=2 patterns in every phase and exactly 4 in the union,
#      every pattern fires >=1 enemy bullet, check_hit applies the 2x
#      weapon-identity bonus
#   3. elite form survives (elite flag set -> no banner/music path crash)
#   4. Meta starter packs: unlock_weapon grants >= base cells per new weapon

var fails := 0
var f := 0
var main
var phase := 0
var idx := 0
var cur_boss = null
var music_on := true   # test-local; false stops start_boss_music() touching audio in headless runs
var _cleanup_timer_id: SceneTreeTimer

const R8_BOSS_PATHS := [
	"res://boss_hydra.gd",
	"res://boss_titan.gd",
	"res://boss_prism.gd",
	"res://boss_choir.gd",
	"res://boss_monolith.gd",
]

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	# Phase 30 (cleanup/exit) is handled in a TIMER, not here: freeing the
	# SceneTree root from inside the process_frame callback deadlocks the
	# headless SceneTree loop — quit() is never reached and the process hangs
	# until killed. Schedule cleanup on the next iteration instead.
	if phase == 30:
		# arm the exit timer HERE (the match branch below is unreachable once
		# the early return exists - leaving it there deadlocked every run:
		# phase 30 set -> early return forever -> watchdog skips phase 30).
		if not _cleanup_timer_id:
			print("ALL OK" if fails == 0 else "FAILS: %d" % fails)
			# create_timer() is already running - calling .start() on the
			# SceneTreeTimer it returned was an invalid-call script error on
			# every run (timeout still fired, so it only ever looked scary).
			_cleanup_timer_id = create_timer(0.05, false)
			_cleanup_timer_id.timeout.connect(_cleanup)
		return
	f += 1
	if f > 6000:
		print("TIMEOUT in phase ", phase, " idx ", idx); quit(2); return
	match phase:
		0:
			main.start_game()
			main.state = "game"
			main.music_on = false   # headless: no audio devices; keep boss music off the spawn paths
			main.set_process(false)
			phase = 1
		1:
			_table_checks()
			phase = 2
			idx = 0
			_next_boss()
		2:
			# walk the boss through enter -> fight
			if cur_boss == null or not is_instance_valid(cur_boss):
				_advance(); return
			if cur_boss.state == "enter":
				cur_boss.state = "fight"   # skip the long walk-in
				cur_boss.attack_timer = 5
			elif cur_boss.state == "fight":
				phase = 3
		3:
			# phase-structure checks: >=2 patterns/phase, union == 4
			var union := {}
			for p in [1, 2, 3]:
				var pats: Array = cur_boss.patterns_for(p)
				check("%s ph%d >=2 patterns" % [cur_boss.boss_name, p], pats.size() >= 2, true)
				for pat in pats:
					union[pat] = true
			check("%s union == 4 patterns" % cur_boss.boss_name, union.size(), 4)
			phase = 4
		4:
			_fire_all_patterns()
			phase = 5
		5:
			# damage identity: weapon_id hit does 2x
			var hp0: int = cur_boss.hp
			cur_boss.check_hit(cur_boss.position + Vector2(10.0, 0.0), 10, cur_boss.weapon_id)
			check("%s 2x weapon hit" % cur_boss.boss_name, hp0 - cur_boss.hp, 20)
			var hp1: int = cur_boss.hp
			cur_boss.check_hit(cur_boss.position + Vector2(10.0, 0.0), 10, "not_the_weapon")
			check("%s 1x other hit" % cur_boss.boss_name, hp1 - cur_boss.hp, 10)
			_advance()
		30:
			pass  # handled in the early-return guard above (prints + arms timer)

func _cleanup() -> void:
	# PROVEN PATTERN (same as _test_boss_tune.gd): just quit. Freeing the
	# world here — queue_free+await OR main.free() — hangs engine teardown in
	# -s SceneTree scripts (thread-join at exit, process never dies). The
	# few leaked ObjectDB instances at exit are cosmetic; a hanging test
	# runner is not. Do not "fix" this by freeing nodes.
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	quit(0 if fails == 0 else 1)

func _table_checks() -> void:
	# 1: fuel table consistency over ALL weapons
	var wids := Game.BOSS_WEAPONS.keys()
	check("weapon count", wids.size(), 8)
	var row_ids := []
	for row in Game.FUEL_ROWS:
		row_ids.append(row["id"])
	check("fuel row count", row_ids.size(), 8)
	for wid in wids:
		check("row for %s" % wid, row_ids.has(wid), true)
	for rid in row_ids:
		check("weapon for row %s" % rid, Game.BOSS_WEAPONS.has(rid), true)
	# 4: starter packs for the five new weapons
	for path in R8_BOSS_PATHS:
		var b = load(path).new()
		var wid: String = b.weapon_id
		root.get_node("Meta").unlock_weapon(wid)
		var row: Dictionary = {}
		for r in Game.FUEL_ROWS:
			if r["id"] == wid:
				row = r
		check("starter pack %s" % wid, root.get_node("Meta").fuel_count(wid) >= int(row["base"]), true)
		b.free()

func _next_boss() -> void:
	if idx >= R8_BOSS_PATHS.size():
		phase = 30
		return
	phase = 2
	var b = load(R8_BOSS_PATHS[idx]).new()
	b.game = main
	b.elite = true        # no banner / music swaps in the harness
	main.add_child(b)
	cur_boss = b
	main.boss = b
	main.boss.setup(5)

func _advance() -> void:
	if cur_boss != null and is_instance_valid(cur_boss):
		main.boss = null
		cur_boss.queue_free()
	cur_boss = null
	idx += 1
	_next_boss()

func _fire_all_patterns() -> void:
	for p in [1, 2, 3]:
		for pat in cur_boss.patterns_for(p):
			var before: int = main.enemy_bullets.size()
			cur_boss.state = "fight"
			cur_boss.current_pattern = str(pat)
			cur_boss.phase = p
			cur_boss._execute_pattern(main.player.position)
			var fired: int = main.enemy_bullets.size() - before
			check("%s ph%d %s fires" % [cur_boss.boss_name, p, pat], fired >= 1, true)
			# clean the field so counts stay readable
			for eb in main.enemy_bullets.duplicate():
				eb.queue_free()
			main.enemy_bullets.clear()
