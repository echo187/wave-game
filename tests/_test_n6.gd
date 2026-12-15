extends SceneTree
# N6 weapon balance harness: fires the LIVE code paths (shoot / fire_charge /
# fire_secondary / fire_secondary_charge / shield slam) and measures per-volley
# damage + fuel economics, then renders the DPS/TTK table against live enemy
# HP pools (enemy setup(lvl) x difficulty mults). Prints the table and asserts
# structural sanity; the band checks pin whatever the retune settles on.
# Run: Godot --headless --path . -s tests/_test_n6.gd

var main
var G          # Game autoload (runtime ref: parse-time Game. poisons -s)
var M          # Meta autoload
var p
var fails := 0

const BOSS_W := ["twin_fang", "nova_burst", "homing_lance", "hydra_volley",
	"lattice_beam", "prism_spiral", "shard_chorus", "null_void"]
const ENEMY_KINDS := ["triangle_chaser", "octa_dart", "ico_spinner", "hex_skitter",
	"zigzagger", "miner", "shield_bearer", "halo", "dodeca_golem"]

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-12s want %-12s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	if main == null or not is_instance_valid(main):
		quit(1); return
	if main.state != "game":
		main.start_game()
		p = main.player
		G = root.get_node("Game")
		M = root.get_node("Meta")
		run()
		quit(1 if fails > 0 else 0)

# --- measurement helpers -----------------------------------------------------
func fire_count(fn: Callable) -> Dictionary:
	# clear, fire once, measure the volley
	for b in main.bullets:
		b.queue_free()
	main.bullets.clear()
	fn.call()
	var dmg := 0
	var n := 0
	var types := {}
	for b in main.bullets:
		dmg += int(b.dmg)
		n += 1
		types[b.type] = types.get(b.type, 0) + 1
	return {"dmg": dmg, "n": n, "types": types}

func enemy_hp(kind: String, lvl: int) -> int:
	var e = load("res://%s.gd" % kind).new()
	e.setup(lvl)
	return int(ceil(float(e.hp) * G.total_mult("enemy_hp")))

func run() -> void:
	print("== N6 BALANCE TABLE (baseline loadout: no mods, normal, NG+0) ==")
	# --- primary fire modes (per trigger pull) ---
	var prim := {}
	for lvl in [1, 2, 3]:
		p.weapon_level = lvl
		prim[lvl] = fire_count(func(): main.shoot())
		p.charging = false
	p.weapon_level = 3
	var chg = fire_count(func(): main.fire_charge())
	print("primary lvl1 pull: %d dmg (%d bolts) | lvl2: %d (%d) | lvl3: %d (%d)" % [
		prim[1]["dmg"], prim[1]["n"], prim[2]["dmg"], prim[2]["n"], prim[3]["dmg"], prim[3]["n"]])
	print("charge shot: %d dmg | shield slam consts: bolts=%d dmg=%s" % [
		chg["dmg"], main.SLAM_BOLTS, main.SLAM_BOLT_DMG])
	check("lvl2 twin == lvl1 x2 damage", prim[2]["dmg"], prim[1]["dmg"] * 2)
	check("lvl3 is a real tier jump", prim[3]["dmg"] >= prim[2]["dmg"] + 4, true)
	check("charge shot outs damage a lvl3 pull", chg["dmg"] > prim[3]["dmg"], true)

	# --- boss weapons: tap (1 cell) + charge volley (5 cells) ---
	print("")
	print("%-14s %8s %8s %10s %10s" % ["weapon", "tap dmg", "tap/cell", "chg dmg", "chg/cell"])
	var tap := {}
	var chgv := {}
	for wid in BOSS_W:
		p.equipped_weapon = wid
		M.add_fuel(wid, 50)
		tap[wid] = fire_count(func(): main.fire_secondary())
		M.add_fuel(wid, 50)
		chgv[wid] = fire_count(func(): main.fire_secondary_charge())
	# fuel bookkeeping: exact costs per volley
	for wid in BOSS_W:
		p.equipped_weapon = wid
		var before: int = M.fuel_count(wid)
		fire_count(func(): main.fire_secondary())
		check("%s: tap costs exactly 1 cell" % wid, before - M.fuel_count(wid), 1)
		var before2: int = M.fuel_count(wid)
		fire_count(func(): main.fire_secondary_charge())
		check("%s: charge costs CHARGE_COST cells" % wid, before2 - M.fuel_count(wid), G.CHARGE_COST)
		print("%-14s %8d %8.1f %10d %10.1f" % [wid, tap[wid]["dmg"],
			float(tap[wid]["dmg"]), chgv[wid]["dmg"], float(chgv[wid]["dmg"]) / float(G.CHARGE_COST)])
	p.equipped_weapon = ""

	# --- sustained DPS (fuel-regen-limited): 1 cell per REGEN_EVERY s ---
	var regen_s: float = float(G.REGEN_EVERY)
	print("")
	print("%-14s %12s %12s" % ["weapon", "tap DPS", "chg DPS"])
	for wid in BOSS_W:
		var td: float = float(tap[wid]["dmg"]) / regen_s
		# charge volley: 5 cells of regen + 0.9s wind-up share the same budget
		var cd: float = float(chgv[wid]["dmg"]) / (5.0 * regen_s)
		print("%-14s %12.2f %12.2f" % [wid, td, cd])

	# --- TTK table vs live enemy HP pools (seconds, regen-limited tap DPS) ---
	print("")
	var pools := {}
	for kind in ENEMY_KINDS:
		for lvl in [1, 10, 20]:
			pools["%s L%d" % [kind, lvl]] = enemy_hp(kind, lvl)
	print("enemy HP pools:", pools)
	print("")
	var hdr := "%-14s" % "TTK (s, tap)"
	for k in pools.keys():
		hdr += "%14s" % k
	print(hdr)
	for wid in BOSS_W:
		var row := "%-14s" % wid
		for k in pools.keys():
			var hp: int = pools[k]
			var dps: float = float(tap[wid]["dmg"]) / regen_s
			row += "%14.2f" % (float(hp) / dps)
		print(row)

	# --- balance bands (what the retune must hold) ---
	print("")
	var tap_d := {}
	for wid in BOSS_W:
		tap_d[wid] = tap[wid]["dmg"]
	var mx := 0
	var mn := 99999
	for wid in BOSS_W:
		mx = maxi(mx, tap_d[wid])
		mn = mini(mn, tap_d[wid])
	print("tap volley dmg spread: min %d max %d" % [mn, mx])
	# every weapon must stay within a band of the field median-ish spread
	check("no tap weapon is < 25% of the best", mn * 4 >= mx, true)
	# N6 retune pin: lattice = 3x baseline identity weight (4 base dmg x 3)
	check("lattice tap = 3x baseline (N6 retune)", tap["lattice_beam"]["dmg"], 12)
	check("lattice charge volley = 3x too", chgv["lattice_beam"]["dmg"], 36 * 3)
	check("identity weight table covers every boss weapon",
		G.BOSS_WPN_DMG.keys().size(), BOSS_W.size())
	# lattice beams pierce: a piercing single bolt earns more per cell than
	# its raw damage suggests - pin the piercing flag so the table can't lie
	p.equipped_weapon = "lattice_beam"
	M.add_fuel("lattice_beam", 50)
	var lat := fire_count(func(): main.fire_secondary())
	var pierces := 0
	for b in main.bullets:
		if b.pierce:
			pierces += 1
	check("lattice tap bolts pierce", pierces, lat["n"])
	p.equipped_weapon = ""
	print("")
	print("N6: %s" % ("ALL PASS" if fails == 0 else "%d FAILS" % fails))
