extends SceneTree
# D2 walk second-pass fixes (2026-12-17) — headless checks for F9-F12:
#   F9  title HANGAR purchases survive title NEW GAME (NEW GAME starts a new
#       run with the current profile); pause NEW GAME still wipes to fresh
#   F10 start_game() clears hangar_from_title, so H mid-run opens the live bay
#       (RESUME / SAVE) even after a title-HANGAR visit
#   F11 HULLS picker draws a cursor from hull_menu_index, separate from ACTIVE
#   F12 toast baseline moves above the logo on menu/hangar screens (34) and
#       stays below the run track / boss bars in gameplay (66 / 82 / 104)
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

func run_checks() -> void:
	print("=== D2 walk 2 fixes F9-F12 ===")
	var G = root.get_node("Game")
	var hud = main.hud
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")

	# --- F9: title HANGAR purchases survive title NEW GAME ---------------
	main.state = "menu"
	main.menu_mode = "main"
	main.menu_index = 0
	main.confirm_opt = ""
	mt.essence = 500
	mt.ranks = {"hull": 2}
	mt.unlocked_weapons = ["nova_burst"]
	mt.equipped_weapon = "nova_burst"
	mt.fuel = {"nova_burst": 12}
	mt.fuel_ranks = {"nova_burst": 1}
	mt.nuke_stock = 1
	mt.ship_hull = "merkaba"
	mt.overclock_tokens = 1
	mt.tut_seen = {"thruster": true}
	main._select_option("new_game")
	check("F9 title NEW GAME first press arms confirm", main.confirm_opt, "new_game")
	check("F9 first press does not start or wipe", main.state, "menu")
	check("F9 first press keeps essence", mt.essence, 500)
	main._select_option("new_game")
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	check("F9 title NEW GAME second press starts run", main.state, "game")
	check("F9 title NEW GAME keeps essence", mt.essence, 500)
	check("F9 title NEW GAME keeps upgrade ranks", mt.rank_of("hull"), 2)
	check("F9 title NEW GAME keeps unlocked weapons", mt.unlocked_weapons.has("nova_burst"), true)
	check("F9 title NEW GAME keeps equipped weapon", mt.equipped_weapon, "nova_burst")
	check("F9 title NEW GAME keeps fuel stock", mt.fuel.get("nova_burst", 0), 12)
	check("F9 title NEW GAME keeps fuel ranks", mt.fuel_ranks.get("nova_burst", 0), 1)
	check("F9 title NEW GAME keeps nuke stock", mt.nuke_stock, 1)
	check("F9 title NEW GAME keeps hull pick", mt.ship_hull, "merkaba")
	check("F9 title NEW GAME flies picked hull", main.player.hull, "merkaba")
	check("F9 title NEW GAME arms overclock token", G.overclock_tokens, 1)
	check("F9 title NEW GAME spent token stock", mt.overclock_tokens, 0)
	check("F9 title NEW GAME keeps tutorial seen", mt.tut_seen.has("thruster"), true)
	check("F9 title NEW GAME subtitle updated", hsrc.find("\"start a new run  -  keeps essence + upgrades\"") >= 0, true)

	# pause NEW GAME is still the full profile reset ("abandon ... fresh")
	main.state = "paused"
	main.menu_mode = "main"
	main.confirm_opt = ""
	var popts: Array = main.pause_options()
	var ng_i := popts.find("new_game")
	check("F9 pause menu has NEW GAME", ng_i >= 0, true)
	main.menu_index = ng_i
	main._handle_pause_acts(["confirm"])
	check("F9 pause NEW GAME first press arms", main.confirm_opt, "new_game")
	main._handle_pause_acts(["confirm"])
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	check("F9 pause NEW GAME resets essence", mt.essence, 0)
	check("F9 pause NEW GAME resets ranks", mt.ranks.is_empty(), true)
	check("F9 pause NEW GAME resets weapons", mt.unlocked_weapons.is_empty(), true)
	check("F9 pause NEW GAME resets fuel", mt.fuel.is_empty(), true)
	check("F9 pause NEW GAME resets nuke stock", mt.nuke_stock, 0)
	check("F9 pause NEW GAME resets hull", mt.ship_hull, "sierpinski")
	check("F9 pause NEW GAME flies default hull", main.player.hull, "sierpinski")
	check("F9 pause NEW GAME clears overclock tokens", G.overclock_tokens, 0)
	check("F9 pause NEW GAME resets tutorial seen", mt.tut_seen.is_empty(), true)

	# --- F10: hangar_from_title never leaks into a run -------------------
	check("F10 start_game clears flag", main.hangar_from_title, false)
	main.hangar_from_title = true
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	check("F10 leaked flag cleared by start_game", main.hangar_from_title, false)
	var opts_live: Array = main.hangar_options()
	check("F10 live bay offers RESUME", opts_live.has("resume"), true)
	check("F10 live bay offers SAVE", opts_live.has("save"), true)
	check("F10 live bay hides title BACK", opts_live.has("back"), false)
	main.state = "game"
	main.menu_mode = "main"
	main._dispatch_acts(["hangar"], true, false)
	check("F10 H opens hangar mid-run", main.state, "hangar")
	check("F10 mid-run H is not title hangar", main.hangar_from_title, false)
	var opts_mid: Array = main.hangar_options()
	check("F10 mid-run H bay offers RESUME", opts_mid.has("resume"), true)
	check("F10 mid-run H bay offers SAVE", opts_mid.has("save"), true)
	check("F10 mid-run H bay hides title BACK", opts_mid.has("back"), false)
	check("F10 mid-run H bay hides HULL picker", opts_mid.has("hull"), false)
	main._handle_hangar_acts(["back"])
	check("F10 ESC returns to the run", main.state, "game")
	main.state = "menu"
	main.menu_mode = "main"
	main.confirm_opt = ""
	main._select_option("hangar")
	check("F10 title HANGAR sets flag", main.hangar_from_title, true)
	check("F10 title bay offers BACK", main.hangar_options().has("back"), true)
	check("F10 title bay hides RESUME", main.hangar_options().has("resume"), false)
	main._select_option("back")
	check("F10 title bay back clears flag", main.hangar_from_title, false)

	# --- F11: HULLS picker cursor ---------------------------------------
	check("F11 picker draws cursor from hull_menu_index",
			hsrc.find("var cur: bool = i == int(game.hull_menu_index)") >= 0, true)
	check("F11 cursor diamond drawn", hsrc.find("if cur:\n\t\t\t_diamond(cx - 260.0 - 16.0, ry + 42.0, 6.0") >= 0, true)
	check("F11 ACTIVE still follows equipped hull",
			hsrc.find("var sel: bool = str(h[\"id\"]) == Meta.ship_hull") >= 0, true)
	main.state = "hangar"
	main.hangar_from_title = true
	main.menu_mode = "hull"
	mt.ship_hull = "sierpinski"
	main.hull_menu_index = 0
	main._handle_hull_acts(["move_down"])
	check("F11 S moves cursor to row 1", main.hull_menu_index, 1)
	main._handle_hull_acts(["confirm"])
	check("F11 confirm equips cursored hull", mt.ship_hull, "merkaba")
	main._handle_hull_acts(["move_down"])
	check("F11 cursor can differ from ACTIVE row", main.hull_menu_index != 1, true)
	main._handle_hull_acts(["move_down"])
	check("F11 cursor wraps to row 0", main.hull_menu_index, 0)

	# --- F12: toast baseline vs logo / boss bars -------------------------
	main.state = "game"
	main.boss = null
	main.boss2 = null
	check("F12 game no boss -> 66", hud.toast_y(), 66.0)
	var dummy := Node.new()
	main.boss = dummy
	check("F12 game one boss -> 82", hud.toast_y(), 82.0)
	main.boss2 = dummy
	check("F12 game duo boss -> 104", hud.toast_y(), 104.0)
	main.boss = null
	main.boss2 = null
	dummy.free()
	main.state = "hangar"
	check("F12 hangar/shop toast above logo -> 34", hud.toast_y(), 34.0)
	main.state = "menu"
	check("F12 title toast above logo -> 34", hud.toast_y(), 34.0)
	check("F12 toast draw uses helper", hsrc.find("toast_y(), game.toast_text, 13, tc") >= 0, true)
	G.challenge_clear()

	print("D2 WALK 2 FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)

func cleanup() -> void:
	root.get_node("Game").challenge_clear()
	mt.new_game()
	main.state = "menu"
	main.menu_mode = "main"
	main.hangar_from_title = false
	restore_all()
