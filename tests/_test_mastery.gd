extends SceneTree
# Tier 1 #7 (2026-12-16) — weapon mastery XP per run.
#   - Game tables: mastery_valid, mastery_weapon_key, MASTERY_XP thresholds
#   - Player: rank thresholds, add_weapon_mastery rank-up bool, xp cap,
#     invalid id / non-positive xp rejected, independent tracks, +8%/rank mult
#   - Live damage: blaster tap + charge, boss weapon tap + charge volley all
#     scale with the weapon's own mastery rank; dmg_override (slam/phantom)
#     bypasses it; parry type is untracked
#   - _award_weapon_mastery converts damage -> xp (boss and enemy paths), shows
#     the rank-up toast, parry gives nothing
#   - Save round-trip: weapon_mastery rides the save, junk keys dropped,
#     diagnose_save reports bad entries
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
	print("%-50s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-50s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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

func _first_dmg() -> int:
	return int(main.bullets[0].dmg) if main.bullets.size() > 0 else -1

func run_checks() -> void:
	print("=== Tier 1 #7 weapon mastery XP per run ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")
	# --- Game tables ---------------------------------------------------------
	check("thresholds [0,50,150,350]", str(G.MASTERY_XP), str([0, 50, 150, 350]))
	check("max rank 3", G.MASTERY_MAX_RANK, 3)
	check("blaster valid", G.mastery_valid("blaster"), true)
	check("twin_fang valid", G.mastery_valid("twin_fang"), true)
	check("bogus invalid", G.mastery_valid("bogus"), false)
	check("key normal -> blaster", G.mastery_weapon_key("normal"), "blaster")
	check("key hyper -> blaster", G.mastery_weapon_key("hyper"), "blaster")
	check("key charge -> blaster", G.mastery_weapon_key("charge"), "blaster")
	check("key twin_fang -> twin_fang", G.mastery_weapon_key("twin_fang"), "twin_fang")
	check("key parry untracked", G.mastery_weapon_key("parry"), "")

	# --- Player rank logic ---------------------------------------------------
	var p = P.new()
	check("fresh rank 0", p.mastery_rank("blaster"), 0)
	check("fresh xp 0", p.mastery_xp("blaster"), 0)
	check_near("fresh mult 1.0", p.mastery_mult("blaster"), 1.0)
	check("49 xp: no rank up", p.add_weapon_mastery("blaster", 49), false)
	check("49 xp: rank 0", p.mastery_rank("blaster"), 0)
	check("+1 xp crosses 50 -> rank 1", p.add_weapon_mastery("blaster", 1), true)
	check("rank 1", p.mastery_rank("blaster"), 1)
	check_near("rank 1 mult 1.08", p.mastery_mult("blaster"), 1.08)
	check("+100 xp crosses 150 -> rank 2", p.add_weapon_mastery("blaster", 100), true)
	check_near("rank 2 mult 1.16", p.mastery_mult("blaster"), 1.16)
	check("+200 xp crosses 350 -> rank 3", p.add_weapon_mastery("blaster", 200), true)
	check_near("rank 3 mult 1.24", p.mastery_mult("blaster"), 1.24)
	check("more xp at max rank: no rank up", p.add_weapon_mastery("blaster", 500), false)
	check("rank stays 3", p.mastery_rank("blaster"), 3)
	check("twin_fang track independent", p.mastery_rank("twin_fang"), 0)
	check_near("twin_fang mult 1.0", p.mastery_mult("twin_fang"), 1.0)
	check("invalid weapon rejected", p.add_weapon_mastery("bogus", 50), false)
	check("invalid not stored", p.weapon_mastery.has("bogus"), false)
	check("zero xp rejected", p.add_weapon_mastery("blaster", 0), false)
	check("negative xp rejected", p.add_weapon_mastery("blaster", -5), false)
	p.weapon_mastery["blaster"] = G.MASTERY_XP_CAP
	check("xp cap holds", p.add_weapon_mastery("blaster", 50), false)
	check("xp capped", p.mastery_xp("blaster"), G.MASTERY_XP_CAP)

	# --- Live damage: main.start_game() baseline -----------------------------
	if main.state != "game":
		main.start_game()
	var mp = main.player
	check("live player exists", mp != null, true)
	mp.loadout = ["", "", ""]
	mp.weapon_level = 1
	mp.weapon_mastery = {}
	mp.damage_mult = 1.0
	mp.run_buffs = {}
	mp.weapon_powerup = 0
	# blaster tap: rank 0 vs rank 1
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "normal")
	check("blaster tap rank 0 dmg", _first_dmg(), 2)
	mp.weapon_mastery = {"blaster": 50}
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "normal")
	check("blaster tap rank 1 dmg (ceil 2.16)", _first_dmg(), 3)
	# blaster charge: rank 3
	mp.weapon_mastery = {}
	mp.level = 1
	_clear_bullets()
	main.fire_charge()
	check("blaster charge rank 0 dmg", _first_dmg(), 16)
	mp.weapon_mastery = {"blaster": 350}
	_clear_bullets()
	main.fire_charge()
	check("blaster charge rank 3 dmg (ceil 19.84)", _first_dmg(), 20)
	# boss weapon tap
	mp.weapon_mastery = {}
	mp.equipped_weapon = "twin_fang"
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "twin_fang")
	check("twin_fang tap rank 0 dmg", _first_dmg(), 4)
	mp.weapon_mastery = {"twin_fang": 150}
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "twin_fang")
	check("twin_fang tap rank 2 dmg (ceil 4.64)", _first_dmg(), 5)
	# other weapon's mastery does not leak into twin_fang
	mp.weapon_mastery = {"blaster": 350}
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "twin_fang")
	check("blaster rank 3 does not buff twin_fang", _first_dmg(), 4)
	# boss weapon charge volley (spends cells)
	mp.weapon_mastery = {}
	mt.add_fuel("twin_fang", 20)
	_clear_bullets()
	main.fire_secondary_charge()
	check("twin_fang charge rank 0 dmg", _first_dmg(), 12)
	mt.add_fuel("twin_fang", 20)
	mp.weapon_mastery = {"twin_fang": 350}
	_clear_bullets()
	main.fire_secondary_charge()
	check("twin_fang charge rank 3 dmg (ceil 14.88)", _first_dmg(), 15)
	# dmg_override bypasses mastery; untracked parry type untouched
	mp.weapon_mastery = {"blaster": 350}
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "normal", 6.0)
	check("override bypasses mastery", _first_dmg(), 6)
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "spread")
	check("spread uses blaster mastery", _first_dmg(), 2)  # ceil(1 * 1.24) = 2
	mp.weapon_mastery = {}
	_clear_bullets()
	main.add_bullet(mp.position, 0.0, "hyper")
	check("hyper untrained dmg 4", _first_dmg(), 4)

	# --- award path: damage -> xp, rank-up toast -----------------------------
	mp.weapon_mastery = {}
	main._award_weapon_mastery({"type": "normal"}, 4)
	check("award: 4 dmg -> 2 xp", mp.mastery_xp("blaster"), 2)
	main._award_weapon_mastery({"type": "twin_fang"}, 20)
	check("award: boss type -> own track", mp.mastery_xp("twin_fang"), 10)
	check("award: blaster unchanged", mp.mastery_xp("blaster"), 2)
	main._award_weapon_mastery({"type": "parry"}, 99)
	check("award: parry untracked", mp.weapon_mastery.size(), 2)
	mp.weapon_mastery = {"blaster": 48}
	var ranked: bool = main._award_weapon_mastery({"type": "normal"}, 4)
	check("award: crosses 50 -> rank up true", ranked, true)
	check("award: rank 1", mp.mastery_rank("blaster"), 1)
	check("award: toast names the weapon + rank", main.toast_text.find("BLASTER MASTERY 1") >= 0, true)
	check("award: same rank again is false", main._award_weapon_mastery({"type": "normal"}, 4), false)

	# --- save round-trip + junk tolerance + diagnose ------------------------
	mp.weapon_mastery = {"blaster": 150, "twin_fang": 60, "junk": 5}
	var slot: String = mt.slot_path(1)
	mt.save_slot(1, main)
	var diag: Array = mt.diagnose_save(slot)
	var found_bad := false
	for line in diag:
		if str(line).find("WEAPON_MASTERY: 1 BAD ENTRIES") >= 0:
			found_bad = true
	check("diagnose reports bad mastery entry", found_bad, true)
	mp.weapon_mastery = {}
	var ok: bool = mt.load_slot(1, main)
	check("load ok", ok, true)
	var loaded_wm: Dictionary = main.player.weapon_mastery
	check("load restores blaster xp", int(loaded_wm.get("blaster", -1)), 150)
	check("load restores twin_fang xp", int(loaded_wm.get("twin_fang", -1)), 60)
	check("load drops junk weapon key", loaded_wm.has("junk"), false)
	check("load drops junk size", loaded_wm.size(), 2)
	mt.save_slot(1, main)
	check("clean save diagnoses empty", mt.diagnose_save(slot).size(), 0)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
