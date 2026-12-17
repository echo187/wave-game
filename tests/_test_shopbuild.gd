extends SceneTree
# Tier 3 #22 (2026-12-16) — shop rotating stock / sale rows + build slot-locker:
#   A. rotating stock: SALE_COUNT 3, SALE_DISCOUNT_PCT 25, SHOP_REROLL_PRICE 40,
#      SHOP_ROTATION_MAX 99999; rotation_offers(rot) deterministic, 3 distinct
#      valid ids, different rotations differ, default reads shop_rotation;
#      sale_price = ceil(cost * 75 / 100) on offers, base cost otherwise;
#      can_buy_shop / buy_shop use the sale price; base buy() stays full price;
#      maxed / gated rows refused; reroll_shop spends 40 and advances rotation;
#      live shop routing: sale row buys at sale price, REROLL STOCK row at
#      index base+2, nav wraps to it, denied when broke;
#      save round-trip + junk rotation clamp + diagnose findings
#   B. build slot-locker: BUILD_SLOTS 3, BUILD_MAX_MODS 4; save_build validates
#      and normalizes (junk dropped, padded, empty refused, bad index refused);
#      build_slot / build_slot_filled; apply_build restores loadout, filters to
#      unlocked mods, fills 4th slot only when unlocked; live loadout screen:
#      delete = lock, confirm = load, phase = select next, stats recomputed;
#      mouse registry "builds" select/index; save round-trip + junk builds dropped
#   C. new_game resets rotation + builds; source wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
	if mt == null:
		print("Meta autoload missing"); quit(1); return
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
		2:
			run_checks()
			mt.new_game()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func _clear_tut() -> void:
	main.tut_show = ""
	main.tut_queue.clear()

func _all_upgrade_ids() -> Array:
	var out: Array = []
	for u in mt.UPGRADES:
		out.append(str(u["id"]))
	return out

func _has_line(lines: Array, needle: String) -> bool:
	for l in lines:
		if str(l).find(needle) >= 0:
			return true
	return false

