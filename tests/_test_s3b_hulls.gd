extends SceneTree
# ROADMAP §3b N9 deferred v2 checks (2026-12-17):
#   - per-hull traits in Game.SHIP_HULLS (LATTICE balanced, MERKABA speed +
#     hover saver, THORN damage + one less shield pip)
#   - hull_traits / hull_trait / hull_trait_summary helpers (clone semantics,
#     junk fallback -> sierpinski)
#   - Player trait getters, speed_mult/dmg_mult integration, hover drain
#     scaling, apply_hull_swap validation
# No main scene / no user:// saves touched.

var fails := 0
var g

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-54s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	g = root.get_node("Game")
	run_checks()
	print("S3B HULLS FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(0 if fails == 0 else 1)

func run_checks() -> void:
	print("=== §3b N9 v2: hull traits + mid-run swap ===")
	# --- table + helpers --------------------------------------------------
	check("hull table size", g.SHIP_HULLS.size(), 3)
	var keys := ["speed_mult", "dmg_mult", "thrust_drain_mult", "shield_bonus"]
	for row in g.SHIP_HULLS:
		var id := str(row["id"])
		check_true("%s row has traits dict" % id, typeof(row.get("traits", null)) == TYPE_DICTIONARY)
		for k in keys:
			check_true("%s trait %s present" % [id, k], row.get("traits", {}).has(k))
	var ts: Dictionary = g.hull_traits("sierpinski")
	var tm: Dictionary = g.hull_traits("merkaba")
	var tt: Dictionary = g.hull_traits("stellated")
	check("sierpinski speed", ts["speed_mult"], 1.0)
	check("sierpinski dmg", ts["dmg_mult"], 1.0)
	check("sierpinski drain", ts["thrust_drain_mult"], 1.0)
	check("sierpinski shield", int(ts["shield_bonus"]), 0)
	check("merkaba speed", tm["speed_mult"], 1.08)
	check("merkaba dmg", tm["dmg_mult"], 1.0)
	check("merkaba drain", tm["thrust_drain_mult"], 0.88)
	check("merkaba shield", int(tm["shield_bonus"]), 0)
	check("stellated speed", tt["speed_mult"], 0.96)
	check("stellated dmg", tt["dmg_mult"], 1.12)
	check("stellated drain", tt["thrust_drain_mult"], 1.0)
	check("stellated shield", int(tt["shield_bonus"]), -1)
	# clone semantics: mutating a returned dict must not poison the table
	var tc = g.hull_traits("merkaba")
	tc["speed_mult"] = 9.0
	check("hull_traits returns a clone", g.hull_traits("merkaba")["speed_mult"], 1.08)
	# junk / unknown -> default sierpinski traits
	var tj: Dictionary = g.hull_traits("no_such_hull")
	check("unknown speed falls back", tj["speed_mult"], 1.0)
	check("unknown dmg falls back", tj["dmg_mult"], 1.0)
	check("unknown drain falls back", tj["thrust_drain_mult"], 1.0)
	check("unknown shield falls back", int(tj["shield_bonus"]), 0)
	check("hull_trait known", g.hull_trait("stellated", "dmg_mult", 0.0), 1.12)
	check("hull_trait unknown key -> default", g.hull_trait("stellated", "nope", 7.5), 7.5)
	check("hull_trait junk hull -> default", g.hull_trait("junk", "speed_mult", 0.0), 1.0)
	check("summary sierpinski", g.hull_trait_summary("sierpinski"), "BALANCED FRAME")
	check("summary merkaba", g.hull_trait_summary("merkaba"), "SPEED +8%  HOVER DRAIN -12%")
	check("summary stellated", g.hull_trait_summary("stellated"), "SPEED -4%  DMG +12%  SHIELD -1")
	check("summary junk -> balanced", g.hull_trait_summary("junk"), "BALANCED FRAME")
	check_true("existing hull_name intact", g.hull_name("stellated") == "THORN" and g.hull_name("junk") == "SIERPINSKI")
	check_true("existing hull_valid intact", g.hull_valid("merkaba") and not g.hull_valid("junk"))

	# --- Player integration ----------------------------------------------
	var PS = load("res://player.gd")
	var p = PS.new()
	check("player default hull", p.hull, "sierpinski")
	check("sierp hull_speed_mult", p.hull_speed_mult(), 1.0)
	check("sierp hull_dmg_mult", p.hull_dmg_mult(), 1.0)
	check("sierp hull_thrust_drain_mult", p.hull_thrust_drain_mult(), 1.0)
	check("sierp hull_shield_bonus", p.hull_shield_bonus(), 0)
	check("sierp dmg_mult", p.dmg_mult(), 1.0)
	check("sierp speed_mult", p.speed_mult(), 1.0)
	p.hull = "merkaba"
	check("merkaba speed_mult", p.speed_mult(), 1.08)
	check("merkaba dmg_mult", p.dmg_mult(), 1.0)
	check("merkaba hull_thrust_drain_mult", p.hull_thrust_drain_mult(), 0.88)
	check("merkaba hull_shield_bonus", p.hull_shield_bonus(), 0)
	p.hull = "stellated"
	check("stellated speed_mult", p.speed_mult(), 0.96)
	check("stellated dmg_mult", p.dmg_mult(), 1.12)
	check("stellated hull_shield_bonus", p.hull_shield_bonus(), -1)
	p.hull = "junk"
	check("junk hull reads balanced speed", p.speed_mult(), 1.0)
	check("junk hull reads balanced dmg", p.dmg_mult(), 1.0)
	check("junk hull reads balanced shield", p.hull_shield_bonus(), 0)

	# --- apply_hull_swap --------------------------------------------------
	p.hull = "sierpinski"
	check("swap to merkaba", p.apply_hull_swap("merkaba"), true)
	check("swap updates hull", p.hull, "merkaba")
	check("swap same hull -> no change", p.apply_hull_swap("merkaba"), false)
	check("swap junk -> false", p.apply_hull_swap("junk"), false)
	check("swap junk leaves hull", p.hull, "merkaba")
	check("swap to stellated", p.apply_hull_swap("stellated"), true)
	check("hull now stellated", p.hull, "stellated")
	check_true("speed_mult updated after swap", absf(p.speed_mult() - 0.96) <= 0.0001)
	check_true("dmg_mult updated after swap", absf(p.dmg_mult() - 1.12) <= 0.0001)

	# --- hover drain scales by hull trait ---------------------------------
	var p0 = PS.new()
	p0.hull = "sierpinski"
	p0.thrusting = true
	p0.thrust_gauge = 100.0
	p0.air_t = 1.0
	p0.update()
	var d_sierp: float = 100.0 - p0.thrust_gauge
	check("sierp hover drain per step", d_sierp, 55.0 / 60.0)
	var pm = PS.new()
	pm.hull = "merkaba"
	pm.thrusting = true
	pm.thrust_gauge = 100.0
	pm.air_t = 1.0
	pm.update()
	var d_merk: float = 100.0 - pm.thrust_gauge
	check("merkaba hover drain is 88%", d_merk, d_sierp * 0.88)
	check("existing fuel-saver drain mult kept", pm.thrust_drain_mult(), 1.0)
	for q in [p, p0, pm]:
		q.free()
