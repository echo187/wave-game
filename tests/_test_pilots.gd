extends SceneTree
# CHAR1 pilot layer:
#   - PILOTS table shape (3 rows, unique ids, trait blocks)
#   - pilot_valid / pilot_trait junk discipline
#   - pilot_summary compact trait lines
#   - player trait multipliers + shield-bonus stacking with the hull
#   - the live Meta node carries a valid ship_pilot
# House rule (see _test_fuel.gd): NEVER load("res://meta.gd")/player.gd from
# _init() in -s mode - autoload identifiers are not registered yet and the
# compile dies. All work happens in _initialize(); Meta comes from root.
# Pure logic only - no user:// writes (no new_game() - it would clobber saves).

var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var Game = load("res://game_constants.gd")
	if Game == null:
		print("game_constants load failed")
		quit(1)
		return

	# --- table shape ---------------------------------------------------------
	check("PILOTS row count", Game.PILOTS.size(), 3)
	var seen := {}
	var dup := false
	for p in Game.PILOTS:
		check("row %s has name+desc+traits" % p["id"],
				p.has("name") and p.has("desc") and p.has("traits"), true)
		var pid := str(p["id"])
		if seen.has(pid):
			dup = true
		seen[pid] = true
	check("no duplicate ids", dup, false)

	# --- validation + traits ---------------------------------------------------
	check("ace valid", Game.pilot_valid("ace"), true)
	check("wraith valid", Game.pilot_valid("wraith"), true)
	check("junk rejected", Game.pilot_valid("nope"), false)
	check("ace neutral dmg", Game.pilot_trait("ace", "dmg_mult", 1.0), 1.0)
	check("bastion shield trait", Game.pilot_trait("bastion", "shield_bonus", 0.0), 1.0)
	check("wraith speed trait", Game.pilot_trait("wraith", "speed_mult", 1.0), 1.10)
	check("junk falls back to default", Game.pilot_trait("nope", "dmg_mult", 1.0), 1.0)

	# --- summaries -------------------------------------------------------------
	check("summary ace balanced", Game.pilot_summary("ace"), "BALANCED")
	check("summary bastion", Game.pilot_summary("bastion"), "DMG -5%, SPD -5%, SHIELD +1")
	check("summary wraith", Game.pilot_summary("wraith"), "DMG -10%, SPD +10%")

	# --- player integration (autoloads exist by _initialize) ------------------
	var PlayerScr = load("res://player.gd")
	if PlayerScr == null:
		print("player load failed")
		quit(1)
		return
	var p = PlayerScr.new()
	p.pilot = "wraith"
	p.hull = "sierpinski"
	check("player pilot speed mult", p.pilot_speed_mult(), 1.10)
	check("player pilot dmg mult", p.pilot_dmg_mult(), 0.90)
	check("speed_mult carries pilot", p.speed_mult(), 1.10)
	check("dmg_mult carries pilot", p.dmg_mult(), 0.90)
	p.pilot = "bastion"
	p.hull = "sierpinski"
	check("bastion shield bonus (sierpinski)", p.hull_shield_bonus(), 1)
	p.hull = "stellated"
	check("bastion+thorn shield nets zero", p.hull_shield_bonus(), 0)
	p.pilot = "ace"
	p.hull = "sierpinski"
	check("ace no shield bonus", p.hull_shield_bonus(), 0)
	p.free()

	# --- live meta node ----------------------------------------------------------
	var mt = root.get_node_or_null("Meta")
	if mt == null:
		check("Meta autoload node present", false, true)
	else:
		check("meta ship_pilot valid", Game.pilot_valid(str(mt.ship_pilot)), true)

	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
