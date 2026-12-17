extends SceneTree
# Tier 2 #15 (2026-12-16) — elite affixes (tinted variants with an affix):
#   - Game.ELITE_AFFIXES: 3 rows (frenzy / vital / lucky) with name, desc,
#     speed, hp, drop, tint; ELITE_AFFIX_CHANCE 0.5
#   - roll_elite_affix(force, r): force pins a valid id, garbage -> "", r >=
#     chance -> "", r below -> a valid id
#   - elite_tint(base, kind, affix): old 2-arg results unchanged; an affix
#     blends its hue on top (distinct per affix)
#   - spawn integration via elite_force + elite_affix_force hooks:
#     armored+vital = 2x hp x1.30, champion+frenzy = 1.3x hp + elite_speed
#     1.25 x 1.18, armored+lucky = drop_chance x2 (clamped), meta elite_affix,
#     toast "ELITE VARIANT - ARMORED VITAL"
#   - pinned elite_force without affix force keeps exact old stats (B6 contract)
#   - affix force alone without an elite does nothing
#   - source wiring: main rolls + stamps meta before add_world, world3d reads it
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

func spawn_chaser():
	var n0: int = main.enemies.size()
	main._spawn_of("chaser", Vector2(-1.0, -1.0))
	if main.enemies.size() == n0:
		return null
	return main.enemies[main.enemies.size() - 1]

