extends SceneTree
# Tier 0 #3 (2026-12-16): input-profile presets (mouse_kb / keyboard / pad).
#   - a preset only reorders bindings (primary device changes), never drops one
#   - pad preset promotes pad buttons / axes to primary
#   - keyboard preset puts keys first, mouse+kb keeps the default order
#   - profile persists in keybinds.json and reloads
#   - invalid preset rejected; next_profile cycles; restore_defaults resets
# Any user://keybinds.json is backed up and restored.

var fails := 0
var C
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-18s want %-18s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _binding_key(b) -> String:
	if not (b is Dictionary):
		return "?"
	var k := str(b.get("kind", ""))
	if k == "axis":
		return "%s:%d:%d" % [k, int(b.get("code", -1)), int(b.get("dir", 0))]
	return "%s:%d" % [k, int(b.get("code", -1))]

func _counts() -> Dictionary:
	var out := {}
	for a in C.binds:
		out[a] = C.binds[a].size()
	return out

func _all_bindings() -> Array:
	var out: Array = []
	for a in C.binds:
		for b in C.binds[a]:
			out.append("%s|%s" % [a, _binding_key(b)])
	out.sort()
	return out

func _initialize() -> void:
	C = root.get_node("Controls")
	if FileAccess.file_exists("user://keybinds.json"):
		had_file = true
		backup = FileAccess.get_file_as_string("user://keybinds.json")
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://keybinds.json"))
	C.restore_defaults()
	run_tests()
	restore_file()
	quit(1 if fails > 0 else 0)

func restore_file() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	if had_file:
		var fw := FileAccess.open("user://keybinds.json", FileAccess.WRITE)
		if fw:
			fw.store_string(backup)
			fw.close()
	elif d.file_exists("keybinds.json"):
		d.remove("keybinds.json")

func run_tests() -> void:
	print("=== Tier 0 #3 input-profile presets ===")
	check("default profile id", C.profile, "mouse_kb")
	check("default profile name", C.profile_name(), "MOUSE + KB")
	check("fire primary starts LMB", C.key_label("fire"), "LMB")
	check("confirm primary starts SPACE", C.key_label("confirm"), "SPACE")
	var counts0 := _counts()
	var set0 := _all_bindings()
	check("preset validation", C.profile_valid("pad") and not C.profile_valid("bogus"), true)

	# pad preset
	check("apply pad", C.apply_preset("pad"), true)
	check("profile now pad", C.profile, "pad")
	check("pad: fire -> RT", C.key_label("fire"), "RT")
	check("pad: shield -> LT", C.key_label("shield"), "LT")
	check("pad: confirm -> A", C.key_label("confirm"), "A")
	check("pad: move_up -> LSTICK up", C.key_label("move_up"), "LSTICK \u2191")
	check("pad: pause -> START", C.key_label("pause"), "START")
	check("pad: counts unchanged", _counts(), counts0)
	check("pad: no binding dropped", _all_bindings(), set0)
	# persistence through keybinds.json
	C._load()
	check("reload keeps pad profile", C.profile, "pad")
	check("reload keeps RT primary", C.key_label("fire"), "RT")

	# keyboard preset
	check("apply keyboard", C.apply_preset("keyboard"), true)
	check("profile name keyboard", C.profile_name(), "KEYBOARD")
	check("kbd: move_up -> W", C.key_label("move_up"), "W")
	check("kbd: confirm -> SPACE", C.key_label("confirm"), "SPACE")
	check("kbd: chrono -> F", C.key_label("chrono"), "F")
	check("kbd: no binding dropped", _all_bindings(), set0)

	# back to mouse_kb
	check("apply mouse_kb", C.apply_preset("mouse_kb"), true)
	check("mouse_kb: fire LMB", C.key_label("fire"), "LMB")
	check("mouse_kb: shield RMB", C.key_label("shield"), "RMB")

	# invalid + cycle + restore
	check("invalid preset rejected", C.apply_preset("bogus"), false)
	check("invalid preset keeps current", C.profile, "mouse_kb")
	check("next_profile 1", C.next_profile(), "keyboard")
	C.apply_preset(C.next_profile())
	check("cycle -> keyboard", C.profile, "keyboard")
	check("cycle 2", C.next_profile(), "pad")
	C.apply_preset(C.next_profile())
	check("cycle -> pad", C.profile, "pad")
	check("cycle 3 wraps", C.next_profile(), "mouse_kb")
	C.restore_defaults()
	check("restore_defaults resets profile", C.profile, "mouse_kb")
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