func run_checks() -> void:
	print("=== Tier 3 #22 shop rotating stock / sale rows + build slot-locker ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")

	# ================= A. rotating stock / sale rows ==========================
	check("SALE_COUNT", mt.SALE_COUNT, 3)
	check("SALE_DISCOUNT_PCT", mt.SALE_DISCOUNT_PCT, 25)
	check("SHOP_REROLL_PRICE", mt.SHOP_REROLL_PRICE, 40)
	check("SHOP_ROTATION_MAX", mt.SHOP_ROTATION_MAX, 99999)
	mt.new_game()
	check("fresh: shop_rotation 0", mt.shop_rotation, 0)

	var ids: Array = _all_upgrade_ids()
	var o0: Array = mt.rotation_offers(0)
	check("rotation 0: 3 offers", o0.size(), 3)
	var distinct := true
	for id in o0:
		if not ids.has(id):
			distinct = false
	for a in o0.size():
		for b in range(a + 1, o0.size()):
			if o0[a] == o0[b]:
				distinct = false
	check("offers valid + distinct", distinct, true)
	check("offers deterministic", str(mt.rotation_offers(0)), str(o0))
	var seen := {}
	for r in 12:
		seen[str(mt.rotation_offers(r))] = true
	check("rotations vary (>= 4 sets in 12)", seen.size() >= 4, true)
	check("rotation 1 differs from 0", str(mt.rotation_offers(1)) != str(o0), true)
	mt.shop_rotation = 4
	check("default offers read shop_rotation", str(mt.rotation_offers()), str(mt.rotation_offers(4)))

	# sale_price across the catalog at rotation 3
	mt.shop_rotation = 3
	var sale_ok := true
	var off_ok := true
	var any_sale := false
	for u in mt.UPGRADES:
		var id: String = str(u["id"])
		var base: int = mt.cost_of(id)
		var sp: int = mt.sale_price(id)
		if mt.rotation_has(id):
			any_sale = true
			var want: int = maxi(1, (base * (100 - mt.SALE_DISCOUNT_PCT) + 99) / 100)
			if sp != want or sp >= base:
				sale_ok = false
		else:
			if sp != base:
				off_ok = false
	check("rotation has at least one sale id", any_sale, true)
	check("sale rows price = ceil(cost*75/100)", sale_ok, true)
	check("non-sale rows keep full price", off_ok, true)

	# shop purchase path vs base buy
	var offers3: Array = mt.rotation_offers(3)
	var sid: String = str(offers3[0])
	mt.new_game()
	mt.shop_rotation = 3
	var base_cost: int = mt.cost_of(sid)
	var sale_cost: int = mt.sale_price(sid)
	check("sale id cheaper", sale_cost < base_cost, true)
	mt.essence = sale_cost - 1
	check("sale: can_buy_shop false when short", mt.can_buy_shop(sid), false)
	check("sale: buy_shop refused short", mt.buy_shop(sid), false)
	check("sale: rank untouched", mt.rank_of(sid), 0)
	mt.essence = sale_cost
	check("sale: can_buy_shop true at sale price", mt.can_buy_shop(sid), true)
	check("sale: buy_shop accepted", mt.buy_shop(sid), true)
	check("sale: rank 1", mt.rank_of(sid), 1)
	check("sale: spent sale price", mt.essence, 0)
	# base buy() stays full price (existing API untouched)
	mt.new_game()
	mt.shop_rotation = 3
	mt.essence = base_cost - 1
	check("base buy still needs full price", mt.buy(sid), false)
	mt.essence = base_cost
	check("base buy accepted at full price", mt.buy(sid), true)
	check("base buy spent full price", mt.essence, 0)
	# maxed + gated refusals
	mt.new_game()
	mt.shop_rotation = 3
	mt.essence = 999999
	mt.ranks[sid] = mt.max_of(sid)
	check("maxed row: can_buy_shop false", mt.can_buy_shop(sid), false)
	check("maxed row: buy_shop false", mt.buy_shop(sid), false)
	mt.ranks["hull"] = 3
	mt.best_level = 0
	check("gated row: can_buy_shop false", mt.can_buy_shop("hull"), false)

	# reroll
	mt.new_game()
	check("reroll broke: refused", mt.reroll_shop(), false)
	check("reroll broke: rotation 0", mt.shop_rotation, 0)
	mt.essence = 100
	check("reroll accepted", mt.reroll_shop(), true)
	check("reroll: rotation 1", mt.shop_rotation, 1)
	check("reroll: spent 40", mt.essence, 60)
	check("reroll offers follow rotation 1", str(mt.rotation_offers()), str(mt.rotation_offers(1)))
	check("reroll 2 accepted", mt.reroll_shop(), true)
	check("reroll 2: rotation 2", mt.shop_rotation, 2)
	check("reroll 2: essence 20", mt.essence, 20)
	check("reroll 3 broke: refused", mt.reroll_shop(), false)
	check("reroll 3: rotation stays 2", mt.shop_rotation, 2)

	# live shop routing: sale row buys at sale price
	mt.new_game()
	mt.shop_rotation = 0
	main.start_game()
	_clear_tut()
	main.warp_t = 0.0
	var sidx := -1
	for i in mt.UPGRADES.size():
		if mt.rotation_has(str(mt.UPGRADES[i]["id"]), 0):
			sidx = i
			break
	check("live: a sale row exists", sidx >= 0, true)
	if sidx >= 0:
		var row_id: String = str(mt.UPGRADES[sidx]["id"])
		var live_price: int = mt.sale_price(row_id)
		mt.essence = live_price
		main.shop_index = sidx
		main._handle_shop_acts(["confirm"])
		check("live: sale row bought", mt.rank_of(row_id), 1)
		check("live: charged sale price", mt.essence, 0)
	# REROLL STOCK row at base+2, and move_up wraps onto it
	mt.new_game()
	mt.shop_rotation = 0
	main.shop_index = 0
	main._handle_shop_acts(["move_up"])
	var base_i: int = mt.UPGRADES.size() + G.FUEL_ROWS.size() + main._forge_rows().size()
	check("shop nav wraps to REROLL row", main.shop_index, base_i + 2)
	mt.essence = 100
	main._handle_shop_acts(["confirm"])
	check("live reroll: rotation 1", mt.shop_rotation, 1)
	check("live reroll: spent 40", mt.essence, 60)
	mt.essence = 10
	main._handle_shop_acts(["confirm"])
	check("live reroll broke: rotation stays 1", mt.shop_rotation, 1)
	check("live reroll broke: essence untouched", mt.essence, 10)

	# rotation save round-trip + junk clamps
	mt.new_game()
	mt.shop_rotation = 7
	mt.save_slot(1, main)
	var raw := FileAccess.get_file_as_string(mt.slot_path(1))
	var saved = JSON.parse_string(raw)
	check("save stores shop_rotation", int(saved.get("shop_rotation", -1)), 7)
	mt.shop_rotation = 0
	check("load ok", mt.load_slot(1, main), true)
	_clear_tut()
	check("load restores shop_rotation 7", mt.shop_rotation, 7)
	saved["shop_rotation"] = -5
	_write(mt.slot_path(1), JSON.stringify(saved))
	check("junk negative load ok", mt.load_slot(1, main), true)
	_clear_tut()
	check("junk rotation -5 clamps 0", mt.shop_rotation, 0)
	saved["shop_rotation"] = 1000000
	_write(mt.slot_path(1), JSON.stringify(saved))
	check("huge rotation load ok", mt.load_slot(1, main), true)
	_clear_tut()
	check("huge rotation clamps MAX", mt.shop_rotation, mt.SHOP_ROTATION_MAX)

	# diagnose clean + junk findings
	mt.new_game()
	mt.shop_rotation = 2
	mt.save_build(0, ["aegis", "heavy", ""])
	mt.save_slot(1, main)
	check("diagnose clean save with #22 fields = []", mt.diagnose_save(mt.slot_path(1)).size(), 0)
	var raw2 = JSON.parse_string(FileAccess.get_file_as_string(mt.slot_path(1)))
	raw2["shop_rotation"] = 999999
	raw2["builds"] = [["bogus"], "x", ["aegis", 5], ["sharpshot", "aegis", "magnet", "glass", "heavy"]]
	_write(mt.slot_path(1), JSON.stringify(raw2))
	var diag: Array = mt.diagnose_save(mt.slot_path(1))
	check("diagnose: shop rotation range", _has_line(diag, "SHOP_ROTATION OUT OF RANGE"), true)
	check("diagnose: builds bad entries", _has_line(diag, "BUILDS:"), true)

	# ================= B. build slot-locker ===================================
	check("BUILD_SLOTS", mt.BUILD_SLOTS, 3)
	check("BUILD_MAX_MODS", mt.BUILD_MAX_MODS, 4)
	mt.new_game()
	check("fresh: slot 0 empty", mt.build_slot(0).is_empty(), true)
	check("fresh: slot 0 not filled", mt.build_slot_filled(0), false)
	check("bad index -1 -> []", mt.build_slot(-1).is_empty(), true)
	check("bad index 3 -> []", mt.build_slot(3).is_empty(), true)
	check("save_build bad index false", mt.save_build(5, ["aegis"]), false)

	check("save_build slot 0", mt.save_build(0, ["sharpshot", "magnet", ""]), true)
	check("slot 0 padded to 4", str(mt.build_slot(0)), str(["sharpshot", "magnet", "", ""]))
	check("slot 0 filled", mt.build_slot_filled(0), true)
	check("save_build junk + overflow", mt.save_build(1, ["aegis", "bogus", 5, "heavy", "glass"]), true)
	check("junk dropped, 5th cut", str(mt.build_slot(1)), str(["aegis", "", "", "heavy"]))
	check("save_build overwrite slot 1", mt.save_build(1, ["heavy"]), true)
	check("slot 1 normalized", str(mt.build_slot(1)), str(["heavy", "", "", ""]))
	check("empty loadout refused", mt.save_build(0, []), false)
	check("all-empty loadout refused", mt.save_build(0, ["", "", "", ""]), false)
	check("slot 0 kept after refused save", str(mt.build_slot(0)), str(["sharpshot", "magnet", "", ""]))

	# apply_build: stats-facing loadout restore + unlock filter + 4th slot gate
	var p = P.new()
	p.level = 20
	p.loadout = ["", "", ""]
	mt.save_build(0, ["aegis", "heavy", ""])
	check("apply_build ok", mt.apply_build(0, p), true)
	check("apply_build fills slots", str(p.loadout.slice(0, 3)), str(["aegis", "heavy", ""]))
	p.free()
	var p2 = P.new()
	p2.level = 2   # only sharpshot unlocked
	p2.loadout = ["", "", ""]
	mt.save_build(1, ["aegis", "sharpshot", "magnet"])
	check("apply_build locked mods filter", mt.apply_build(1, p2), true)
	check("locked mods dropped", str(p2.loadout.slice(0, 3)), str(["", "sharpshot", ""]))
	p2.free()
	var p3 = P.new()
	p3.level = 20
	p3.loadout = ["", "", ""]
	mt.save_build(2, ["sharpshot", "magnet", "aegis", "heavy"])
	check("apply_build 3-slot ignores 4th", mt.apply_build(2, p3), true)
	check("3-slot loadout stays size 3", p3.loadout.size(), 3)
	check("3-slot keeps first 3", str(p3.loadout), str(["sharpshot", "magnet", "aegis"]))
	p3.unlock_extra_slot()
	p3.loadout = ["", "", "", ""]
	check("apply_build with 4th slot", mt.apply_build(2, p3), true)
	check("4th slot restored", str(p3.loadout), str(["sharpshot", "magnet", "aegis", "heavy"]))
	p3.free()
	mt.new_game()
	var p4 = P.new()
	p4.level = 20
	p4.loadout = ["sharpshot", "", ""]
	check("apply_build empty slot false", mt.apply_build(0, p4), false)
	check("empty slot leaves loadout", str(p4.loadout), str(["sharpshot", "", ""]))
	p4.free()

	# live loadout screen flow: delete locks, confirm loads, phase selects
	mt.new_game()
	main.start_game()
	_clear_tut()
	main.warp_t = 0.0
	main.player.level = 20
	main.player.loadout = ["", "", ""]
	main.build_index = 0
	main.player.loadout = ["glass", "berserk", ""]
	main.toast_text = ""
	main._handle_loadout_acts(["delete"])
	check("live: build 0 locked", mt.build_slot_filled(0), true)
	check("live: lock toast", main.toast_text.contains("BUILD 1 LOCKED"), true)
	main.player.loadout = ["", "", ""]
	main._handle_loadout_acts(["confirm"])
	check("live: loadout loaded", str(main.player.loadout.slice(0, 3)), str(["glass", "berserk", ""]))
	check("live: load toast", main.toast_text.contains("BUILD 1 LOADED"), true)
	check("live: stats recomputed glass shield max", main.player.shield_max, 2)
	check("live: shield clamped to max", main.player.shield_hp <= main.player.shield_max, true)
	main._handle_loadout_acts(["phase"])
	check("live: phase selects build 2", main.build_index, 1)
	main._handle_loadout_acts(["phase"])
	check("live: phase selects build 3", main.build_index, 2)
	main._handle_loadout_acts(["phase"])
	check("live: phase wraps to build 1", main.build_index, 0)
	main.build_index = 1
	main.player.loadout = ["glass", "berserk", ""]
	main._handle_loadout_acts(["confirm"])
	check("live: empty build confirm denied", str(main.player.loadout.slice(0, 3)), str(["glass", "berserk", ""]))
	# mouse registry hooks
	main._list_select("builds", 2)
	check("mouse select builds -> build_index 2", main.build_index, 2)
	check("mouse list index builds", main._list_index("builds"), 2)

	# builds save round-trip + junk
	mt.new_game()
	mt.save_build(0, ["aegis", "heavy", ""])
	mt.save_build(2, ["sharpshot", "magnet", "glass", "berserk"])
	mt.save_slot(1, main)
	var raw_b = JSON.parse_string(FileAccess.get_file_as_string(mt.slot_path(1)))
	check("save stores builds list", str(typeof(raw_b.get("builds", null))), str(TYPE_ARRAY))
	mt.new_game()
	check("new_game clears builds", mt.build_slot_filled(0), false)
	check("load builds ok", mt.load_slot(1, main), true)
	_clear_tut()
	check("load restores build 0", str(mt.build_slot(0)), str(["aegis", "heavy", "", ""]))
	check("load restores build 2", str(mt.build_slot(2)), str(["sharpshot", "magnet", "glass", "berserk"]))
	var raw_b2 = JSON.parse_string(FileAccess.get_file_as_string(mt.slot_path(1)))
	raw_b2["builds"] = [["sharpshot", "bogus", 5], "junk", ["aegis"], ["x", "y"], ["z"]]
	_write(mt.slot_path(1), JSON.stringify(raw_b2))
	check("junk builds load ok", mt.load_slot(1, main), true)
	_clear_tut()
	check("junk builds slot 0 cleaned", str(mt.build_slot(0)), str(["sharpshot", "", "", ""]))
	check("junk builds slot 1 non-list -> empty", mt.build_slot_filled(1), false)
	check("junk builds slot 2 truncated", str(mt.build_slot(2)), str(["aegis", "", "", ""]))
	check("junk builds 4th entry ignored", mt.build_slot_filled(3), false)

	# new_game resets rotation + builds
	mt.shop_rotation = 5
	mt.save_build(0, ["aegis"])
	mt.new_game()
	check("new_game resets shop_rotation", mt.shop_rotation, 0)
	check("new_game clears builds", mt.build_slot_filled(0), false)

	# ================= C. source wiring =======================================
	var mtsrc := FileAccess.get_file_as_string("res://meta.gd")
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("meta rotation_offers", mtsrc.contains("func rotation_offers(rot: int = -1) -> Array:"), true)
	check("meta sale_price", mtsrc.contains("func sale_price(id: String) -> int:"), true)
	check("meta buy_shop", mtsrc.contains("func buy_shop(id: String) -> bool:"), true)
	check("meta reroll_shop", mtsrc.contains("func reroll_shop() -> bool:"), true)
	check("meta save_build", mtsrc.contains("func save_build(i: int, loadout) -> bool:"), true)
	check("meta apply_build", mtsrc.contains("func apply_build(i: int, p) -> bool:"), true)
	check("meta saves shop_rotation", mtsrc.contains("\"shop_rotation\": shop_rotation"), true)
	check("meta saves builds", mtsrc.contains("\"builds\": builds"), true)
	# #30: shop acts moved from main.gd to shop_ui.gd
	var shop_src := FileAccess.get_file_as_string("res://shop_ui.gd")
	check("shop uses buy_shop", (msrc + shop_src).contains("if Meta.buy_shop(id):"), true)
	check("shop reroll row", (msrc + shop_src).contains("if Meta.reroll_shop():"), true)
	check("main delegates shop acts", msrc.contains("shop_ui.handle_acts(acts)"), true)
	check("main loadout locks build", msrc.contains("Meta.save_build(build_index, player.loadout)"), true)
	check("main loadout loads build", msrc.contains("Meta.apply_build(build_index, player)"), true)
	check("main builds mouse index", msrc.contains("\"builds\":\n\t\t\treturn build_index"), true)
	check("hud rotation offers", hsrc.contains("Meta.rotation_offers()"), true)
	check("hud sale row check", hsrc.contains("Meta.rotation_has(id)"), true)
	check("hud sale price", hsrc.contains("Meta.sale_price(id)"), true)
	check("hud reroll row", hsrc.contains("REROLL STOCK"), true)
	check("hud build locker", hsrc.contains("BUILD LOCKER"), true)
	check("hud build slot read", hsrc.contains("Meta.build_slot(i)"), true)
	check("hud build hot rect", hsrc.contains("\"list\": \"builds\""), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
