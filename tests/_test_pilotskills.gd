extends SceneTree
# PILOT SKILLS (2026-12-19): the skill action + signature-move layer.
#   - Game.PILOT_SKILL_CD_FRAMES pin (18 s @ 60 Hz fixed step)
#   - "skill" row in Controls.PAGE + R-key / right-trigger defaults, R free elsewhere
#   - an OLD keybinds.json with no "skill" entry falls back to the defaults
#     (the ver-5 migration watch-item) while user rebinds still survive
#   - player.skill_ready() gating on skill_cd
#   - main.gd compiles and carries the dispatcher + the three signature moves
# House rule (see _test_pilots.gd): no meta.gd/player.gd load from _init() -
# all work happens in _initialize(). user://keybinds.json is snapshotted,
# hidden for the run and restored on exit (same discipline as _test_controls).

var fails := 0
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
	var Game = load("res://game_constants.gd")
	if Game == null:
		print("game_constants load failed"); quit(1); return

	# --- cooldown constant ---------------------------------------------------
	check("skill cooldown = 18s @ 60Hz", Game.PILOT_SKILL_CD_FRAMES, 1080)

	# --- main.gd compile + function inventory --------------------------------
	var ms = load("res://main.gd")
	check("main.gd compiles", ms != null, true)
	if ms == null:
		quit(1); return
	for fn in ["_use_pilot_skill", "_skill_focus_lance", "_skill_aegis_surge", "_skill_phase_dash"]:
		check("main has %s" % fn, ms.has_script_method(fn), true)

	# --- player gating ---------------------------------------------------------
	var PlayerScr = load("res://player.gd")
	if PlayerScr == null:
		print("player load failed"); quit(1); return
	var p = PlayerScr.new()
	check("skill_cd starts at 0", p.skill_cd, 0)
	check("skill ready at run start", p.skill_ready(), true)
	p.skill_cd = Game.PILOT_SKILL_CD_FRAMES
	check("not ready right after cast", p.skill_ready(), false)
	p.skill_cd = 1
	check("still gated at cd 1", p.skill_ready(), false)
	p.skill_cd = 0
	check("ready again at cd 0", p.skill_ready(), true)
	p.free()

	# --- controls: PAGE row, defaults, old-file fallback -----------------------
	hide_user_keybinds()
	if not root.has_node("Controls"):
		print("Controls autoload missing"); restore_file(); quit(1); return
	var C = root.get_node("Controls")

	var row_found := false
	var row_name := ""
	for row in C.PAGE:
		if str(row[0]) == "skill":
			row_found = true
			row_name = str(row[1])
	check("PAGE has skill row", row_found, true)
	check("PAGE row named PILOT SKILL", row_name, "PILOT SKILL")

	# clean load: no file on disk -> pure DEFAULTS
	C._load()
	check("skill bound after clean load", C.binds.has("skill"), true)
	check("default skill = 2 bindings", C.binds["skill"].size(), 2)
	check("default primary R", C.primary("skill").get("code", -1), KEY_R)
	check("skill label reads R", C.key_label("skill"), "R")
	check("R belongs to skill only", C.actions_for_key(KEY_R), ["skill"])
	var r3 := false
	for b: Dictionary in C.binds["skill"]:
		if str(b.get("kind", "")) == "pad" and int(b.get("code", -1)) == JOY_BUTTON_RIGHT_STICK:
			r3 = true
	check("default secondary R3 (right stick)", r3, true)
	# trigger axes belong to fire/shield - skill must not squat on them
	var axis_hog := false
	for b: Dictionary in C.binds["skill"]:
		if str(b.get("kind", "")) == "axis":
			axis_hog = true
	check("skill uses no axis binding", axis_hog, false)

	# an OLD ver-5 file with no "skill" entry: defaults must fill in, and a
	# player rebind in the same file must survive the load untouched
	var old := {
		"ver": 5,
		"profile": "mouse_kb",
		"binds": {"fire": [{"kind": "key", "code": KEY_F}], "pause": [{"kind": "key", "code": KEY_ESCAPE}]},
	}
	var fw := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
	if fw == null:
		print("cannot write test keybinds"); restore_file(); quit(1); return
	fw.store_string(JSON.stringify(old))
	fw.close()
	C._load()
	check("old file: skill falls back to R", C.primary("skill").get("code", -1), KEY_R)
	check("old file: skill label reads R", C.key_label("skill"), "R")
	check("old file: user rebind survives", C.primary("fire").get("code", -1), KEY_F)

	# HUD cooldown pip (PS owed polish, 2026-12-19): _draw_game carries the
	# SKILL row wired to the live cooldown + the const, READY tag + live key
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("hud: SKILL label row", hsrc.find('"SKILL"') >= 0, true)
	check("hud: fill reads p.skill_cd", hsrc.find("float(p.skill_cd)") >= 0, true)
	check("hud: fill uses CD const", hsrc.find("Game.PILOT_SKILL_CD_FRAMES") >= 0, true)
	check("hud: READY tag + skill key label",
			hsrc.find('"READY", 12, srg') >= 0 and hsrc.find('key_label("skill")') >= 0, true)

	restore_file()
	print("---")
	print("PILOT-SKILLS suite: %s" % ("ALL GREEN" if fails == 0 else "%d FAIL(S)" % fails))
	quit(1 if fails > 0 else 0)
