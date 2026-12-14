extends SceneTree
# B6 (v7 T10): endless escalation — elite variants from wave 20.
#   Part 1 coverage: elite_chance ramp + cap, elite_roll purity (floor,
#   force bypass, cap boundary), elite_tint separation, and the spawn
#   integration via the elite_force test hook: armored = 2x hp + bigger
#   hitbox, champion = 1.3x hp + elite_speed 1.25, both pay double essence,
#   level floor respected when not forced.
# NOTE: Game autoload resolves inside main.tscn runs (see _test_slam);
# here we also reach it through the loaded Game autoload singleton.

var fails := 0
var f := 0
var main
var p

func check(label: String, got, want) -> void:
	var ok: bool
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_FLOAT, TYPE_INT]:
		ok = absf(float(got) - float(want)) < 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	# --- pure-function phase (no scene needed) ---
	var gc = load("res://game_constants.gd").new()
	check("chance: below floor", gc.elite_chance(19), 0.0)
	check("chance: at floor", gc.elite_chance(20), 0.10)
	check("chance: +5 levels", gc.elite_chance(25), 0.20)
	check("chance: capped", gc.elite_chance(60), 0.50)
	check("roll: floor blocks", gc.elite_roll(19, 0.0), "")
	check("roll: r over chance", gc.elite_roll(20, 0.11), "")
	check("roll: r under chance", gc.elite_roll(20, 0.0) != "", true)
	check("roll: cap boundary out", gc.elite_roll(40, 0.51), "")
	check("roll: force overrides floor", gc.elite_roll(1, 0.99, "champion"), "champion")
	check("roll: force garbage ignored", gc.elite_roll(1, 0.99, "boss"), "")
	var c0 := Color(0.2, 1.0, 0.9)
	check("tint: plain identity", gc.elite_tint(c0, "") == c0, true)
	var ta: Color = gc.elite_tint(c0, "armored")
	var tc: Color = gc.elite_tint(c0, "champion")
	check("tint: armored reddens", ta.r > c0.r and ta.g < c0.g, true)
	check("tint: champion golds", tc.r > c0.r and tc.b < c0.b, true)
	check("tint: armored != champion", ta == tc, false)

	# --- scene phase ---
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
			main.start_game()
			p = main.player
			p.invuln = 100000   # the arena is busy; we only inspect spawns
		2:
			_spawn_phase()
			quit(1 if fails > 0 else 0)

func _spawn_phase() -> void:
	# baseline chaser at level 25, no force: p(chance)=0.2, so to make the
	# hp ratio assertions exact we spawn plain with force="" AND rely on the
	# guard below (retry until a plain one lands).
	main.level = 25
	var plain
	for _i in 40:
		main.elite_force = ""
		plain = _spawn_chaser()
		if plain != null and plain.elite_kind == "":
			break
		plain = null
	if plain == null:
		check("plain chaser landed", false, true)
	else:
		check("plain chaser clean", plain.elite_kind, "")
		check("plain speed mult", plain.elite_speed, 1.0)
	# armored: force at level 5 — force bypasses the floor (documented)
	main.elite_force = "armored"
	var arm = _spawn_chaser()
	main.elite_force = ""
	if arm != null and plain != null:
		check("armored kind", arm.elite_kind, "armored")
		check("armored hp x2", arm.hp >= int(ceil(float(plain.hp) * 2.0)) - 1, true)
		check("armored essence x2", arm.shard_base >= plain.shard_base * 2, true)
	# champion
	main.elite_force = "champion"
	var chm = _spawn_chaser()
	main.elite_force = ""
	if chm != null and plain != null:
		check("champion kind", chm.elite_kind, "champion")
		check("champion hp x1.3", chm.hp >= int(ceil(float(plain.hp) * 1.3)) - 1, true)
		check("champion speed 1.25", chm.elite_speed, 1.25)
		check("champion essence x2", chm.shard_base >= plain.shard_base * 2, true)
	# floor respected without force: level 5, many rolls, zero elites
	main.level = 5
	var leaked := 0
	for _i in 30:
		var e = _spawn_chaser()
		if e != null and e.elite_kind != "":
			leaked += 1
	check("floor: zero elites under 20", leaked, 0)
	# toast fires once
	check("elite toast fired", main.elite_toasted, true)

func _spawn_chaser():
	var n0: int = main.enemies.size()
	main._spawn_of("chaser", Vector2(-1.0, -1.0))
	if main.enemies.size() == n0:
		return null
	return main.enemies[main.enemies.size() - 1]
