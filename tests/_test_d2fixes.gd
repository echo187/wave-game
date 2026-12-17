extends SceneTree
# D2 live-playtest fix list (2026-12-16) — headless checks for F1-F8:
#   F1 AEGIS row layout: SLAM label + recharge bar clear of the last hex
#      (shield pips AND overshield), old overlapping formula is gone
#   F2 settings overlay geometry: 13 rows fit, footer below last desc, wide
#      description column (no CONTROLS blurb clipping)
#   F3 run-track BOSS charge row hidden while a boss bar is up
#   F4 pause footer lists the real pause bindings (ESC / P), not ESC / ESC
#   F5 F1-F12 key names (F11 FULLSCREEN, no raw KEY 4194342)
#   F6 no ghost run HUD behind the title-opened hangar
#   F7 fuel pickup toast colour lifted toward white (dark hue readable)
#   F8 charge shot FX: tight 4-spark burst + 2 rings on launch, smaller /
#      rarer wind-up motes (no stacked pink rectangle column)
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-56s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
	if fw == null:
		return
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
		2:
			run_checks()
			cleanup()
			quit(1 if fails > 0 else 0)

func _clear_particles() -> void:
	for p in main.particles.duplicate():
		p.queue_free()
	main.particles.clear()

func _clear_bullets() -> void:
	for b in main.bullets.duplicate():
		b.queue_free()
	main.bullets.clear()

