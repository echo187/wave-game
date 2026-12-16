extends SceneTree
# Tier 1 #7 (2026-12-16) — alt-fire variants (level-up run buffs):
#   - Game.LEVEL_BUFFS carries BURST MOD ("burst") + CHARGE MOD ("charge_mod")
#     with name/desc/color; they ride the existing level-up card pool and save
#   - BURST MOD: every 3rd primary tap (roll_burst_tap) fires a fan of
#     (3 + stacks) bolts; no stacks = always false; count resets per run
#   - CHARGE MOD: +25% charge speed per stack on get charge and the secondary
#     meter in main; stacks survive Meta.recompute; save round-trip
#   - live shoot(): taps 1-2 single, tap 3 = fan; weapon lvl 3 fan is hyper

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
	print("%-50s got %-22s want %-22s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.00001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-50s got %-22s want %-22s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
		3:
			run_checks()
		9:
			restore_all()
			quit(1 if fails > 0 else 0)

func _clear_bullets() -> void:
	for b in main.bullets:
		b.queue_free()
	main.bullets.clear()

func run_checks() -> void:
	print("=== Tier 1 #7 alt-fire variants (BURST MOD / CHARGE MOD) ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")
	# --- tables --------------------------------------------------------------
	check("LEVEL_BUFFS has burst", G.LEVEL_BUFFS.has("burst"), true)
	check("LEVEL_BUFFS has charge_mod", G.LEVEL_BUFFS.has("charge_mod"), true)
	check("burst card has name", str(G.LEVEL_BUFFS["burst"].get("name", "")), "BURST MOD")
	check("burst card has desc", str(G.LEVEL_BUFFS["burst"].get("desc", "")) != "", true)
	check("burst card has color", G.LEVEL_BUFFS["burst"].has("color"), true)
	check("charge_mod card has name", str(G.LEVEL_BUFFS["charge_mod"].get("name", "")), "CHARGE MOD")
	check("charge_mod card has desc", str(G.LEVEL_BUFFS["charge_mod"].get("desc", "")) != "", true)
	check("pool has 8 buffs", G.LEVEL_BUFFS.size(), 8)

	# --- BURST MOD logic -----------------------------------------------------
	var p = P.new()
	check("no burst: roll false", p.roll_burst_tap(), false)
	check("no burst: stacks 0", p.burst_stacks(), 0)
	p.run_buffs = {"burst": 1}
	check("burst stacks 1", p.burst_stacks(), 1)
	check("burst fan size 4", p.burst_bolts(), 4)
	check("burst tap 1 false", p.roll_burst_tap(), false)
	check("burst tap 2 false", p.roll_burst_tap(), false)
	check("burst tap 3 TRUE", p.roll_burst_tap(), true)
	check("burst tap 4 false", p.roll_burst_tap(), false)
	check("burst tap 5 false", p.roll_burst_tap(), false)
	check("burst tap 6 TRUE", p.roll_burst_tap(), true)
	p.run_buffs = {"burst": 3}
	check("burst fan size 6 at stacks 3", p.burst_bolts(), 6)
	p.run_buffs = {}
	p.burst_tap = 2
	check("stacks removed: roll false", p.roll_burst_tap(), false)
	check("stacks removed: counter reset", p.burst_tap, 0)

	# --- CHARGE MOD logic ----------------------------------------------------
	var c = P.new()
	check_near("no charge mod: mult 1.0", c.charge_speed_mult(), 1.0)
	c.run_buffs = {"charge_mod": 1}
	check("charge stacks 1", c.charge_stacks(), 1)
	check_near("charge mod 1: mult 1.25", c.charge_speed_mult(), 1.25)
	c.run_buffs = {"charge_mod": 3}
	check_near("charge mod 3: mult 1.75", c.charge_speed_mult(), 1.75)
	# primary charge meter speed (update() 27 steps = half of 54 at x1)
	var m0 = P.new()
	m0.charging = true
	m0.charge = 0.0
	m0.run_buffs = {}
	for _k in 27: m0.update()
	check_near("charge 27 steps no mod = 0.5", m0.charge, 0.5)
	var m1 = P.new()
	m1.charging = true
	m1.charge = 0.0
	m1.run_buffs = {"charge_mod": 1}
	for _k in 27: m1.update()
	check_near("charge 27 steps mod 1 = 0.625", m1.charge, 0.625)
	var m2 = P.new()
	m2.charging = true
	m2.charge = 0.0
	m2.run_buffs = {"charge_mod": 2}
	for _k in 40: m2.update()
	check_near("charge 40 steps mod 2 = 1.111 -> capped 1.0", m2.charge, 1.0)

	# --- live fire: shoot() taps ---------------------------------------------
	if main.state != "game":
		main.start_game()
	var mp = main.player
	mp.loadout = ["", "", ""]
	mp.weapon_level = 1
	mp.weapon_mastery = {}
	mp.damage_mult = 1.0
	mp.run_buffs = {}
	mp.burst_tap = 0
	_clear_bullets()
	main.shoot()
	check("plain tap: 1 bullet", main.bullets.size(), 1)
	check("plain tap: normal type", main.bullets[0].type, "normal")
	mp.run_buffs = {"burst": 1}
	_clear_bullets()
	main.shoot()
	check("burst mod tap 1: 1 bullet", main.bullets.size(), 1)
	_clear_bullets()
	main.shoot()
	check("burst mod tap 2: 1 bullet", main.bullets.size(), 1)
	_clear_bullets()
	main.shoot()
	check("burst mod tap 3: fan of 4", main.bullets.size(), 4)
	var fan_ok := true
	for b in main.bullets:
		if b.type != "normal":
			fan_ok = false
	check("burst fan bolts are normal at lvl 1", fan_ok, true)
	# angles spread around facing (0)
	var min_ang := 99.0
	var max_ang := -99.0
	for b in main.bullets:
		var ang: float = b.vel.angle()
		min_ang = minf(min_ang, ang)
		max_ang = maxf(max_ang, ang)
	check("burst fan is a spread", max_ang - min_ang > 0.3, true)
	check("burst fan centered on facing", absf(min_ang + max_ang) < 0.0001, true)
	# lvl 3 fan uses hyper bolts
	mp.weapon_level = 3
	mp.burst_tap = 2
	_clear_bullets()
	main.shoot()
	check("burst fan at lvl 3: 4 hyper", main.bullets.size() == 4 and main.bullets[0].type == "hyper", true)
	# stacks raise the fan size live
	mp.weapon_level = 1
	mp.run_buffs = {"burst": 3}
	mp.burst_tap = 2
	_clear_bullets()
	main.shoot()
	check("burst stacks 3: fan of 6", main.bullets.size(), 6)

	# --- level-up buff path + recompute survival + save round-trip -----------
	mp.run_buffs = {}
	main.apply_levelup_buff("burst")
	main.apply_levelup_buff("burst")
	main.apply_levelup_buff("charge_mod")
	check("apply_levelup_buff burst x2", int(mp.run_buffs.get("burst", 0)), 2)
	check("apply_levelup_buff charge_mod x1", int(mp.run_buffs.get("charge_mod", 0)), 1)
	mt.recompute(mp)
	check("recompute keeps burst", int(mp.run_buffs.get("burst", 0)), 2)
	check("recompute keeps charge_mod", int(mp.run_buffs.get("charge_mod", 0)), 1)
	var slot: String = mt.slot_path(1)
	mt.save_slot(1, main)
	mp.run_buffs = {}
	var ok: bool = mt.load_slot(1, main)
	check("load ok", ok, true)
	check("save restores burst stacks", int(main.player.run_buffs.get("burst", 0)), 2)
	check("save restores charge_mod stacks", int(main.player.run_buffs.get("charge_mod", 0)), 1)
	check("clean save diagnoses empty", mt.diagnose_save(slot).size(), 0)
	# source wiring: secondary charge speed uses the player multiplier
	var src := FileAccess.get_file_as_string("res://main.gd")
	check("secondary charge uses charge_speed_mult", src.contains("sec_charge = minf(1.0, sec_charge + (1.0 / 54.0) * player.charge_speed_mult())"), true)
	check("shoot routes via roll_burst_tap", src.contains("if player.roll_burst_tap():"), true)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
