extends SceneTree
# Tier 1 #7 (2026-12-16) — per-weapon muzzle FX pass:
#   - Game.MUZZLE_FX covers "blaster" + all 8 BOSS_WEAPONS, each row has a
#     color matching the weapon hue, non-negative sparks/cone/rings/flash/shake,
#     every weapon has a distinct profile; unknown id falls back to default
#   - main._muzzle_fx(id, a): spawns the profile's sparks, cone, rings at the
#     muzzle, applies flash/shake; fx_scale scales everything (charge releases)
#   - live shoot() uses the blaster profile; live fire_secondary() for every
#     boss weapon paints that weapon's own profile (sparks + rings counts and
#     ring sizes, no shared warm-bolt FX)
#   - fire_secondary_charge / fire_charge route through _muzzle_fx (wiring)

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
	print("%-52s got %-20s want %-20s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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

func _clear_particles() -> void:
	for p in main.particles:
		if is_instance_valid(p):
			p.queue_free()
	main.particles.clear()

func _clear_bullets() -> void:
	for b in main.bullets:
		if is_instance_valid(b):
			b.queue_free()
	main.bullets.clear()

func _sparks() -> Array:
	var out := []
	for p in main.particles:
		if is_instance_valid(p) and p.as_spark and not p.as_ring:
			out.append(p)
	return out

func _rings() -> Array:
	var out := []
	for p in main.particles:
		if is_instance_valid(p) and p.as_ring:
			out.append(p)
	return out

func run_checks() -> void:
	print("=== Tier 1 #7 per-weapon muzzle FX ===")
	var G = root.get_node("Game")
	# --- table shape ---------------------------------------------------------
	check("table has blaster", G.MUZZLE_FX.has("blaster"), true)
	var cover_ok := true
	for wid in G.BOSS_WEAPONS:
		if not G.MUZZLE_FX.has(wid):
			cover_ok = false
	check("table covers all 8 boss weapons", cover_ok, true)
	check("table row count 9", G.MUZZLE_FX.size(), 9)
	var shape_ok := true
	var hue_ok := true
	for id in G.MUZZLE_FX:
		var r: Dictionary = G.MUZZLE_FX[id]
		if not r.has("color") or typeof(r.get("sparks")) != TYPE_INT or typeof(r.get("cone")) != TYPE_INT:
			shape_ok = false
		if not (r.get("rings") is Array) or int(r.get("sparks", -1)) < 1 or int(r.get("cone", -1)) < 0:
			shape_ok = false
		if float(r.get("flash", -1.0)) < 0.0 or float(r.get("shake", -1.0)) < 0.0:
			shape_ok = false
		if G.BOSS_WEAPONS.has(id):
			if r["color"] != G.BOSS_WEAPONS[id]["color"]:
				hue_ok = false
	check("every row valid shape", shape_ok, true)
	check("boss rows use the weapon hue", hue_ok, true)
	var sig := {}
	var distinct_ok := true
	for id in G.MUZZLE_FX:
		var r2: Dictionary = G.MUZZLE_FX[id]
		var s: String = str(r2["color"]) + "|" + str(r2["rings"]) + "|" + str(r2["cone"])
		if sig.has(s):
			distinct_ok = false
		sig[s] = id
	check("all 9 profiles distinct", distinct_ok, true)
	check("unknown id -> default sparks 2", int(G.muzzle_fx("bogus").get("sparks", 0)), 2)
	check("unknown id -> default rings empty", G.muzzle_fx("bogus").get("rings", [1]).size(), 0)
	check("blaster profile has 2 sparks + no rings", int(G.muzzle_fx("blaster")["sparks"]) == 2 and G.muzzle_fx("blaster")["rings"].size() == 0, true)

	# --- live game -----------------------------------------------------------
	if main.state != "game":
		main.start_game()
	var mp = main.player
	mp.loadout = ["", "", ""]
	mp.weapon_level = 1
	mp.weapon_mastery = {}
	mp.damage_mult = 1.0
	mp.run_buffs = {}
	mp.burst_tap = 0
	mp.facing = 0.0

	# shoot(): blaster profile only
	_clear_particles()
	_clear_bullets()
	main.shake = 0.0
	main.shoot()
	var bs := _sparks()
	var br := _rings()
	check("shoot: 2 blaster sparks", bs.size(), 2)
	check("shoot: no rings", br.size(), 0)
	check("shoot: spark color = blaster hue", bs.size() > 0 and bs[0].col == G.MUZZLE_FX["blaster"]["color"], true)
	check("shoot: no shake from blaster", main.shake, 0.0)
	# muzzle point is 26 px ahead of the ship
	var fwd := Vector2.from_angle(0.0)
	var want_muzzle: Vector2 = mp.position + fwd * 26.0
	check("shoot: sparks at the muzzle", bs.size() > 0 and bs[0].position.distance_to(want_muzzle) < 0.01, true)

	# _muzzle_fx directly for every profile + charge scale
	var fx_counts_ok := true
	var fx_colors_ok := true
	var fx_shake_ok := true
	for id in G.MUZZLE_FX:
		var r3: Dictionary = G.MUZZLE_FX[id]
		_clear_particles()
		main.shake = 0.0
		var mz: Vector2 = main._muzzle_fx(id, 0.0)
		var want_parts: int = int(r3["sparks"]) + int(r3["cone"]) + r3["rings"].size()
		if main.particles.size() != want_parts:
			fx_counts_ok = false
		for p in main.particles:
			if p.col != r3["color"] and p.col != r3["color"].lerp(Color.WHITE, 0.35) and p.col != r3["color"].lerp(Color.WHITE, 0.25):
				fx_colors_ok = false
		if absf(main.shake - float(r3["shake"])) > 0.0001:
			fx_shake_ok = false
		if absf(mz.x - (mp.position.x + 26.0)) > 0.01 or absf(mz.y - mp.position.y) > 0.01:
			fx_counts_ok = false
	check("_muzzle_fx: exact particle counts per weapon", fx_counts_ok, true)
	check("_muzzle_fx: particles use the weapon hue", fx_colors_ok, true)
	check("_muzzle_fx: shake matches profile", fx_shake_ok, true)
	# charge scale 2.0 doubles sparks / ring sizes / shake
	_clear_particles()
	main.shake = 0.0
	main._muzzle_fx("twin_fang", 0.0, 2.0)
	check("scale 2: twin_fang sparks 8+cones 8", _sparks().size(), 16)
	var tr := _rings()
	check("scale 2: 1 ring", tr.size(), 1)
	check("scale 2: ring radius 16", tr.size() > 0 and absf(tr[0].size - 16.0) < 0.01, true)
	check("scale 2: shake 3.0", main.shake, 3.0)

	# live fire_secondary(): every boss weapon paints its own profile
	var live_ok := true
	var live_detail := ""
	for wid in G.BOSS_WEAPONS:
		mt.fuel[wid] = 5
		mp.equipped_weapon = wid
		_clear_particles()
		_clear_bullets()
		main.shake = 0.0
		main.fire_secondary()
		var pr: Dictionary = G.MUZZLE_FX[wid]
		var sp := _sparks()
		var rg := _rings()
		var want_sp: int = int(pr["sparks"]) + int(pr["cone"])
		var okw: bool = sp.size() == want_sp and rg.size() == pr["rings"].size()
		if okw:
			for i in rg.size():
				if absf(rg[i].size - float(pr["rings"][i])) > 0.01:
					okw = false
		if okw:
			for p in sp:
				if p.col != pr["color"] and p.col != pr["color"].lerp(Color.WHITE, 0.25):
					okw = false
		if okw and absf(main.shake - float(pr["shake"])) > 0.0001:
			okw = false
		if not okw:
			live_ok = false
			live_detail = "%s sp=%d/%d rg=%d/%d shake=%.1f" % [wid, sp.size(), want_sp, rg.size(), pr["rings"].size(), main.shake]
	check("fire_secondary: each boss weapon = its profile", live_ok, true)
	if not live_ok:
		print("  first mismatch: " + live_detail)
	# twin_fang keep stale bullets cleared and weapon unequip
	mp.equipped_weapon = ""
	_clear_bullets()

	# charge paths route through _muzzle_fx (source wiring)
	var src := FileAccess.get_file_as_string("res://main.gd")
	check("shoot uses blaster profile", src.contains("var muzzle: Vector2 = _muzzle_fx(Game.MASTERY_BLASTER, a)"), true)
	check("fire_secondary uses weapon profile", src.contains("# #7: the equipped weapon's own muzzle profile\n\t_muzzle_fx(wid, a)"), true)
	check("fire_secondary_charge scaled profile", src.contains("var muzzle: Vector2 = _muzzle_fx(wid, a, 1.6)"), true)
	check("fire_charge scaled blaster profile", src.contains("_muzzle_fx(Game.MASTERY_BLASTER, a, 1.8)"), true)
	check("no shared warm spark line in fire_secondary left", src.contains("spawn_sparks(muzzle, Color(1.0, 0.95, 0.6), 2)"), false)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
