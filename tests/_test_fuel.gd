extends SceneTree
# R5b boss-weapon fuel verification (table-driven economy):
#   - table: Game.FUEL_ROWS covers every boss weapon (id/base/step/price);
#     each boss script maps to exactly one fuel (R8 = data rows only)
#   - drops: boss-kill bursts spawn FuelPickups of THAT weapon; collecting
#     banks cells into Meta.fuel and never touches essence
#   - firing: 1 cell per volley; at 0 the shot falls back to the default
#     blaster (equip kept); the default blaster never spends
#   - shop: rows after the 12 upgrades buy fuel packs (essence -> cells)
#   - persistence: fuel rides save slots; junk is dropped on load; new_game clears
#   - menu: equip via the real weapons handler; dry weapon still equips
# Rule 6: snapshot -> wipe -> restore, like _test_economy.

var fails := 0
var f := 0
var visual_requested := false
var visual_started := false
var visual_done := false
var main
var p
var mt
var backup := []

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-12s want %-12s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	mt = root.get_node("Meta")
	# rule 6: back up + clear save files, restore at exit
	var names := []
	for slot in range(1, 4):
		names.append("save_%d.save" % slot)
	for lane in range(1, 5):
		names.append("autosave_%d.save" % lane)
	var d := DirAccess.open("user://")
	for n in names:
		var pth: String = "user://" + n
		if FileAccess.file_exists(pth):
			var fr := FileAccess.open(pth, FileAccess.READ)
			if fr:
				backup.append([pth, fr.get_as_text()])
				fr.close()
			if d:
				d.remove(n)
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn")
		restore_all()
		quit(1)
		return
	main = scene.instantiate()
	root.add_child(main)
	# start_game() re-arms the TUT_ASK card every run (cleared per phase);
	# set_tutorial=false permanently blocks later _tut() cards mid-phase.
	main.set_tutorial = false
	process_frame.connect(_on_frame)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for slot in range(1, 4):
		if d.file_exists("save_%d.save" % slot):
			d.remove("save_%d.save" % slot)
	for lane in range(1, 5):
		if d.file_exists("autosave_%d.save" % lane):
			d.remove("autosave_%d.save" % lane)
	for e in backup:
		var fw := FileAccess.open(e[0], FileAccess.WRITE)
		if fw:
			fw.store_string(e[1])
			fw.close()

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
			if OS.get_environment("FUEL_VISUAL") == "1":
				visual_requested = true   # phase_visual awaits ~60 frames/weapon
	if visual_requested and not visual_done and not visual_started:
		visual_started = true
		phase_visual()   # resumes the coroutine on the frame it yields
	if visual_requested and not visual_done and f >= 260:
		# generous ceiling: 3 weapons x 60 frames + slack — never hang
		print("visual capture did not finish")
		visual_done = true
	if f == 8 and not visual_requested:
		restore_all()
		print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
		quit(1 if fails > 0 else 0)
	if visual_done and (f >= 8):
		# visual capture finished (or gave up): wrap up
		if f > 8:
			restore_all()
			print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
			quit(1 if fails > 0 else 0)

func clear_bullets() -> void:
	for b in main.bullets:
		b.queue_free()
	main.bullets.clear()

func bullet_types() -> Array:
	var t: Array = []
	for b in main.bullets:
		t.append(b.type)
	return t