func run_checks() -> void:
	print("=== D2 fix list F1-F8 ===")
	var G = root.get_node("Game")
	var C = root.get_node("Controls")
	var hud = main.hud

	# --- F1: AEGIS row layout ---------------------------------------------
	var l30: Dictionary = hud.aegis_row_layout(3, 0)
	check("F1 3 pips: hex end 132.5", l30["hex_end"], 132.5)
	check("F1 3 pips: SLAM clear of hexes", float(l30["slam_x"]) > float(l30["hex_end"]), true)
	check("F1 3 pips: bar clear of SLAM label", float(l30["bar_x"]) > float(l30["slam_end"]), true)
	check("F1 3 pips: SLAM x 142", l30["slam_x"], 142.0)
	var no_overlap := true
	for sm in range(1, 6):
		for os in range(0, 4):
			var lay: Dictionary = hud.aegis_row_layout(sm, os)
			if float(lay["slam_x"]) <= float(lay["hex_end"]):
				no_overlap = false
			if float(lay["bar_x"]) <= float(lay["slam_end"]):
				no_overlap = false
	check("F1 layout no overlap (1-5 pips, 0-3 overshield)", no_overlap, true)
	var ov2: Dictionary = hud.aegis_row_layout(3, 2)
	check("F1 overshield extends the row (end 168.5)", ov2["hex_end"], 168.5)
	check("F1 overshield SLAM x 178", ov2["slam_x"], 178.0)
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("F1 draw uses aegis_row_layout", hsrc.find("var arow: Dictionary = aegis_row_layout(p.shield_max, p.overshield)") >= 0, true)
	check("F1 old SLAM formula gone", hsrc.find("16.0 + p.shield_max * 18.0 + 52.0") < 0, true)
	check("F1 old recharge formula gone", hsrc.find("54.0 + p.shield_max * 18.0 + 6.0") < 0, true)
	check("F1 overshield stacks after shield pips", hsrc.find("AEGIS_HEX_X0 + float(p.shield_max + i) * AEGIS_HEX_STEP") >= 0, true)

	# --- F2: settings overlay geometry ------------------------------------
	check("F2 13 settings rows", main.SETTINGS_OPTS.size(), 13)
	var slay: Dictionary = main.settings_ui.settings_row_layout(main.SETTINGS_OPTS.size())
	check("F2 row height 34 at 13 rows", slay["row_h"], 34.0)
	check("F2 footer below last description", float(slay["footer_y"]) > float(slay["last_desc_bottom"]), true)
	check("F2 footer on screen (<720)", float(slay["footer_y"]) < 720.0, true)
	check("F2 desc column wide (560)", slay["desc_w"], 560.0)
	check("F2 desc width ends before value column", 245.0 + float(slay["desc_w"]) < 900.0, true)
	check("F2 12-row fallback still fits", float(main.settings_ui.settings_row_layout(12)["footer_y"]) < 720.0, true)
	var ssrc := FileAccess.get_file_as_string("res://settings_ui.gd")
	check("F2 draw uses layout helper", ssrc.find("var lay: Dictionary = settings_row_layout(rows.size())") >= 0, true)
	check("F2 desc draws at desc_w", ssrc.find("rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, desc_w, 12") >= 0, true)
	check("F2 footer uses layout y", ssrc.find("hud._center(f, cx, float(lay[\"footer_y\"])") >= 0, true)

	# --- F3: run-track boss charge row vs boss bar ------------------------
	var b0 = main.boss
	var b20 = main.boss2
	main.boss = null
	main.boss2 = null
	check("F3 no boss: charge row shown", hud.run_track_show_boss_bar(), true)
	var dummy := Node.new()
	main.boss = dummy
	check("F3 boss alive: charge row hidden", hud.run_track_show_boss_bar(), false)
	main.boss = null
	main.boss2 = dummy
	check("F3 duo boss alive: charge row hidden", hud.run_track_show_boss_bar(), false)
	main.boss = b0
	main.boss2 = b20
	dummy.free()
	check("F3 run track gates the row", hsrc.find("if run_track_show_boss_bar():") >= 0, true)
	check("F3 helper checks both bosses", hsrc.find("func run_track_show_boss_bar() -> bool:\n\treturn game.boss == null and game.boss2 == null") >= 0, true)

	# --- F4: pause footer bindings ----------------------------------------
	check("F4 ESC name", C.binding_name({"kind": "key", "code": KEY_ESCAPE}), "ESC")
	check("F4 P name", C.binding_name({"kind": "key", "code": KEY_P}), "P")
	check("F4 pause footer uses binding_names", hsrc.find("\"%s  resume      %s  fullscreen\" % [Controls.binding_names(\"pause\")") >= 0, true)
	check("F4 old ESC/ESC expression gone", hsrc.find("Controls.key_label(\"pause\") if Controls.matches(\"pause\", Controls.K_KEY, KEY_P)") < 0, true)

	# --- F5: F1-F12 key names ---------------------------------------------
	var fn_ok := true
	var fn_keys := [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12]
	for i in fn_keys.size():
		var want := "F%d" % (i + 1)
		if C.binding_name({"kind": "key", "code": int(fn_keys[i])}) != want:
			fn_ok = false
	check("F5 all F1-F12 named", fn_ok, true)
	check("F5 F11 is F11", C.binding_name({"kind": "key", "code": KEY_F11}), "F11")
	var csrc := FileAccess.get_file_as_string("res://controls.gd")
	check("F5 KEY_NAMES has F1..F12", csrc.find("KEY_F11: \"F11\", KEY_F12: \"F12\"") >= 0, true)

	# --- F6: no ghost HUD behind title hangar -----------------------------
	check("F6 title hangar hides run HUD", hud.hangar_shows_game(true, true), false)
	check("F6 live hangar shows run HUD", hud.hangar_shows_game(true, false), true)
	check("F6 no player hides run HUD", hud.hangar_shows_game(false, false), false)
	check("F6 draw dispatch uses helper", hsrc.find("if hangar_shows_game(game.player != null, bool(game.hangar_from_title)):") >= 0, true)
	check("F6 hangar overlay uses helper", hsrc.find("if game.state == \"hangar\" and hangar_shows_game(game.player != null, bool(game.hangar_from_title)):") >= 0, true)

	# --- F7: fuel toast contrast ------------------------------------------
	var dark := Color(0.7, 0.3, 1.0)
	var lit: Color = main.fuel_toast_color(dark)
	check("F7 toast colour rises toward white", lit.r > dark.r and lit.g > dark.g and lit.b >= dark.b, true)
	check("F7 toast luminance up", (lit.r + lit.g + lit.b) > (dark.r + dark.g + dark.b) + 0.5, true)
	check("F7 toast green channel lifted (0.685)", lit.g, 0.685)
	check("F7 white stays white", main.fuel_toast_color(Color.WHITE), Color.WHITE)
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	check("F7 fuel pickup toast uses helper", msrc.find("fuel_toast_color(fcol)") >= 0, true)

	# --- F8: charge shot FX -------------------------------------------------
	main.settings_ui.particles = true
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	_clear_particles()
	_clear_bullets()
	main.fire_charge()
	var sp_n := 0
	var rg_n := 0
	for p in main.particles:
		if bool(p.as_spark):
			sp_n += 1
		if bool(p.as_ring):
			rg_n += 1
	check("F8 charge launch: 8 sparks (4 muzzle + 4 cone)", sp_n, 8)
	check("F8 charge launch: 2 clean rings", rg_n, 2)
	check("F8 charge launch: 10 particles total", main.particles.size(), 10)
	check("F8 charge launch: still 1 charge bullet", main.bullets.size(), 1)
	_clear_particles()
	main.spawn_converge(Vector2(300, 300), Color(1.0, 0.4, 1.0), 2, 20.0, 2.5)
	check("F8 converge size override spawns 2", main.particles.size(), 2)
	check("F8 converge size override applied", main.particles[0].size, 2.5)
	_clear_particles()
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	check("F8 wind-up cadence 8 ticks", psrc.find("if charge > 0.12 and fx_tick % 8 == 0:") >= 0, true)
	check("F8 wind-up 3 small motes", psrc.find("g2.spawn_converge(nose_pt, cc, 3, 18.0 + 10.0 * charge, 2.8)") >= 0, true)
	check("F8 fire_charge uses 4 cone sparks", msrc.find("spawn_sparks_dir(nose, Color(1.0, 0.9, 0.6), 4, fwd)") >= 0, true)
	check("F8 old 10-spark cone gone", msrc.find("spawn_sparks_dir(nose, Color(1.0, 0.9, 0.6), 10, fwd)") < 0, true)
	G.challenge_clear()

	print("D2 FIXES FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)

func cleanup() -> void:
	root.get_node("Game").challenge_clear()
	mt.new_game()
	main.state = "title"
	main.menu_mode = "main"
	restore_all()
