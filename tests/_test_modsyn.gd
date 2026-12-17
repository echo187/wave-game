extends SceneTree
# Tier 1 #13 (2026-12-16) — mod synergy tags + tooltip matrix + 4th slot:
#   - Game.MOD_TAGS covers every mod in MOD_NAME; MOD_SYNERGIES rows complete
#   - mod_tag_count / synergy_active / active_synergies / mod_tooltip helpers
#   - effects: OVERCHARGE (+10% dmg), RESONANCE (+15% essence via scavenger x2),
#     FORTRESS (+1 max shield in Meta.recompute); no-synergy pins unchanged
#   - 4th slot: player.extra_slot / equip_slots() / unlock_extra_slot()
#   - _handle_loadout_acts wraps across 4 slots once unlocked; slot 4 cycles mods
#   - MOD CORE drop: PowerUp type "core" (teal, label M), _grant_powerup unlocks
#     the 4th slot + toast, a duplicate pays +500 score; start_game resets it
#   - HUD loadout screen wiring (dynamic slot count, tags, active synergies)
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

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
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
			main.spawn_timer = -99999
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func run_checks() -> void:
	print("=== Tier 1 #13 mod synergy tags + 4th slot ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")
	# --- data integrity --------------------------------------------------------
	check("MOD_TAGS covers all 13 mods", G.MOD_TAGS.size(), 13)
	var known_tags := ["OFFENSE", "DEFENSE", "MOBILITY", "UTILITY", "RISK", "TIME", "ECONOMY"]
	var cov_ok := true
	var tag_ok := true
	for id in G.MOD_NAME:
		if not G.MOD_TAGS.has(id):
			cov_ok = false
			continue
		var tg: Array = G.MOD_TAGS[id]
		if tg.is_empty():
			tag_ok = false
		for t in tg:
			if not known_tags.has(str(t)):
				tag_ok = false
	for id in G.MOD_TAGS:
		if not G.MOD_NAME.has(id):
			cov_ok = false
	check("every mod has a tag row", cov_ok, true)
	check("every tag is a known tag", tag_ok, true)
	check("3 synergy rows", G.MOD_SYNERGIES.size(), 3)
	var rows_ok := true
	for s in G.MOD_SYNERGIES:
		if not (s.has("id") and s.has("name") and s.has("desc") and s.has("tags") and s.has("color")):
			rows_ok = false
		for tag in s["tags"]:
			if not known_tags.has(str(tag)):
				rows_ok = false
			var used := false
			for id in G.MOD_TAGS:
				if G.MOD_TAGS[id].has(str(tag)):
					used = true
			if not used:
				rows_ok = false
	check("synergy rows well formed + tags used", rows_ok, true)
	check("SYNERGY_DMG_MULT", G.SYNERGY_DMG_MULT, 1.10)
	check("SYNERGY_ESSENCE_MULT", G.SYNERGY_ESSENCE_MULT, 1.15)
	check("SYNERGY_SHIELD_BONUS", G.SYNERGY_SHIELD_BONUS, 1)

	# --- tag counting + synergy matching --------------------------------------
	check("glass+berserk OFFENSE 2", G.mod_tag_count(["glass", "berserk", ""], "OFFENSE"), 2)
	check("glass+berserk RISK 2", G.mod_tag_count(["glass", "berserk", ""], "RISK"), 2)
	check("runner x2 MOBILITY 2", G.mod_tag_count(["runner", "runner", ""], "MOBILITY"), 2)
	check("empty loadout DEFENSE 0", G.mod_tag_count(["", "", ""], "DEFENSE"), 0)
	check("fortress: aegis+heavy", G.synergy_active(["aegis", "heavy", ""], "fortress"), true)
	check("fortress: aegis+laststand", G.synergy_active(["aegis", "laststand", ""], "fortress"), true)
	check("fortress: one DEFENSE mod only", G.synergy_active(["aegis", "", ""], "fortress"), false)
	check("fortress: heavy+sharpshot no", G.synergy_active(["heavy", "sharpshot", ""], "fortress"), false)
	check("overcharge: sharpshot+magnet", G.synergy_active(["sharpshot", "magnet", ""], "overcharge"), true)
	check("overcharge: sharpshot+scholar", G.synergy_active(["sharpshot", "scholar", ""], "overcharge"), true)
	check("overcharge: sharpshot alone no", G.synergy_active(["sharpshot", "", ""], "overcharge"), false)
	check("overcharge: magnet alone no", G.synergy_active(["magnet", "", ""], "overcharge"), false)
	check("resonance: scavenger+scholar", G.synergy_active(["scavenger", "scholar", ""], "resonance"), true)
	check("resonance: scavenger alone no", G.synergy_active(["scavenger", "", ""], "resonance"), false)
	check("resonance: scholar alone no", G.synergy_active(["scholar", "", ""], "resonance"), false)
	check("unknown synergy id false", G.synergy_active(["aegis", "heavy", ""], "nope"), false)
	check("glass+berserk: no active synergy", G.active_synergies(["glass", "berserk", ""]).size(), 0)
	var act1: Array = G.active_synergies(["sharpshot", "magnet", "aegis"])
	check("sharpshot+magnet+aegis: 1 synergy", act1.size(), 1)
	check("  -> overcharge", str(act1[0]["id"]), "overcharge")
	var act2: Array = G.active_synergies(["sharpshot", "magnet", "aegis", "laststand"])
	check("4 mods: 2 synergies", act2.size(), 2)
	var ids := []
	for s in act2:
		ids.append(str(s["id"]))
	check("  -> overcharge + fortress", ids.has("overcharge") and ids.has("fortress"), true)

	# --- tooltip matrix --------------------------------------------------------
	var tt: Dictionary = G.mod_tooltip("sharpshot")
	check("tooltip name", str(tt.get("name", "")), "SHARPSHOT")
	check("tooltip desc", str(tt.get("desc", "")), str(G.MOD_DESC["sharpshot"]))
	check("tooltip tags", str(tt.get("tags", [])), str(["OFFENSE"]))
	check("tooltip sharpshot -> OVERCHARGE", tt.get("synergies", []).has("OVERCHARGE"), true)
	check("tooltip aegis -> FORTRESS", G.mod_tooltip("aegis").get("synergies", []).has("FORTRESS"), true)
	check("tooltip scavenger -> RESONANCE", G.mod_tooltip("scavenger").get("synergies", []).has("RESONANCE"), true)
	check("tooltip magnet -> OVERCHARGE", G.mod_tooltip("magnet").get("synergies", []).has("OVERCHARGE"), true)
	check("tooltip chronovore -> no synergy", G.mod_tooltip("chronovore").get("synergies", []).size(), 0)
	check("tooltip unknown id empty", str(G.mod_tooltip("nope").get("name", "")), "")

	# --- live effects ----------------------------------------------------------
	var p = P.new()
	p.loadout = ["", "", ""]
	check_near("plain dmg 1.0", p.dmg_mult(), 1.0)
	p.shield_hp = 1
	p.loadout = ["glass", "berserk", ""]
	check_near("glass+berserk unchanged 2.25", p.dmg_mult(), 2.25)
	p.shield_hp = 3
	p.loadout = ["sharpshot", "magnet", ""]
	check_near("overcharge dmg x1.10", p.dmg_mult(), 1.10)
	p.loadout = ["sharpshot", "scholar", ""]
	check_near("scholar+overcharge: 0.85 x1.10", p.dmg_mult(), 0.85 * 1.10)
	p.loadout = ["", "", ""]
	check_near("plain essence 1.0", p.essence_mult(), 1.0)
	p.loadout = ["scavenger", "", ""]
	check_near("scavenger essence 1.5", p.essence_mult(), 1.5)
	p.loadout = ["scavenger", "scholar", ""]
	check_near("resonance essence 1.5 x1.15", p.essence_mult(), 1.5 * 1.15)
	p.loadout = ["scholar", "", ""]
	check_near("scholar alone essence 1.0", p.essence_mult(), 1.0)
	# fortress shield in Meta.recompute
	p.level = 1
	p.loadout = ["", "", ""]
	mt.recompute(p)
	var sm0: int = p.shield_max
	p.loadout = ["aegis", "heavy", ""]
	mt.recompute(p)
	check("fortress + heavy: shield_max +3", p.shield_max, sm0 + 3)
	p.loadout = ["aegis", "", ""]
	mt.recompute(p)
	check("one DEFENSE mod: no bonus", p.shield_max, sm0)
	p.loadout = ["heavy", "", ""]
	mt.recompute(p)
	check("heavy alone still +2 (regression)", p.shield_max, sm0 + 2)
	p.loadout = ["glass", "aegis", "laststand"]
	mt.recompute(p)
	check("glass+fortress floor >= 1", p.shield_max >= 1, true)
	p.loadout = ["", "", ""]
	mt.recompute(p)

	# --- 4th slot API ----------------------------------------------------------
	var p2 = P.new()
	check("fresh: extra_slot false", p2.extra_slot, false)
	check("fresh: equip_slots 3", p2.equip_slots(), 3)
	check("fresh: loadout size 3", p2.loadout.size(), 3)
	check("unlock_extra_slot true", p2.unlock_extra_slot(), true)
	check("extra_slot true", p2.extra_slot, true)
	check("equip_slots 4", p2.equip_slots(), 4)
	check("loadout grown to 4", p2.loadout.size(), 4)
	check("4th slot empty", str(p2.loadout[3]), "")
	check("second unlock false", p2.unlock_extra_slot(), false)
	check("loadout still size 4", p2.loadout.size(), 4)
	# a mod in the 4th slot drives the synergy + stats
	p2.loadout = ["aegis", "heavy", "", "sharpshot"]
	p2.level = 1
	mt.recompute(p2)
	check("4th-slot fortress still applies", p2.shield_max, sm0 + 3)

	# --- loadout nav wraps across 4 slots once unlocked ------------------------
	var pl = main.player
	pl.level = 14
	pl.loadout = ["", "", ""]
	pl.extra_slot = false
	main.equip_index = 0
	main._handle_loadout_acts(["move_left"])
	check("3 slots: left from 0 -> 2", main.equip_index, 2)
	main._handle_loadout_acts(["move_right"])
	check("3 slots: right from 2 -> 0", main.equip_index, 0)
	pl.unlock_extra_slot()
	main._handle_loadout_acts(["move_left"])
	check("4 slots: left from 0 -> 3", main.equip_index, 3)
	main._handle_loadout_acts(["move_right"])
	check("4 slots: right from 3 -> 0", main.equip_index, 0)
	main._handle_loadout_acts(["move_left"])
	main._handle_loadout_acts(["move_left"])
	check("4 slots: left from 3 -> 2", main.equip_index, 2)
	main.equip_index = 3
	main._handle_loadout_acts(["move_down"])
	check("slot 4 cycles to a mod", str(pl.loadout[3]) != "", true)
	check("slot 4 got sharpshot (first unlocked)", str(pl.loadout[3]), "sharpshot")

	# --- MOD CORE drop ---------------------------------------------------------
	var PU: GDScript = load("res://powerup.gd")
	var pu_probe = PU.new()
	pu_probe.type = "core"
	check("core color", pu_probe._color(), Color(0.35, 1.0, 0.85))
	check("core label M", pu_probe._label(), "M")
	pu_probe.free()
	pl.extra_slot = false
	pl.loadout = ["", "", ""]
	main.toast_text = ""
	main.score = 0
	var core = main._spawn_drop("core", pl.position)
	main._grant_powerup(core)
	check("core unlocks 4th slot", pl.extra_slot, true)
	check("core grows loadout to 4", pl.loadout.size(), 4)
	check("core toast", main.toast_text, "4TH MOD SLOT UNLOCKED")
	var core2 = main._spawn_drop("core", pl.position)
	main._grant_powerup(core2)
	check("duplicate core pays 500 score", main.score, 500)
	check("duplicate core toast", main.toast_text.contains("4TH SLOT ALREADY ACTIVE"), true)
	# a fresh run resets the extra slot
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	check("start_game: new player, no extra slot", main.player.extra_slot, false)
	check("start_game: equip_slots back to 3", main.player.equip_slots(), 3)

	# --- source wiring ---------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	var mtsrc := FileAccess.get_file_as_string("res://meta.gd")
	check("kill drop spawns core", msrc.contains("_spawn_drop(\"core\", e.position)"), true)
	check("grant handles core", msrc.contains("\"core\":\n\t\t\t# #13: rare MOD CORE drop"), true)
	check("loadout nav uses equip_slots", msrc.contains("var n: int = player.equip_slots() if player != null else 3"), true)
	check("hud draws dynamic slots", hsrc.contains("var n: int = p.equip_slots()   # #13: 3 normally, 4 with a MOD CORE"), true)
	check("hud draws tags", hsrc.contains("Game.mod_tags(modid)"), true)
	check("hud draws active synergies", hsrc.contains("Game.active_synergies(p.loadout)"), true)
	check("player dmg reads overcharge", psrc.contains("Game.synergy_active(loadout, \"overcharge\")"), true)
	check("player essence reads resonance", psrc.contains("Game.synergy_active(loadout, \"resonance\")"), true)
	check("meta shield reads fortress", mtsrc.contains("Game.synergy_active(p.loadout, \"fortress\")"), true)

	main.state = "title"
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
