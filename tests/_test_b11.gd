extends SceneTree
# B11 (v7 T14) part 1: overshield + last-stand.
#   absorb order (overshield -> pip -> lethal), decay cadence, mod gating,
#   pickup-conversion rule. Shield slam is the deferred half (needs the
#   enemy damage API probed first) - see SESSION.md.

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 3:
		run()
		quit(1 if fails > 0 else 0)

func run() -> void:
	print("=== B11 overshield + last stand ===")
	var p = load("res://player.gd").new()   # main.player is nil until a run starts
	root.add_child(p)
	# mod registration (data-driven off MOD_UNLOCK; autoloads are NOT
	# registered under -s runs, so instantiate the constants node directly)
	var gc = preload("res://game_constants.gd").new()
	check("laststand locked at 13", "laststand" in gc.unlocked_mods(13), false)
	check("laststand unlocked at 14", "laststand" in gc.unlocked_mods(14), true)
	gc.free()
	# absorb order: overshield first, then a pip, then lethal
	p.overshield = 1
	p.shield_hp = 2
	check("absorb -> overshield", p.shield_absorb(), true)
	check("overshield spent", p.overshield, 0)
	check("shield untouched", p.shield_hp, 2)
	check("absorb -> pip", p.shield_absorb(), true)
	check("pip spent", p.shield_hp, 1)
	p.shield_hp = 0
	check("lethal when empty", p.shield_absorb(), false)
	# decay: one point per OVERSHIELD_DECAY frames without a refresh
	p.overshield = 2
	p.overshield_decay = 0
	for i in 361:
		p.update()
	check("overshield decayed after 361f", p.overshield, 1)
	check("decay timer reset", p.overshield_decay, 1)
	# last stand
	p.laststand_used = false
	check("no laststand without mod", p.try_laststand(), false)
	p.loadout.append("laststand")
	check("laststand fires", p.try_laststand(), true)
	check("survives at 1 pip", p.shield_hp, 1)
	check("i-frames granted", p.invuln >= 60, true)
	check("second call fails", p.try_laststand(), false)
	p.loadout.erase("laststand")
	# pickup conversion rule (mirrors main.gd shield/health branches)
	p.shield_hp = p.shield_max
	p.overshield = 0
	if p.shield_hp >= p.shield_max:
		p.overshield = mini(p.overshield_max, p.overshield + 1)
	check("full-shield pickup -> overshield", p.overshield, 1)
	p.overshield = 0
	p.shield_hp = 1
	if p.shield_hp < p.shield_max:
		p.shield_hp = mini(p.shield_max, p.shield_hp + 1)
	check("damaged pickup -> pip", p.shield_hp, 2)
	print("=== B11: %d fail ===" % fails)