func key_event(code: int, down: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	return ev

# R5c: cells trickle back during a run, up to REGEN_CAP
func phase_regen() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	p.invincible = 999999
	mt.fuel = {"twin_fang": 0, "nova_burst": 0}
	main.fuel_regen_t = 0.0
	for _i in 151:
		main.step_game()
	check("regen: 1 cell after 2.5s", mt.fuel_count("twin_fang"), 1)
	check("regen covers every unlock", mt.fuel_count("nova_burst"), 1)
	mt.fuel["twin_fang"] = Game.REGEN_CAP
	for _i in 400:
		main.step_game()
	check("regen stops at cap", mt.fuel_count("twin_fang"), Game.REGEN_CAP)
	check("uncapped weapon still regens", mt.fuel_count("nova_burst") >= 2, true)

# R5c: hold-to-charge on the secondary — tap stays a 1-cell volley, a full
# wind spends CHARGE_COST cells on a heavy piercing volley
func phase_charge() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	p.invincible = 999999
	p.facing = 0.0
	p.mouse_aim = false
	main.mouse_aim = false
	mt.unlock_weapon("twin_fang")
	mt.unlock_weapon("nova_burst")
	mt.unlock_weapon("homing_lance")
	mt.fuel = {"twin_fang": 10}
	p.equipped_weapon = "twin_fang"
	# the REAL input path: press winds, steps charge it, release at full fires
	clear_bullets()
	main._unhandled_input(key_event(KEY_E, true))
	check("press winds the charge", main.sec_charging, true)
	check("wind starts empty", main.sec_charge, 0.0)
	for _i in 60:
		main.step_game()
	check("wind reaches full in 0.9s", main.sec_charge >= 1.0, true)
	main._unhandled_input(key_event(KEY_E, false))
	check("release stops the wind", main.sec_charging, false)
	check("full release: charge volley", main.bullets.size(), 2)
	check("charge spent CHARGE_COST cells", mt.fuel_count("twin_fang"), 10 - Game.CHARGE_COST)
	check("charge bolts pierce", main.bullets[0].pierce, true)
	var chg_dmg: int = main.bullets[0].dmg
	check("charge dmg beats tap dmg", chg_dmg > 4, true)
	# partial hold -> plain tap volley
	clear_bullets()
	main._unhandled_input(key_event(KEY_E, true))
	for _i in 10:
		main.step_game()
	main._unhandled_input(key_event(KEY_E, false))
	check("partial release: tap volley", main.bullets.size(), 2)
	check("tap spent 1 cell", mt.fuel_count("twin_fang"), 10 - Game.CHARGE_COST - 1)
	check("tap bolts do not pierce", main.bullets[0].pierce, false)
	# short on cells -> denied, no shot, no spend
	mt.fuel = {"twin_fang": Game.CHARGE_COST - 1}
	clear_bullets()
	main.fire_secondary_charge()
	check("charge denied when short", main.bullets.size(), 0)
	check("denied charge spends nothing", mt.fuel_count("twin_fang"), Game.CHARGE_COST - 1)
	# no weapon -> denied
	p.equipped_weapon = ""
	mt.fuel = {"twin_fang": 20}
	clear_bullets()
	main.fire_secondary_charge()
	check("charge denied without weapon", main.bullets.size(), 0)
	# per-weapon charge geometry
	p.equipped_weapon = "nova_burst"
	mt.fuel = {"nova_burst": 12}
	clear_bullets()
	main.fire_secondary_charge()
	check("nova charge: 12-way star", main.bullets.size(), 12)
	check("nova charge cost", mt.fuel_count("nova_burst"), 12 - Game.CHARGE_COST)
	p.equipped_weapon = "homing_lance"
	mt.fuel = {"homing_lance": 12}
	clear_bullets()
	main.fire_secondary_charge()
	check("lance charge: 3 seekers", main.bullets.size(), 3)
	# opening the hangar / pausing cancels a wound charge
	p.equipped_weapon = "twin_fang"
	main._unhandled_input(key_event(KEY_E, true))
	for _i in 20:
		main.step_game()
	check("wound before cancel", main.sec_charging, true)
	main._unhandled_input(key_event(KEY_ESCAPE, true))
	check("pause cancels the wind", main.sec_charging, false)
	check("cancel zeroes the wind", main.sec_charge, 0.0)
	main.state = "game"   # leave the paused run behind
	main._cancel_sec_charge()

# R5c: the FORGE — cells convert into per-weapon POWER / CHARGE ranks
func phase_forge() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	mt.weapon_up = {}
	mt.fuel = {"twin_fang": 200}  # 20+40+80 = 140 cells to max POWER
	check("forge rows: 2 per unlock", main._forge_rows().size(), 6)
	check("power cost r0 = 20", mt.weapon_up_cost("twin_fang", "power"), 20)
	check("charge cost r0 = 25", mt.weapon_up_cost("twin_fang", "charge"), 25)
	check("buy power r0->1", mt.buy_weapon_up("twin_fang", "power"), true)
	check("power rank is 1", mt.weapon_power_rank("twin_fang"), 1)
	check("power spend = 20 cells", mt.fuel_count("twin_fang"), 180)
	check("next power cost doubles", mt.weapon_up_cost("twin_fang", "power"), 40)
	check("buy power r1->2", mt.buy_weapon_up("twin_fang", "power"), true)
	check("buy power r2->3", mt.buy_weapon_up("twin_fang", "power"), true)
	check("power maxed", mt.weapon_up_maxed("twin_fang", "power"), true)
	check("maxed denies", mt.buy_weapon_up("twin_fang", "power"), false)
	check("three ranks spent 140 cells", mt.fuel_count("twin_fang"), 60)
	check("ranks capped", mt.weapon_power_rank("twin_fang"), Game.POWER_MAX)
	check("power mult at max", mt.weapon_dmg_mult("twin_fang"), 2.2)
	check("charge mult r0", mt.weapon_charge_mult("twin_fang"), 3.0)
	check("buy charge r0->1", mt.buy_weapon_up("twin_fang", "charge"), true)
	check("charge mult r1", mt.weapon_charge_mult("twin_fang"), 5.0)
	# denials: broke, unknown weapon, bogus kind
	mt.fuel = {"twin_fang": 5}
	check("broke denies", mt.buy_weapon_up("twin_fang", "charge"), false)
	check("broke: no spend", mt.fuel_count("twin_fang"), 5)
	check("unknown weapon denies", mt.buy_weapon_up("bogus", "power"), false)
	check("bogus kind denies", mt.buy_weapon_up("twin_fang", "damage"), false)
	# ranks actually scale live damage: volley + charge with power 3 / charge 1
	p.equipped_weapon = "twin_fang"
	clear_bullets()
	mt.fuel = {"twin_fang": 20}
	main.fire_secondary()
	var tap_dmg: int = main.bullets[0].dmg
	check("power rank scales volley", tap_dmg >= 8, true)
	clear_bullets()
	main.fire_secondary_charge()
	check("charge stacks power x charge", main.bullets[0].dmg > tap_dmg * 2, true)
	# the real shop path buys a forge row by index
	mt.fuel = {"twin_fang": 100}
	mt.weapon_up = {}
	main.shop_index = mt.UPGRADES.size() + Game.FUEL_ROWS.size()  # mt node ref: a direct Meta. pulls meta.gd into early -s compilation (autoload-identifier spam)
	main.menu_mode = "shop"
	main._handle_shop_acts(["confirm"])
	check("shop forge row buys power", mt.weapon_power_rank("twin_fang"), 1)
	check("shop forge row spent cells", mt.fuel_count("twin_fang"), 80)
	# persistence: weapon_up rides the slot with junk discipline
	mt.weapon_up = {"twin_fang": {"power": 2, "charge": 1}}
	mt.save_slot(1, main)
	var fr := FileAccess.open("user://save_1.save", FileAccess.READ)
	var saved = JSON.parse_string(fr.get_as_text())
	fr.close()
	check("slot stores weapon_up", int(saved.get("weapon_up", {}).get("twin_fang", {}).get("power", -1)), 2)
	mt.weapon_up = {}
	var ok: bool = mt.load_slot(1, main)
	check("load_slot ok", ok, true)
	check("weapon_up restored", mt.weapon_power_rank("twin_fang"), 2)
	check("charge restored too", mt.weapon_charge_rank("twin_fang"), 1)
	mt._apply({"weapon_up": {"twin_fang": {"power": 99, "charge": "x", "bogus": 2}, "nope": {"power": 1}, "nova_burst": "junk"}}, main)
	check("rank clamped to max", mt.weapon_power_rank("twin_fang"), Game.POWER_MAX)
	check("non-int charge dropped", mt.weapon_up_dict("twin_fang").has("charge"), false)
	check("unknown weapon dropped", mt.weapon_up.has("nope"), false)
	check("non-dict entry dropped", mt.weapon_up.has("nova_burst"), false)
	mt.new_game()
	check("new_game clears weapon_up", mt.weapon_up.size(), 0)

func run_tests() -> void:
	phase_table()
	phase_drops()
	phase_firing()
	phase_shop()
	phase_persist()
	phase_menu()
	phase_regen()
	phase_charge()
	phase_forge()
	if OS.get_environment("FUEL_VISUAL") == "1":
		visual_requested = true   # async capture finishes before the frame-8 quit

# 1. the fuel table is complete + boss drop sources are unique
func phase_table() -> void:
	var bw: Dictionary = Game.BOSS_WEAPONS
	check("8 boss weapons tabled", bw.size(), 8)   # R8 finale: 3 -> 8 (ba9fb25 sweep 2026-12-12)
	check("8 fuel rows tabled", Game.FUEL_ROWS.size(), 8)
	for row in Game.FUEL_ROWS:
		var id: String = str(row["id"])
		check("%s: row has boss weapon" % id, bw.has(id), true)
		check("%s: base/step/price present" % id,
			row.has("base") and row.has("step") and row.has("price"), true)
		check("%s: numbers sane" % id, int(row["base"]) > 0 and int(row["step"]) >= 0 and int(row["price"]) > 0, true)
	# drop sources: each boss script maps to exactly one fuel
	var src := {}
	for bscript in ["res://boss.gd", "res://boss_merkaba.gd", "res://boss_aegis.gd",
			"res://boss_hydra.gd", "res://boss_titan.gd", "res://boss_prism.gd",
			"res://boss_choir.gd", "res://boss_monolith.gd"]:
		var sc = load(bscript)
		var probe = sc.new()
		src[str(probe.weapon_id)] = bscript.get_file()
		probe.free()
	check("drop sources unique per fuel", src.size(), 8)
	check("twin_fang drops from boss.gd", src.get("twin_fang", ""), "boss.gd")
	check("nova_burst drops from boss_merkaba.gd", src.get("nova_burst", ""), "boss_merkaba.gd")
	check("homing_lance drops from boss_aegis.gd", src.get("homing_lance", ""), "boss_aegis.gd")
	check("hydra_volley drops from boss_hydra.gd", src.get("hydra_volley", ""), "boss_hydra.gd")
	check("lattice_beam drops from boss_titan.gd", src.get("lattice_beam", ""), "boss_titan.gd")
	check("prism_spiral drops from boss_prism.gd", src.get("prism_spiral", ""), "boss_prism.gd")
	check("shard_chorus drops from boss_choir.gd", src.get("shard_chorus", ""), "boss_choir.gd")
	check("null_void drops from boss_monolith.gd", src.get("null_void", ""), "boss_monolith.gd")

# 2. drops: bursts spawn cells; collecting banks fuel, never essence
func phase_drops() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	p.invincible = 999999
	mt.fuel = {}
	mt.essence = 0
	main.spawn_fuel_drop(p.position, "twin_fang", 12)
	check("burst spawns 12 cells", main.fuel_pickups.size(), 12)
	check("cells are FuelPickup", main.fuel_pickups[0].get_script() == load("res://fuel_pickup.gd"), true)
	check("cell carries weapon", main.fuel_pickups[0].wid, "twin_fang")
	# unknown weapon -> nothing spawns (table is the only source)
	main.spawn_fuel_drop(p.position, "not_a_weapon", 5)
	check("unknown wid spawns nothing", main.fuel_pickups.size(), 12)
	# collect: teleport every cell onto the player, run real steps
	for fp in main.fuel_pickups:
		fp.position = p.position
	for _i in 4:
		main.step_game()
	check("all cells collected", main.fuel_pickups.size(), 0)
	check("12 cells banked", mt.fuel_count("twin_fang"), 12)
	check("essence untouched", mt.essence, 0)
	# R5b: once obtained, REGULAR enemy kills pay cells too. Empty pool drops
	# nothing; with an unlock, a forced roll drops exactly 1 cell of THAT
	# weapon only, and never touches essence.
	for fp in main.fuel_pickups:
		fp.queue_free()
	main.fuel_pickups.clear()
	var had: Array = mt.unlocked_weapons.duplicate()
	mt.unlocked_weapons = [""]
	for _i in 20:
		main.maybe_drop_fuel(p.position, 1.0)
	check("no unlock -> no cell drops", main.fuel_pickups.size(), 0)
	mt.unlock_weapon("twin_fang")
	mt.fuel = {}
	mt.essence = 0
	for _i in 20:
		main.maybe_drop_fuel(p.position, 1.0)
	check("unlocked -> 1 cell per forced roll", main.fuel_pickups.size(), 20)
	check("cell pays in the unlocked weapon", main.fuel_pickups[0].wid, "twin_fang")
	main.maybe_drop_fuel(p.position, 0.0)
	check("chance 0 -> no drop", main.fuel_pickups.size(), 20)
	check("kill drops bank nothing yet", mt.fuel_count("twin_fang"), 0)
	check("kill drops never touch essence", mt.essence, 0)
	for fp in main.fuel_pickups:
		fp.queue_free()
	main.fuel_pickups.clear()
	mt.unlocked_weapons = had

# 3. firing: 1 cell per volley, fallback at 0, default never spends
func phase_firing() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	p.invincible = 999999
	p.facing = 0.0
	p.mouse_aim = false
	main.mouse_aim = false
	# the trigger split: shoot() = PRIMARY (always the default blaster),
	# fire_secondary() = the equipped boss weapon on its own key (default E)
	mt.unlock_weapon("twin_fang")
	mt.equip_weapon("twin_fang")
	# unlock now stocks the starter pack — overwrite it so the counts below
	# are exact
	mt.fuel = {"twin_fang": 3}
	p.equipped_weapon = mt.equipped_weapon
	clear_bullets()
	main.shoot()
	check("primary always default", bullet_types().count("normal"), 1)
	check("primary spends no fuel", mt.fuel_count("twin_fang"), 3)
	clear_bullets()
	main.fire_secondary()
	check("secondary twin_fang = 2 bullets", main.bullets.size(), 2)
	check("1 cell per volley", mt.fuel_count("twin_fang"), 2)
	check("bullet carries weapon_id", main.bullets[0].weapon_id, "twin_fang")
	mt.fuel["twin_fang"] = 1
	clear_bullets()
	main.fire_secondary()  # spends the last cell
	check("fuel hits 0", mt.fuel_count("twin_fang"), 0)
	clear_bullets()
	main.fire_secondary()  # dry: denied toast, NO shot at all
	check("dry secondary: no bullet", main.bullets.size(), 0)
	check("dry secondary: fuel stays 0", mt.fuel_count("twin_fang"), 0)
	check("equip survives burnout", p.equipped_weapon, "twin_fang")
	# nothing equipped: secondary denies, primary still fires
	p.equipped_weapon = ""
	clear_bullets()
	main.fire_secondary()
	check("no-equip secondary: no bullet", main.bullets.size(), 0)
	clear_bullets()
	main.shoot()
	check("primary still fires w/o equip", bullet_types().count("normal"), 1)
	# nova: radial volley spends exactly 1, not 8
	mt.unlock_weapon("nova_burst")
	mt.fuel = {"nova_burst": 2}
	p.equipped_weapon = "nova_burst"
	clear_bullets()
	main.fire_secondary()
	check("nova volley = 8 bullets", main.bullets.size(), 8)
	check("nova spends 1 cell (not 8)", mt.fuel_count("nova_burst"), 1)

# 4. shop rows buy fuel packs with essence
func phase_shop() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	mt.fuel = {}
	mt.fuel_ranks = {}
	mt.essence = 200
	var row: Dictionary = Game.FUEL_ROWS[0]
	var wid: String = str(row["id"])
	# first fuel row sits right after the 12 upgrades
	main.shop_index = mt.UPGRADES.size()  # mt node ref, see above
	main._handle_shop_acts(["confirm"])
	check("pack bought (+base)", mt.fuel_count(wid), int(row["base"]))
	check("essence spent", mt.essence, 200 - int(row["price"]))
	check("rank incremented", mt.fuel_rank_of(wid), 1)
	# second pack is bigger (rank-scaled) and pricier
	var pack2: int = mt.fuel_pack(wid)
	var cost2: int = mt.fuel_cost(wid)
	mt.essence = cost2
	var before: int = mt.fuel_count(wid)
	main._handle_shop_acts(["confirm"])
	check("rank-2 pack bigger", mt.fuel_count(wid), before + pack2)
	# denied when broke
	mt.essence = 0
	main._handle_shop_acts(["confirm"])
	check("broke -> denied", mt.fuel_count(wid), before + pack2)
	# upgrade rows still work (row 0 = first upgrade)
	main.shop_index = 0
	mt.essence = 10000
	main._handle_shop_acts(["confirm"])
	check("upgrade row still buys", mt.rank_of("hull"), 1)
	mt.essence = 0

# 5. persistence: fuel rides the slot, load drops junk, new_game clears
func phase_persist() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	mt.fuel = {"twin_fang": 7, "nova_burst": 2}
	mt.fuel_ranks = {"twin_fang": 1}
	mt.save_slot(1, main)
	var fr := FileAccess.open("user://save_1.save", FileAccess.READ)
	var saved = JSON.parse_string(fr.get_as_text())
	fr.close()
	check("slot stores fuel", int(saved.get("fuel", {}).get("twin_fang", -1)), 7)
	check("slot stores fuel_ranks", int(saved.get("fuel_ranks", {}).get("twin_fang", -1)), 1)
	mt.fuel = {}
	mt.fuel_ranks = {}
	var ok: bool = mt.load_slot(1, main)
	check("load_slot ok", ok, true)
	check("fuel restored (json floats)", mt.fuel_count("twin_fang"), 7)
	check("rank restored", mt.fuel_rank_of("twin_fang"), 1)
	# junk discipline: negatives, non-ints, unknown cells all dropped
	mt._apply({"fuel": {"twin_fang": -3, "nova_burst": 2, "homing_lance": "x", "bogus": 5}}, main)
	check("negative dropped", mt.fuel.has("twin_fang"), false)
	check("valid kept", mt.fuel_count("nova_burst"), 2)
	check("non-int dropped", mt.fuel.has("homing_lance"), false)
	check("unknown cell dropped", mt.fuel.has("bogus"), false)
	mt._apply({"fuel_ranks": {"twin_fang": 99, "nova_burst": 1, "bogus": 1}}, main)
	check("rank over max dropped", mt.fuel_ranks.has("twin_fang"), false)
	check("rank in range kept", mt.fuel_rank_of("nova_burst"), 1)
	check("unknown rank dropped", mt.fuel_ranks.has("bogus"), false)
	mt.new_game()
	check("new_game clears fuel", mt.fuel.size(), 0)
	check("new_game clears ranks", mt.fuel_ranks.size(), 0)
	# R5b: a fresh unlock stocks the weapon's starter pack immediately —
	# rank 0 -> exactly the base pack size from the table
	mt.unlock_weapon("homing_lance")
	check("unlock stocks starter pack", mt.fuel_count("homing_lance"), 16)
	check("starter pack rides the save", int(mt.fuel.get("homing_lance", -1)), 16)
	mt.fuel = {}

# 7. visual smoke: each weapon fires DISTINCT geometry — capture the screen
# so "twin fang looks like the default blaster" can't slip through unnoticed.
# Needs a REAL render device (like _cap15): run without --headless. Driven
# from _on_frame; the coroutine sets visual_done when it finishes.
func phase_visual() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	p.invincible = 999999
	p.facing = 0.0
	p.mouse_aim = false
	main.mouse_aim = false
	mt.fuel = {"twin_fang": 50, "nova_burst": 50, "homing_lance": 50}
	for wid in ["twin_fang", "nova_burst", "homing_lance", ""]:
		p.equipped_weapon = wid
		for b in main.bullets:
			b.queue_free()
		main.bullets.clear()
		for _i in 8:
			main.shoot()
		# hold the volley on screen ~1s, then capture what the player actually sees
		for _t in 60:
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		if img == null:
			print("visual capture skipped (no viewport texture)")
			continue
		# res:// is read-only when running as -s; use user:// like the saves
		img.save_png("user://_fuel_visual_%s.png" % ("default" if wid == "" else wid))
		print("captured user://_fuel_visual_%s.png" % ("default" if wid == "" else wid))
	visual_done = true

# 6. the weapons menu: equipping a dry weapon is allowed (fallback fires)
func phase_menu() -> void:
	main.start_game()
	main.tut_show = ""      # TUT_ASK card freezes step_game - clear it
	main.tut_queue.clear()
	p = main.player
	p.facing = 0.0
	p.mouse_aim = false
	main.mouse_aim = false
	mt.unlock_weapon("twin_fang")
	mt.unlock_weapon("nova_burst")
	# overwrite whatever the starter packs stocked: these checks are exact
	mt.fuel = {"twin_fang": 0, "nova_burst": 4}
	# drive the REAL menu path exactly like pause -> hangar -> WEAPONS
	var list: Array = [""]
	for w in mt.unlocked_weapons:
		list.append(w)
	main.weapon_menu_index = list.find("nova_burst")
	main._handle_weapons_acts(["confirm"])
	check("menu equip updates Meta", mt.equipped_weapon, "nova_burst")
	check("menu equip reaches LIVE player", p.equipped_weapon, "nova_burst")
	# burn the stock dry mid-run: the secondary denies (no shot), equip stays
	mt.fuel["nova_burst"] = 1
	clear_bullets()
	main.fire_secondary()
	check("stock emptied", mt.fuel_count("nova_burst"), 0)
	clear_bullets()
	main.fire_secondary()   # dry -> denied toast, no nova
	check("dry secondary: no bullet", main.bullets.size(), 0)
	check("equip kept when dry", p.equipped_weapon, "nova_burst")
	# the primary keeps firing through the dry spell
	clear_bullets()
	main.shoot()
	check("primary fires while dry", main.bullets.size(), 1)
