extends SceneTree
# T1 mod-expansion regression: 12 mods, tradeoff stats applied through
# recompute / dmg_mult / speed_mult / essence-drop-XP sites, and the
# original five mods untouched. Mirrors _test_pacing.gd harness.

var fails := 0
var f := 0
var main
var g          # Game autoload, fetched at runtime (-s mode can't resolve
var mt         # Meta autoload,      it at script-compile time)
var phase := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-38s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "FAIL"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	g = root.get_node("Game")
	mt = root.get_node("Meta")
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f > 200 and phase != 99:
		print("TIMEOUT in phase ", phase); quit(1); return
	if phase == 0:
		main.start_game()
		main.state = "game"
		phase = 1
		return
	if phase == 1:
		run_checks()
		phase = 99
		print("----")
		print("FAILS: ", fails)
		quit(0 if fails == 0 else 1)

func run_checks() -> void:
	var p = main.player

	# -- 1. data integrity: three dicts agree, 13 mods each --
	check("MOD_NAME count", g.MOD_NAME.size(), 13)
	check("MOD_DESC count", g.MOD_DESC.size(), 13)
	check("MOD_UNLOCK count", g.MOD_UNLOCK.size(), 13)
	var agree := true
	for id in g.MOD_UNLOCK:
		if not g.MOD_NAME.has(id) or not g.MOD_DESC.has(id):
			agree = false
	for id in g.MOD_NAME:
		if not g.MOD_UNLOCK.has(id):
			agree = false
	check("dict keys agree", agree, true)

	# -- 2. unlock ladder --
	check("unlocked@6", g.unlocked_mods(6).size(), 5)
	check("unlocked@7 has glass", g.unlocked_mods(7).has("glass"), true)
	check("unlocked@13", g.unlocked_mods(13).size(), 12)
	check("unlocked@1", g.unlocked_mods(1).size(), 0)

	# -- 3. level_up unlock is data-driven now --
	p.level = 6
	p.level_up()  # -> 7
	check("level7 unlocks glass", p.unlocked.has("glass"), true)
	p.level = 12
	p.level_up()  # -> 13
	check("level13 unlocks runner", p.unlocked.has("runner"), true)

	# -- 4. recompute applies shield/chrono ceilings --
	p.loadout = ["", "", ""]
	mt.recompute(p)
	var sm_base: int = p.shield_max
	var ch_base: float = p.chrono_max
	var rc_base: float = p.chrono_recharge
	p.loadout = ["glass", "", ""]
	mt.recompute(p)
	check("glass shield -1", p.shield_max, sm_base - 1)
	p.loadout = ["heavy", "", ""]
	mt.recompute(p)
	check("heavy shield +2", p.shield_max, sm_base + 2)
	p.loadout = ["chronovore", "", ""]
	mt.recompute(p)
	check("chronovore chrono +50", p.chrono_max, ch_base + 50.0)
	check("chronovore recharge x0.7", p.chrono_recharge, rc_base * 0.7)

	# -- 5. glass floor: shield never drops below 1 --
	p.level = 1
	p.loadout = ["glass", "", ""]
	mt.recompute(p)
	check("glass floor >= 1", p.shield_max >= 1, true)
	p.level = 8  # restore a sane level for later checks
	mt.recompute(p)

	# -- 6. dmg_mult: static, conditional, stacking --
	p.loadout = ["glass", "", ""]
	check("glass dmg x1.5", p.dmg_mult(), 1.5)
	p.loadout = ["scholar", "", ""]
	check("scholar dmg x0.85", p.dmg_mult(), 0.85)
	p.loadout = ["berserk", "", ""]
	p.shield_hp = 3
	check("berserk idle", p.dmg_mult(), 1.0)
	p.shield_hp = 1
	check("berserk low shield", p.dmg_mult(), 1.5)
	p.loadout = ["glass", "berserk", ""]
	check("glass+berserk stack", p.dmg_mult(), 2.25)
	p.loadout = ["", "", ""]
	p.shield_hp = 3
	check("no mods dmg", p.dmg_mult(), 1.0)

	# -- 7. speed_mult --
	p.loadout = ["heavy", "", ""]
	check("heavy speed x0.8", p.speed_mult(), 0.8)
	p.loadout = ["runner", "", ""]
	check("runner speed x1.2", p.speed_mult(), 1.2)
	p.loadout = ["", "", ""]
	check("no mods speed", p.speed_mult(), 1.0)

	# -- 8. scavenger economy --
	p.loadout = ["scavenger", "", ""]
	check("scav essence x1.5", p.essence_mult(), 1.5)
	check("scav drop x0.6", p.drop_mult(), 0.6)
	p.loadout = ["", "", ""]
	check("plain essence", p.essence_mult(), 1.0)

	# -- 9. scholar XP scaling --
	p.loadout = ["scholar", "", ""]
	p.xp = 0
	p.add_xp(10)
	check("scholar xp x1.5", p.xp, 15)
	p.loadout = ["", "", ""]
	p.xp = 0
	p.add_xp(10)
	check("plain xp", p.xp, 10)

	# -- 10. bullet damage sites honor dmg_mult (absolute, damage_mult=1) --
	p.damage_mult = 1.0
	p.equipped_weapon = ""
	p.weapon_level = 1
	p.facing = 0.0
	p.loadout = ["", "", ""]
	main.bullets.clear()
	main.shoot()
	check("base bullet dmg", main.bullets[0].dmg, 2)
	p.loadout = ["sharpshot", "", ""]
	main.bullets.clear()
	main.shoot()
	check("sharpshot +1 (regression)", main.bullets[0].dmg, 3)
	p.loadout = ["glass", "", ""]
	main.bullets.clear()
	main.shoot()
	check("glass bullet x1.5", main.bullets[0].dmg, 3)
	p.loadout = ["sharpshot", "glass", ""]
	main.bullets.clear()
	main.shoot()
	check("sharpshot+glass ceil", main.bullets[0].dmg, 5)  # (2+1)*1.5=4.5 -> 5
	p.loadout = ["overdrive", "", ""]
	main.bullets.clear()
	main.shoot()
	check("overdrive extra bullet", main.bullets.size(), 2)
	p.loadout = ["", "", ""]

	# -- 11. loadout swap recomputes + clamps --
	p.loadout = ["", "", ""]
	main._apply_loadout_stats()
	var sm0: int = p.shield_max
	p.shield_hp = p.shield_max
	p.loadout = ["glass", "", ""]
	main._apply_loadout_stats()
	check("swap applies glass", p.shield_max, sm0 - 1)
	check("shield clamped", p.shield_hp, sm0 - 1)

	# -- 12. charge shot honors dmg_mult too --
	p.loadout = ["glass", "", ""]
	p.damage_mult = 1.0
	var before_n: int = main.bullets.size()
	main.player.level = 8
	main.fire_charge()
	check("charge bullet spawned", main.bullets.size(), before_n + 1)
	var cb = main.bullets[main.bullets.size() - 1]
	check("charge dmg glass", cb.dmg, int(ceil((14 + 8 * 2) * 1.5)))
	p.level = 8
	p.loadout = ["", "", ""]
	mt.recompute(p)
