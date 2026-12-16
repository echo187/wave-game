extends SceneTree
# R7 Controls foundation verification (roadmap §0-v8 item 2):
#   autoload presence, defaults, action resolution, rebind conflict-swap,
#   unbind/restore, keybinds.json persistence round-trip, capture-mode
#   routing through the real main.gd handlers, and menu input behaving
#   identically under remapped keys. Runs from clean defaults: any pre-existing
#   user://keybinds.json is backed up, hidden for the run, and restored on exit
#   (so remapped keys on the user's machine cannot fail the defaults checks).

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

# Hide the live keybinds file so the defaults checks start from DEFAULTS;
# restore_file() puts the user's copy back at the end of the run.
func hide_user_keybinds() -> void:
	if not FileAccess.file_exists("user://keybinds.json"):
		return
	had_file = true
	var fr := FileAccess.open("user://keybinds.json", FileAccess.READ)
	if fr:
		backup = fr.get_as_text()
		fr.close()
	var d := DirAccess.open("user://")
	if d:
		d.remove("keybinds.json")

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	hide_user_keybinds()
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
			restore_file()
		8:
			quit(1 if fails > 0 else 0)

func press(kc: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = true
	main._unhandled_input(ev)

func restore_file() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	if had_file:
		var fw := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
		if fw:
			fw.store_string(backup)
	elif d.file_exists("keybinds.json"):
		d.remove("keybinds.json")

func run_tests() -> void:
	print("=== R7 controls foundation ===")
	# 1. autoload present, every PAGE action has a table entry
	check("Controls autoload exists", root.has_node("Controls"), true)
	var C = root.get_node("Controls")
	C._load()   # defaults: the live keybinds.json was hidden at boot
	var all_in_table := true
	for row in C.PAGE:
		if not C.binds.has(row[0]):
			all_in_table = false
	check("every PAGE action bound", all_in_table, true)
	# 2. defaults = today's bindings
	check("move_up primary W", C.primary("move_up").get("code", -1), KEY_W)
	check("boost SHIFT", C.primary("boost").get("code", -1), KEY_SHIFT)
	var chrono_mouse: Array = C.binds["chrono"].filter(func(b): return b.get("kind", "") == "mouse")
	check("chrono F primary, no mouse (R2)", C.primary("chrono").get("code", -1) == KEY_F and chrono_mouse.is_empty(), true)
	check("shield defaults to RMB (R1)", C.primary("shield").get("code", -1), MOUSE_BUTTON_RIGHT)
	check("pause ESC primary", C.primary("pause").get("code", -1), KEY_ESCAPE)
	# R5b: the equipped boss weapon fires on its own key — default E, and it
	# must NOT collide with any existing primary (E was free before this)
	check("secondary defaults to E", C.primary("secondary").get("code", -1), KEY_E)
	var e_conflicts: Array = C.actions_for_key(KEY_E).filter(func(a): return a != "secondary")
	check("E binds nothing else", e_conflicts.size(), 0)
	# 3. resolution
	# v4 keybind scheme: SPACE owns the new thruster action; fire is LMB-only
	check("actions_for_key(SPACE)", str(C.actions_for_key(KEY_SPACE)), str(["thruster", "confirm"]))
	check("actions_for_key(UP) has move_up", C.actions_for_key(KEY_UP).has("move_up"), true)
	check("actions_for_key(F11)", str(C.actions_for_key(KEY_F11)), str(["fullscreen"]))
	check("matches fire LMB", C.matches("fire", "mouse", MOUSE_BUTTON_LEFT), true)
	check("matches pause LMB", C.matches("pause", "mouse", MOUSE_BUTTON_LEFT), false)
	# 4. key labels
	check("label W", C.key_label("move_up"), "W")
	check("label fire LMB", C.key_label("fire"), "LMB")
	check("label SPACE thruster", C.key_label("thruster"), "SPACE")
	check("label RMB", C.binding_name({"kind": "mouse", "code": MOUSE_BUTTON_RIGHT}), "RMB")
	# 5. plain rebind frees the old primary
	C.rebind("move_up", {"kind": "key", "code": KEY_I})
	check("move_up -> I", C.primary("move_up").get("code", -1), KEY_I)
	check("W freed from move_up", C.actions_for_key(KEY_W).has("move_up"), false)
	check("arrow kept as alternate", C.actions_for_key(KEY_UP).has("move_up"), true)
	C.restore_defaults()
	check("restore_defaults W back", C.primary("move_up").get("code", -1), KEY_W)
	# 6. conflict auto-swap: boost is the only primary on SHIFT
	C.rebind("boost", {"kind": "key", "code": KEY_SHIFT})   # already there: no-op true
	check("rebind same is no-op", C.primary("boost").get("code", -1), KEY_SHIFT)
	C.rebind("boost", {"kind": "key", "code": KEY_F})       # F belongs to chrono
	check("boost took F", C.primary("boost").get("code", -1), KEY_F)
	check("chrono swapped to old boost", C.primary("chrono").get("code", -1), KEY_SHIFT)
	C.restore_defaults()
	# 7. unbind + rejected rebind on an unbound action's target
	C.unbind("music")
	check("music unbound", C.is_bound("music"), false)
	check("M no longer resolves", C.actions_for_key(KEY_M).has("music"), false)
	C.restore_defaults()
	# 8. persistence round-trip through keybinds.json
	C.rebind("move_left", {"kind": "key", "code": KEY_J})
	C.unbind("music")
	C._save()
	var C2 = C   # same autoload instance; force a reload from disk
	C2._load()
	check("reloaded move_left J", C2.primary("move_left").get("code", -1), KEY_J)
	check("reloaded music unbound", C2.is_bound("music"), false)
	check("unbound action survives reload", C2.binds["music"].size(), 0)
	C2.restore_defaults()
	# corrupt file -> defaults kept
	var fw := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	fw.store_string("{not json")
	fw.close()
	C2._load()
	check("corrupt file falls back to defaults", C2.primary("move_left").get("code", -1), KEY_A)
	# 8b. v1 -> v2 migration (R2): an old file with the RMB chrono mirror keeps
	#     its other bindings but loses the mouse entry on chrono
	var fw1 := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	fw1.store_string(JSON.stringify({"ver": 1, "binds": {
		"chrono": [{"kind": "key", "code": KEY_F}, {"kind": "mouse", "code": MOUSE_BUTTON_RIGHT}],
		"move_up": [{"kind": "key", "code": KEY_I}]}}))
	fw1.close()
	C2._load()
	check("v1 migrate: chrono F kept", C2.primary("chrono").get("code", -1), KEY_F)
	var v1_mouse: Array = C2.binds["chrono"].filter(func(b): return b.get("kind", "") == "mouse")
	check("v1 migrate: RMB mirror dropped", v1_mouse.size(), 0)
	check("v1 migrate: other binds kept", C2.primary("move_up").get("code", -1), KEY_I)
	# 8c. v2 -> v3 migration (R1): pre-RMB-claim files carry an empty shield;
	#     it now takes the RMB default while everything else survives
	var fw2 := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	fw2.store_string(JSON.stringify({"ver": 2, "binds": {
		"shield": [],
		"move_up": [{"kind": "key", "code": KEY_J}]}}))
	fw2.close()
	C2._load()
	check("v2 migrate: shield claims RMB", C2.primary("shield").get("code", -1), MOUSE_BUTTON_RIGHT)
	check("v2 migrate: other binds kept", C2.primary("move_up").get("code", -1), KEY_J)
	C2.restore_defaults()
	# 9. capture plumbing through the real handlers
	main.open_settings("menu")
	var i_ctrl: int = main.SETTINGS_OPTS.find("controls")
	main.settings_index = i_ctrl
	main._settings_cycle(i_ctrl)
	check("controls row opens page", main.ctrl_page, true)
	var i_mu: int = -1
	for r in C.PAGE.size():
		if C.PAGE[r][0] == "move_up":
			i_mu = r
	main.ctrl_index = i_mu                   # MOVE UP
	main._handle_controls_input(["confirm"]) # start capture
	check("capture mode on", main.ctrl_capture, true)
	main._capture_key(KEY_I)
	check("captured key -> I", C2.primary("move_up").get("code", -1), KEY_I)
	check("capture cleared after bind", main.ctrl_capture, false)
	main.ctrl_index = i_mu
	main.ctrl_capture = true
	main._capture_button(MOUSE_BUTTON_RIGHT) # right-click clears the TARGETED slot
	check("RMB clears targeted slot", C2.actions_for_key(KEY_I).has("move_up"), false)
	check("slot clear keeps alternates", C2.primary("move_up").get("code", -1), KEY_UP)
	check("capture cleared after clear", main.ctrl_capture, false)
	# move_up keeps its gamepad alternates now; clear an action with one slot
	var i_music := 0
	for r in C.PAGE.size():
		if C.PAGE[r][0] == "music":
			i_music = r
	main.ctrl_index = i_music
	main.ctrl_capture = true
	main.ctrl_slot = 0
	main._capture_button(MOUSE_BUTTON_RIGHT) # clear the only slot -> fully unbound
	check("repeated clear reaches unbound", C2.is_bound("music"), false)
	check("capture cleared after second clear", main.ctrl_capture, false)
	C2.restore_defaults()
	# 10. the real input path honours remapped keys: feed actual key events
	# through _unhandled_input. Pause was rebound to I (frees its ESC primary;
	# P stays as the untouched alternate).
	C2.rebind("pause", {"kind": "key", "code": KEY_I})
	main.state = "game"
	press(KEY_I)
	check("remapped I pauses", main.state, "paused")
	var mi: int = main.menu_index
	press(KEY_W)                          # W navigates the pause menu
	check("W navigates pause menu", main.menu_index != mi, true)
	press(KEY_ESCAPE)                     # ESC is no longer a pause key; as
	check("ESC no longer pauses", C2.actions_for_key(KEY_ESCAPE).has("pause"), false)
	check("ESC back resumes", main.state, "game")
	C2.restore_defaults()
	# 11. default key still behaves exactly as before
	main.state = "game"
	press(KEY_ESCAPE)
	check("default ESC pauses", main.state, "paused")
	press(KEY_ESCAPE)                     # ESC = back in the pause menu
	check("default ESC resumes", main.state, "game")
	# Alt+Enter fullscreen toggle (2026-12-14): both directions flip the flag
	var alt_ev := InputEventKey.new()
	alt_ev.keycode = KEY_ENTER
	alt_ev.alt_pressed = true
	alt_ev.pressed = true
	var fs0: bool = main.fullscreen_on
	main._unhandled_input(alt_ev)
	check("alt+enter toggles fullscreen", main.fullscreen_on, not fs0)
	main._unhandled_input(alt_ev)
	check("alt+enter toggles back", main.fullscreen_on, fs0)
	# Tutorial question card (2026-12-14 user ask: "the first card should ask
	# if you want tutorials on or off"): no title row any more, an "ask" card
	# exists, and _tut_ask() persists the answer both ways.
	check("no tutorial title row", main.title_options().has("tutorial"), false)
	check("ask card defined", main.TUT_CARDS.has(main.TUT_ASK), true)
	var tut0: bool = main.set_tutorial
	main._tut_ask(not tut0)
	check("ask YES/NO flips state", main.set_tutorial, not tut0)
	check("ask clears the card", main.tut_show, "")
	main._tut_ask(tut0)
	check("state restored", main.set_tutorial, tut0)
	# gating: with hints OFF no card queues; with hints ON it does
	main.tut_queue.clear()
	var saved_tut: bool = main.set_tutorial
	main.set_tutorial = false
	main._tut("pu_hole")
	check("hints OFF suppresses card", main.tut_queue.is_empty(), true)
	main.set_tutorial = true
	root.get_node("Meta").tut_seen.erase("pu_hole")
	main._tut("pu_hole")
	check("hints ON queues card", main.tut_queue.size() >= 1, true)
	main.tut_queue.clear()
	root.get_node("Meta").tut_seen.erase("pu_hole")
	main.set_tutorial = saved_tut
	main._save_settings()
	main.state = "menu"
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
