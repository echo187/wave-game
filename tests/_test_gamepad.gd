extends SceneTree
# #3+#6 gamepad pass:
#   defaults (stick = move, RT fire, LT shield, A confirm/thruster, B back...),
#   resolution helpers, binding names, rebind/capture + persistence + v4->v5
#   migration, and the real event path (pad buttons/axes through _unhandled_input:
#   pause, menus, stick navigation, fire press/release, tutorial card, levelup
#   card, CONTROLS capture).
# Runs from clean defaults: any user://keybinds.json is backed up and restored.

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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

func pad(btn: int, pressed: bool = true) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = pressed
	main._unhandled_input(ev)

func pad_tap(btn: int) -> void:
	pad(btn, true)
	pad(btn, false)

func axis(ax: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = ax
	ev.axis_value = v
	main._unhandled_input(ev)

func run_tests() -> void:
	print("=== #3+#6 gamepad pass ===")
	var C = root.get_node("Controls")
	C._load()   # defaults: the live keybinds.json was hidden at boot

	# 1. defaults
	check("stick up = move_up", C.actions_for_axis(JOY_AXIS_LEFT_Y, -1).has("move_up"), true)
	check("stick right = move_right", C.actions_for_axis(JOY_AXIS_LEFT_X, 1).has("move_right"), true)
	check("dpad down = move_down", C.actions_for_joy_button(JOY_BUTTON_DPAD_DOWN).has("move_down"), true)
	check("RT = fire", C.actions_for_axis(JOY_AXIS_TRIGGER_RIGHT, 1).has("fire"), true)
	check("LT = shield", C.actions_for_axis(JOY_AXIS_TRIGGER_LEFT, 1).has("shield"), true)
	check("RB = secondary", C.actions_for_joy_button(JOY_BUTTON_RIGHT_SHOULDER).has("secondary"), true)
	check("LB = boost", C.actions_for_joy_button(JOY_BUTTON_LEFT_SHOULDER).has("boost"), true)
	check("A = thruster", C.actions_for_joy_button(JOY_BUTTON_A).has("thruster"), true)
	check("A = confirm", C.actions_for_joy_button(JOY_BUTTON_A).has("confirm"), true)
	check("B = back", C.actions_for_joy_button(JOY_BUTTON_B).has("back"), true)
	check("START = pause", C.actions_for_joy_button(JOY_BUTTON_START).has("pause"), true)
	check("Y = chrono", C.actions_for_joy_button(JOY_BUTTON_Y).has("chrono"), true)
	check("X = phase", C.actions_for_joy_button(JOY_BUTTON_X).has("phase"), true)
	check("L3 = nuke", C.actions_for_joy_button(JOY_BUTTON_LEFT_STICK).has("nuke"), true)
	check("SELECT = options", C.actions_for_joy_button(JOY_BUTTON_BACK).has("options"), true)
	check("reverse trigger binds nothing", C.actions_for_axis(JOY_AXIS_TRIGGER_RIGHT, -1).is_empty(), true)
	check("primary stays keyboard W", C.primary("move_up").get("kind", ""), "key")

	# 2. names + validity
	check("name pad A", C.binding_name({"kind": "pad", "code": JOY_BUTTON_A}), "A")
	check("name RT", C.binding_name({"kind": "axis", "code": JOY_AXIS_TRIGGER_RIGHT, "dir": 1}), "RT")
	check("name LT", C.binding_name({"kind": "axis", "code": JOY_AXIS_TRIGGER_LEFT, "dir": 1}), "LT")
	check("name stick left", C.binding_name({"kind": "axis", "code": JOY_AXIS_LEFT_X, "dir": -1}), "LSTICK \u2190")
	check("fire names include RT", C.binding_names("fire").contains("RT"), true)
	check("valid pad binding", C._valid_binding({"kind": "pad", "code": JOY_BUTTON_A}), true)
	check("invalid pad code", C._valid_binding({"kind": "pad", "code": -1}), false)
	check("invalid axis dir 0", C._valid_binding({"kind": "axis", "code": JOY_AXIS_LEFT_X, "dir": 0}), false)
	check("valid axis binding", C._valid_binding({"kind": "axis", "code": JOY_AXIS_LEFT_X, "dir": 1}), true)

	# 3. rebind + persistence
	check("rebind music -> pad Y ok", C.rebind_at("music", 0, {"kind": "pad", "code": JOY_BUTTON_Y}), true)
	check("duplicate pad bind rejected", C.rebind_at("music", 1, {"kind": "pad", "code": JOY_BUTTON_Y}), false)
	check("rebind music -> axis ok", C.rebind_at("music", 0, {"kind": "axis", "code": JOY_AXIS_RIGHT_X, "dir": 1}), true)
	check("primary music is axis", str(C.primary("music")), str({"kind": "axis", "code": JOY_AXIS_RIGHT_X, "dir": 1}))
	C._load()
	check("reload keeps axis + dir", str(C.primary("music")), str({"kind": "axis", "code": JOY_AXIS_RIGHT_X, "dir": 1}))
	C.restore_defaults()

	# 4. v4 -> v5 migration: key binds kept, pad defaults appended once
	var fw := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	fw.store_string(JSON.stringify({"ver": 4, "binds": {
		"move_up": [{"kind": "key", "code": KEY_I}],
		"fire": [{"kind": "mouse", "code": MOUSE_BUTTON_LEFT}],
		"music": []}}))
	fw.close()
	C._load()
	check("v4 migrate: key kept", C.primary("move_up").get("code", -1), KEY_I)
	check("v4 migrate: fire keeps LMB", C.matches("fire", "mouse", MOUSE_BUTTON_LEFT), true)
	check("v4 migrate: fire gains RT", C.actions_for_axis(JOY_AXIS_TRIGGER_RIGHT, 1).has("fire"), true)
	check("v4 migrate: move_up gains stick", C.actions_for_axis(JOY_AXIS_LEFT_Y, -1).has("move_up"), true)
	check("v4 migrate: music stays unbound", C.is_bound("music"), false)
	# a v5 file is trusted as-is (removed pad binds stay removed)
	var fw5 := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	fw5.store_string(JSON.stringify({"ver": 5, "binds": {"move_up": [{"kind": "key", "code": KEY_I}]}}))
	fw5.close()
	C._load()
	check("v5 file: pad binds not re-added", C.actions_for_joy_button(JOY_BUTTON_DPAD_UP).has("move_up"), false)
	C.restore_defaults()

	# 5. pad buttons + stick navigate the title menu
	main.state = "menu"
	main.menu_mode = "main"
	main.menu_index = 0
	pad_tap(JOY_BUTTON_DPAD_DOWN)
	check("dpad down navigates title", main.menu_index, 1)
	pad_tap(JOY_BUTTON_DPAD_UP)
	check("dpad up navigates back", main.menu_index, 0)
	axis(JOY_AXIS_LEFT_Y, 1.0)
	check("stick down navigates title", main.menu_index, 1)
	axis(JOY_AXIS_LEFT_Y, 1.0)
	check("held stick does not repeat", main.menu_index, 1)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	axis(JOY_AXIS_LEFT_Y, 1.0)
	check("second stick push navigates", main.menu_index, 2)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	main.menu_index = 0

	# 6. CONTROLS capture takes pad buttons and axis directions
	main.open_settings("menu")
	main.ctrl_page = true
	var i_mu := -1
	for r in C.PAGE.size():
		if C.PAGE[r][0] == "move_up":
			i_mu = r
	main.ctrl_index = i_mu
	main.ctrl_capture = true
	main.ctrl_slot = 0
	pad(JOY_BUTTON_X, true)
	check("pad X captured on move_up", C.primary("move_up").get("kind", ""), "pad")
	check("captured pad code", C.primary("move_up").get("code", -1), JOY_BUTTON_X)
	check("capture closes after pad bind", main.ctrl_capture, false)
	pad(JOY_BUTTON_X, false)
	main.ctrl_capture = true
	main.ctrl_slot = 0
	axis(JOY_AXIS_LEFT_Y, 1.0)
	check("axis captured on move_up", str(C.primary("move_up")), str({"kind": "axis", "code": JOY_AXIS_LEFT_Y, "dir": 1}))
	check("capture closes after axis bind", main.ctrl_capture, false)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	C.restore_defaults()
	main.ctrl_page = false
	main.state = "menu"

	# 7. live run: pause, fire, cards
	main.start_game()
	main.set_process(false)
	main.tut_show = ""
	main.tut_queue.clear()
	main.state = "game"
	main.player.invuln = 100000
	pad_tap(JOY_BUTTON_START)
	check("START pauses the run", main.state, "paused")
	var mi: int = main.menu_index
	pad_tap(JOY_BUTTON_DPAD_DOWN)
	check("dpad navigates pause menu", main.menu_index != mi, true)
	pad_tap(JOY_BUTTON_B)
	check("B backs out of pause", main.state, "game")

	var nb: int = main.bullets.size()
	main.player.charging = false
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	check("RT press starts charging", main.player.charging, true)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	check("RT release stops charging", main.player.charging, false)
	check("RT release fires a bolt", main.bullets.size() > nb, true)

	var tut0: bool = main.set_tutorial
	main.tut_show = main.TUT_ASK
	main.tut_at = Time.get_ticks_msec() - 2000
	pad(JOY_BUTTON_A, true)
	check("pad A answers tutorial YES", main.tut_show, "")
	check("tutorial setting set YES", main.set_tutorial, true)
	pad(JOY_BUTTON_A, false)
	main.tut_show = "pu_pow"
	main.tut_at = Time.get_ticks_msec() - 2000
	pad(JOY_BUTTON_B, true)
	check("pad button dismisses hint card", main.tut_show, "")
	pad(JOY_BUTTON_B, false)
	main.set_tutorial = tut0
	main._save_settings()

	main.levelup_pending = 0
	main.state = "levelup"
	main.levelup_choices = ["power", "swift", "aegis"]
	main.levelup_index = 0
	main.levelup_at = Time.get_ticks_msec() - 2000
	pad_tap(JOY_BUTTON_DPAD_RIGHT)
	check("dpad right moves levelup card", main.levelup_index, 1)
	pad_tap(JOY_BUTTON_A)
	check("pad A picks levelup card", main.state, "game")

	C.restore_defaults()
	main.state = "menu"
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
