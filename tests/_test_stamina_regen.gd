extends SceneTree
# Tier 1 #9 (2026-12-16) — stamina regen-rank meta upgrade (RECOVERY).
#   - Meta catalog row: id stamina_regen, max 3, base 60 (costs 60/240/540)
#   - Meta.recompute sets player.stamina_regen = 0.6 * (1 + 0.25 * rank)
#   - Live regen per step honors the rank; idle gate unchanged; cap clamps
#   - Ranks ride saves, refund returns the spend, junk rank clamped
#   - apply_to_player refills stamina and keeps the rank rate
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
		3:
			run_checks()
		9:
			restore_all()
			quit(1 if fails > 0 else 0)

func run_checks() -> void:
	print("=== Tier 1 #9 stamina regen-rank meta (RECOVERY) ===")
	var P: GDScript = load("res://player.gd")
	# --- catalog row ---------------------------------------------------------
	var row := {}
	for u in mt.UPGRADES:
		if str(u.get("id", "")) == "stamina_regen":
			row = u
	check("catalog has stamina_regen row", row.size() > 0, true)
	check("row name RECOVERY", str(row.get("name", "")), "RECOVERY")
	check("row max 3", int(row.get("max", 0)), 3)
	check("row base 60", int(row.get("base", 0)), 60)
	check("row not extended-gated", int(row.get("ext_from", 0)), 0)

	# --- buy curve + recompute math -----------------------------------------
	mt.new_game()
	check("fresh rank 0", mt.rank_of("stamina_regen"), 0)
	check("cost rank 1 = 60", mt.cost_of("stamina_regen"), 60)
	mt.essence = 5000
	check("buy rank 1", mt.buy("stamina_regen"), true)
	check("cost rank 2 = 240", mt.cost_of("stamina_regen"), 240)
	check("buy rank 2", mt.buy("stamina_regen"), true)
	check("cost rank 3 = 540", mt.cost_of("stamina_regen"), 540)
	check("buy rank 3", mt.buy("stamina_regen"), true)
	check("rank 3 reached", mt.rank_of("stamina_regen"), 3)
	check("cannot buy past max", mt.buy("stamina_regen"), false)
	check("spent 840 total", 5000 - mt.essence, 840)
	check("refund matches spend", mt.refund_cost("stamina_regen"), 840)

	# --- player default + recompute per rank ---------------------------------
	var p = P.new()
	check_near("base regen const", p.STAMINA_REGEN_BASE, 0.6)
	check_near("fresh player regen 0.6", p.stamina_regen, 0.6)
	for r in range(0, 4):
		mt.ranks["stamina_regen"] = r
		p.level = 1
		mt.recompute(p)
		check_near("rank %d regen = 0.6*(1+0.25r)" % r, p.stamina_regen, 0.6 * (1.0 + 0.25 * r))

	# --- live regen per step honors the rank ---------------------------------
	# rank 0: +0.6 per step once idle >= delay
	mt.ranks["stamina_regen"] = 0
	mt.recompute(p)
	p.stamina = 50.0
	p.stamina_idle = p.STAMINA_REGEN_DELAY
	p.update()
	check_near("rank 0 live tick +0.6", p.stamina, 50.6)
	# rank 1: +0.75
	mt.ranks["stamina_regen"] = 1
	mt.recompute(p)
	p.stamina = 50.0
	p.stamina_idle = p.STAMINA_REGEN_DELAY
	p.update()
	check_near("rank 1 live tick +0.75", p.stamina, 50.75)
	# rank 3: +1.05
	mt.ranks["stamina_regen"] = 3
	mt.recompute(p)
	p.stamina = 50.0
	p.stamina_idle = p.STAMINA_REGEN_DELAY
	p.update()
	check_near("rank 3 live tick +1.05", p.stamina, 51.05)
	# idle gate still blocks regen at any rank
	p.stamina = 50.0
	p.stamina_idle = p.STAMINA_REGEN_DELAY - 1
	p.update()
	check_near("gate holds at rank 3 (idle delay-1)", p.stamina, 50.0)
	# cap: fills to max, never past
	p.stamina = p.stamina_max - 0.2
	p.stamina_idle = p.STAMINA_REGEN_DELAY
	p.update()
	check_near("cap clamps at max", p.stamina, p.stamina_max)
	# unboosted idle counter no longer ticks down stamina below max after regen
	p.update()
	check_near("stays at max on next tick", p.stamina, p.stamina_max)

	# --- apply_to_player refills + keeps rank rate ----------------------------
	mt.apply_to_player(p)
	check_near("apply_to_player regen rate", p.stamina_regen, 0.6 * (1.0 + 0.25 * 3))
	check_near("apply_to_player full stamina", p.stamina, p.stamina_max)

	# --- save round-trip -------------------------------------------------------
	if main.state != "game":
		main.start_game()
	mt.ranks["stamina_regen"] = 2
	mt.recompute(main.player)
	mt.save_slot(1, main)
	mt.ranks["stamina_regen"] = 0
	var ok: bool = mt.load_slot(1, main)
	check("load ok", ok, true)
	check("load restores rank 2", mt.rank_of("stamina_regen"), 2)
	check_near("loaded player has rank 2 rate", main.player.stamina_regen, 0.9)
	# junk rank clamped to max
	var slot: String = mt.slot_path(1)
	var fr := FileAccess.open(slot, FileAccess.READ)
	var saved: Dictionary = JSON.parse_string(fr.get_as_text())
	fr.close()
	saved["ranks"]["stamina_regen"] = 99
	_write(slot, JSON.stringify(saved))
	var ok2: bool = mt.load_slot(1, main)
	check("load junk rank ok", ok2, true)
	# save validation drops out-of-range ranks (same rule as hull 99)
	check("junk rank over max dropped", mt.rank_of("stamina_regen"), 0)
	check_near("dropped rank -> base regen", main.player.stamina_regen, 0.6)

	# --- source wiring ---------------------------------------------------------
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	var msrc := FileAccess.get_file_as_string("res://meta.gd")
	check("player.gd uses stamina_regen in tick", psrc.contains("stamina + stamina_regen"), true)
	check("player.gd no hardcoded + 0.6 tick", psrc.contains("stamina + 0.6)"), false)
	check("meta.gd recompute reads stamina_regen rank", msrc.contains("rank_of(\"stamina_regen\")"), true)

	# cleanup UI-visible state
	mt.new_game()
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
