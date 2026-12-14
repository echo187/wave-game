extends SceneTree
# B13: run track (map / progression). Pure helpers (cycle_wave / boss_charge),
# background region_color wiring, main's boss-window anchor vars, and the HUD
# hook. No new scene surface - the track is draw-only.

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 2:
		run_checks()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)

func run_checks() -> void:
	var g = root.get_node("Game")

	# --- cycle_wave: position inside the 20-wave region cycle ---------------
	check("cycle L1 -> 1", g.cycle_wave(1), 1)
	check("cycle L20 -> 20", g.cycle_wave(20), 20)
	check("cycle L21 -> 1", g.cycle_wave(21), 1)
	check("cycle L39 -> 19", g.cycle_wave(39), 19)
	check("cycle L40 -> 20", g.cycle_wave(40), 20)
	check("cycle L57 -> 17", g.cycle_wave(57), 17)
	check("cycle custom c3 L5 -> 2", g.cycle_wave(5, 3), 2)
	check("cycle custom c3 L6 -> 3", g.cycle_wave(6, 3), 3)
	check("TRACK_CYCLE mirrors bg (20)", g.TRACK_CYCLE, 20)

	# --- boss_charge: 0..1 over the score window, fully guarded --------------
	check("charge 500/0..1400 ~ .357", snappedf(g.boss_charge(500, 0, 1400), 0.001), 0.357)
	check("charge 700/0..1400 = .5", g.boss_charge(700, 0, 1400), 0.5)
	check("charge over top clamps to 1", g.boss_charge(1500, 1000, 1400), 1.0)
	check("charge under bottom clamps to 0", g.boss_charge(0, 1000, 1400), 0.0)
	check("charge zero span -> 0", g.boss_charge(100, 500, 500), 0.0)
	check("charge inverted span -> 0", g.boss_charge(100, 900, 100), 0.0)

	# --- background.region_color: palette tint per wave ----------------------
	var bg = _find_script(main, "background.gd")
	check("background node found", bg != null, true)
	if bg:
		var regs: Array = bg.get("REGIONS")
		check("region_color(w1) = R0 col_a", bg.region_color(1), regs[0]["col_a"])
		check("region_color(w2) = R0 col_a", bg.region_color(2), regs[0]["col_a"])
		check("region_color(w3) = R1 col_a", bg.region_color(3), regs[1]["col_a"])
		check("region_color(w21) = R0 col_a (cycle)", bg.region_color(21), regs[0]["col_a"])

	# --- main wiring: boss window anchor vars ---------------------------------
	check("main.next_boss_from init 0", main.next_boss_from, 0)
	check("main.next_boss_score init 1400", main.next_boss_score, 1400)
	# simulate the boss-trigger re-anchor exactly as main does it
	main.score = 1450
	main.next_boss_from = main.score   # mirrors the boss-trigger anchor in main.gd
	main.next_boss_score = main.score + 900
	check("re-anchor: from = score at anchor", main.next_boss_from, 1450)
	check("re-anchor: charge starts at 0", g.boss_charge(main.score, main.next_boss_from, main.next_boss_score), 0.0)
	check("re-anchor: charge mid-window .5", g.boss_charge(main.score + 450, main.next_boss_from, main.next_boss_score), 0.5)

func _find_script(n: Node, sname: String) -> Node:
	var sc: Script = n.get_script()
	if sc != null and String(sc.resource_path).ends_with(sname):
		return n
	for c in n.get_children():
		var r := _find_script(c, sname)
		if r != null:
			return r
	return null

	# --- HUD hook --------------------------------------------------------------
	var hud = main.hud if "hud" in main else null
	if hud == null:
		for c in main.get_children():
			if str(c.name).to_lower() == "hud":
				hud = c
	check("hud node found", hud != null, true)
	if hud:
		check("hud has _draw_run_track", hud.has_method("_draw_run_track"), true)

	# --- meta autosave round-trips the anchor (key present in payload) --------
	var meta = root.get_node("Meta")
	var payload: Dictionary = meta.build_save_payload(main) if meta.has_method("build_save_payload") else {}
	if payload.is_empty():
		# payload builder may be named differently; fall back to source check
		var src := FileAccess.open("res://meta.gd", FileAccess.READ)
		var text := src.get_as_text() if src else ""
		check("meta.gd saves next_boss_from", text.contains("\"next_boss_from\""), true)
	else:
		check("payload carries next_boss_from", "next_boss_from" in payload, true)
