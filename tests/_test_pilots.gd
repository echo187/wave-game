extends SceneTree
# CHAR1 pilot layer:
#   - PILOTS table shape (3 rows, unique ids, trait blocks)
#   - pilot_valid / pilot_trait junk discipline
#   - pilot_summary compact trait lines
#   - player trait multipliers + shield-bonus stacking with the hull
#   - Meta default + new_game reset
# Pure logic only - no user:// writes.

var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _init() -> void:
	var Game = load("res://game_constants.gd")
	var Meta = load("res://meta.gd")
	var Player = load("res://player.gd")

	# --- table shape ---------------------------------------------------------
	check("PILOTS row count", Game.PILOTS.size(), 3)
	var ids := []
	for p in Game.PILOTS:
		ids.append(str(p["id"]))
		check("row %s has name+desc+traits" % p["id"],
				p.has("name") and p.has("desc") and p.has("traits"), true)
	var seen := {}
	var dup := false
	for i2 in ids:
		if seen.has(i2):
			dup = true
		seen[i2] = true
	check("no duplicate ids", dup, false)

	# --- validation + traits ---------------------------------------------------
	check("ace valid", Game.pilot_valid("ace"), true)
	check("wraith valid", Game.pilot_valid("wraith"), true)
	check("junk rejected", Game.pilot_valid("nope"), false)
	check("ace neutral dmg", Game.pilot_trait("ace", "dmg_mult", 1.0), 1.0)
	check("summary ace balanced", Game.pilot_summary("ace"), "BALANCED")
	check("bastion shield trait", Game.pilot_trait("bastion", "shield_bonus", 0.0), 1.0)
	check("wraith speed trait", Game.pilot_trait("wraith", "speed_mult", 1.0), 1.10)
	check("junk falls back to default", Game.pilot_trait("nope", "dmg_mult", 1.0), 1.0)

	# --- summaries -------------------------------------------------------------
	check("ace summary", Game.pilot_summary("ace"), "BALANCED")
	check("bastion summary", Game.pilot_summary("bastion"), "DMG -5%, SPD -5%, SHIELD +1")
	check("wraith summary", Game.pilot_summary("wraith"), "DMG -10%, SPD +10%")

	# --- player integration ----------------------------------------------------
	var p = Player.new()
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
	check("ace no shield bonus", p.hull_shield_bonus(), 0)

	# --- meta defaults -----------------------------------------------------------
	var m = Meta.new()
	check("meta default pilot", m.ship_pilot, "ace")
	m.ship_pilot = "wraith"
	m.new_game()
	check("new_game resets pilot", m.ship_pilot, "ace")

	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