func run_checks() -> void:
	print("=== Tier 2 #15 elite affixes ===")
	var G = root.get_node("Game")
	# --- table ----------------------------------------------------------------
	check("ELITE_AFFIX_CHANCE", G.ELITE_AFFIX_CHANCE, 0.5)
	check("3 elite affixes", G.ELITE_AFFIXES.size(), 3)
	var rows_ok := true
	var tints := []
	for id in G.ELITE_AFFIXES:
		var a: Dictionary = G.ELITE_AFFIXES[id]
		for k in ["name", "desc", "speed", "hp", "drop", "tint"]:
			if not a.has(k):
				rows_ok = false
		if str(a.get("name", "")) == "" or str(a.get("desc", "")) == "":
			rows_ok = false
		if float(a.get("speed", 1.0)) <= 0.0 or float(a.get("hp", 1.0)) <= 0.0 or float(a.get("drop", 1.0)) <= 0.0:
			rows_ok = false
		tints.append(a.get("tint"))
	check("every affix row complete", rows_ok, true)
	var uniq_tints := {}
	for t in tints:
		uniq_tints[t] = true
	check("3 distinct affix tints", uniq_tints.size(), 3)
	check("frenzy speeds 1.18", float(G.ELITE_AFFIXES["frenzy"]["speed"]), 1.18)
	check("frenzy hp 1.0", float(G.ELITE_AFFIXES["frenzy"]["hp"]), 1.0)
	check("vital hp 1.30", float(G.ELITE_AFFIXES["vital"]["hp"]), 1.30)
	check("lucky drop x2", float(G.ELITE_AFFIXES["lucky"]["drop"]), 2.0)

	# --- roll helper ----------------------------------------------------------
	check("force vital -> vital", G.roll_elite_affix("vital"), "vital")
	check("force lucky -> lucky", G.roll_elite_affix("lucky"), "lucky")
	check("garbage force -> empty", G.roll_elite_affix("bogus"), "")
	check("r at chance -> empty", G.roll_elite_affix("", 0.5), "")
	check("r over chance -> empty", G.roll_elite_affix("", 0.9), "")
	var rolled: String = G.roll_elite_affix("", 0.49)
	check("r under chance -> valid affix", G.ELITE_AFFIXES.has(rolled), true)
	var all_valid := true
	for _i in 20:
		if not G.ELITE_AFFIXES.has(G.roll_elite_affix("", 0.0)):
			all_valid = false
	check("20 rolls all valid", all_valid, true)

	# --- tint -----------------------------------------------------------------
	var c0 := Color(0.2, 1.0, 0.9)
	check("plain tint unchanged", G.elite_tint(c0, "") == c0, true)
	var ta: Color = G.elite_tint(c0, "armored")
	var tc: Color = G.elite_tint(c0, "champion")
	check("armored tint unchanged (2-arg)", ta == c0.lerp(Color(0.55, 0.12, 0.12), 0.55), true)
	check("champion tint unchanged (2-arg)", tc == c0.lerp(Color(1.0, 0.78, 0.15), 0.60), true)
	var taf: Color = G.elite_tint(c0, "armored", "frenzy")
	var tav: Color = G.elite_tint(c0, "armored", "vital")
	check("affix changes the tint", taf != ta, true)
	check("different affixes -> different tints", taf != tav, true)
	check("unknown affix ignored", G.elite_tint(c0, "armored", "bogus") == ta, true)
	var tp: Color = G.elite_tint(c0, "", "lucky")
	check("affix tint on a plain base differs", tp != c0, true)

	# --- spawn integration ----------------------------------------------------
	main.level = 5   # below ELITE_FROM_LEVEL: no natural elites
	main.elite_force = ""
	main.elite_affix_force = ""
	var plain = spawn_chaser()
	check("plain chaser spawned", plain != null, true)
	if plain != null:
		check("plain: no elite kind", plain.elite_kind, "")
		check("plain: no affix meta", plain.has_meta("elite_affix"), false)
		check("plain: elite_speed 1.0", plain.elite_speed, 1.0)

	# armored + vital (2x hp then x1.30)
	main.elite_force = "armored"
	main.elite_affix_force = "vital"
	main.elite_toasted = false
	main.toast_text = ""
	var arm = spawn_chaser()
	if arm != null and plain != null:
		check("armored+vital: kind", arm.elite_kind, "armored")
		check("armored+vital: meta affix", str(arm.get_meta("elite_affix", "")), "vital")
		check("armored+vital: hp = ceil(2x * 1.3)", arm.hp, int(ceil(float(int(ceil(float(plain.hp) * 2.0))) * 1.30)))
		check("armored+vital: speed unchanged", arm.elite_speed, 1.0)
		check("armored+vital: drop unchanged", arm.drop_chance, plain.drop_chance)
		check("armored+vital: essence x2", arm.shard_base, plain.shard_base * 2)
		check("toast names kind + affix", main.toast_text, "ELITE VARIANT - ARMORED VITAL")
	else:
		check("armored+vital chaser spawned", false, true)

	# champion + frenzy (1.3x hp, speed 1.25 * 1.18)
	main.elite_force = "champion"
	main.elite_affix_force = "frenzy"
	var chm = spawn_chaser()
	if chm != null and plain != null:
		check("champion+frenzy: kind", chm.elite_kind, "champion")
		check("champion+frenzy: meta affix", str(chm.get_meta("elite_affix", "")), "frenzy")
		check("champion+frenzy: hp = ceil(1.3x)", chm.hp, int(ceil(float(plain.hp) * 1.3)))
		check_near("champion+frenzy: speed 1.25 x 1.18", chm.elite_speed, 1.25 * 1.18)
		check("champion+frenzy: essence x2", chm.shard_base, plain.shard_base * 2)
	else:
		check("champion+frenzy chaser spawned", false, true)

	# armored + lucky (drop chance x2, clamped)
	main.elite_force = "armored"
	main.elite_affix_force = "lucky"
	var lck = spawn_chaser()
	if lck != null and plain != null:
		check("armored+lucky: meta affix", str(lck.get_meta("elite_affix", "")), "lucky")
		check_near("armored+lucky: drop x2 clamped", lck.drop_chance, clampf(float(plain.drop_chance) * 2.0, 0.0, 1.0))
		check("armored+lucky: hp = 2x (no hp mod)", lck.hp, int(ceil(float(plain.hp) * 2.0)))
	else:
		check("armored+lucky chaser spawned", false, true)

	# pinned elite_force without affix force keeps exact old B6 stats
	main.elite_force = "armored"
	main.elite_affix_force = ""
	var arm0 = spawn_chaser()
	if arm0 != null and plain != null:
		check("pinned armored: kind", arm0.elite_kind, "armored")
		check("pinned armored: no affix meta", arm0.has_meta("elite_affix"), false)
		check("pinned armored: hp exactly 2x", arm0.hp, int(ceil(float(plain.hp) * 2.0)))
		check("pinned armored: speed 1.0", arm0.elite_speed, 1.0)
	else:
		check("pinned armored chaser spawned", false, true)

	# affix force alone (no elite) does nothing
	main.elite_force = ""
	main.elite_affix_force = "vital"
	var lone = spawn_chaser()
	if lone != null:
		check("low level + affix force: still plain", lone.elite_kind, "")
		check("low level + affix force: no meta", lone.has_meta("elite_affix"), false)
	main.elite_force = ""
	main.elite_affix_force = ""

	# --- source wiring ---------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var wsrc := FileAccess.get_file_as_string("res://world3d.gd")
	check("main rolls the affix with the hook", msrc.contains("ea = Game.roll_elite_affix(elite_affix_force, randf())"), true)
	check("main stamps meta before add_world", msrc.contains("e.set_meta(\"elite_affix\", ea)   # before add_world: tint bakes here"), true)
	check("main passes affix to _apply_elite", msrc.contains("_apply_elite(e, ek, ea)"), true)
	check("world3d reads the affix meta", wsrc.contains("str(n.get_meta(\"elite_affix\", \"\")) if n != null else \"\")"), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
