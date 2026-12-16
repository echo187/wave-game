extends SceneTree
# N9 (ship choice) verification:
#   1. Game hull table: hull_valid / hull_name over the three frames + junk
#   2. Meta: default frame, new_game reset, apply_to_player push
#   3. world3d: _ship_mesh hull variants build distinct meshes, unknown id
#      falls back to the sierpinski lattice; _solid_mesh cache keys by hull
#   4. run start: start_game stamps player.hull BEFORE add_world (mesh bakes
#      at registration), so the proxy mesh matches the chosen frame
#   5. persistence: ship_hull rides the save; junk / missing key (pre-N9 saves)
#      read as default (junk-tolerant restore discipline)
# Any pre-existing user:// save files are backed up and restored.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . \
#      -s tests/_test_n9.gd

var fails := 0
var f := 0
var main
var mt   # Meta autoload
var g    # Game autoload
var w3d  # world3d node
var backups := []  # [path, text] pairs

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-52s %s" % [label, "OK" if cond else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fr := FileAccess.open(path, FileAccess.WRITE)
	fr.store_string(text)
	fr.close()

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			backups.append(["user://" + fn, fr.get_as_text()])
			fr.close()
			d.remove(fn)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak"):
				d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _vcount(mesh) -> int:
	return mesh.surface_get_array_len(0) if mesh else -1

func _initialize() -> void:
	mt = root.get_node("Meta")
	g = root.get_node("Game")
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
			print("FAILS: %d" % fails)
			quit(1 if fails > 0 else 0)

func run_checks() -> void:
	w3d = main.world3d

	# --- 1. hull table ---
	check("table: 3 hulls", g.SHIP_HULLS.size(), 3)
	check("table: default", g.SHIP_HULL_DEFAULT, "sierpinski")
	check_true("hull_valid: sierpinski", g.hull_valid("sierpinski"))
	check_true("hull_valid: merkaba", g.hull_valid("merkaba"))
	check_true("hull_valid: stellated", g.hull_valid("stellated"))
	check_true("hull_valid: junk rejected", not g.hull_valid("nope"))
	check_true("hull_valid: empty rejected", not g.hull_valid(""))
	check("hull_name: stellated", g.hull_name("stellated"), "THORN")
	check("hull_name: unknown falls back", g.hull_name("junk"), "SIERPINSKI")

	# --- 2. Meta defaults + reset + apply_to_player ---
	check("meta: default hull", mt.ship_hull, "sierpinski")
	mt.ship_hull = "merkaba"
	mt.new_game()
	check("meta: new_game resets hull", mt.ship_hull, "sierpinski")

	# --- 3. world3d mesh variants ---
	var m_sierp = w3d._ship_mesh("sierpinski")
	var m_merk = w3d._ship_mesh("merkaba")
	var m_stel = w3d._ship_mesh("stellated")
	var m_junk = w3d._ship_mesh("no_such_hull")
	var n_sierp := _vcount(m_sierp)
	var n_merk := _vcount(m_merk)
	var n_stel := _vcount(m_stel)
	check_true("mesh: sierpinski builds", n_sierp > 0)
	check_true("mesh: merkaba builds", n_merk > 0)
	check_true("mesh: stellated builds", n_stel > 0)
	check_true("mesh: all distinct", n_sierp != n_merk and n_merk != n_stel and n_sierp != n_stel)
	check("mesh: unknown falls back to sierp", _vcount(m_junk), n_sierp)
	# meshes are unindexed trisoups: tetrahedra x 4 faces x 3 verts. merkaba =
	# 2 tets -> 24; sierpinski depth-2 = Fx3d.sierp_tets(2) = 16 tets -> 192.
	check("mesh: merkaba vert count", n_merk, 2 * 4 * 3)
	check("mesh: sierpinski vert count", n_sierp, 16 * 4 * 3)
	# cache keys by hull (script instances - a bare Node2D can't hold the var)
	var PS = load("res://player.gd")
	var na = PS.new()
	na.hull = "merkaba"
	var nb = PS.new()
	nb.hull = "stellated"
	var nc = PS.new()
	nc.hull = "merkaba"
	var ma = w3d._solid_mesh("ship", na)
	var mb = w3d._solid_mesh("ship", nb)
	var mc = w3d._solid_mesh("ship", nc)
	check_true("cache: same hull shares mesh", ma == mc)
	check_true("cache: hulls get own meshes", ma != mb)
	check("cache: keyed verts match builder", _vcount(ma), n_merk)
	na.free(); nb.free(); nc.free()

	# --- 4. run start stamps the hull before registration ---
	main.start_game()
	check("run start: player.hull default", main.player.hull, "sierpinski")
	mt.ship_hull = "stellated"
	mt.apply_to_player(main.player)
	check("apply_to_player: pushes hull", main.player.hull, "stellated")
	mt.ship_hull = "merkaba"
	main.start_game()
	check("run start: stamped from Meta", main.player.hull, "merkaba")
	var pmesh = w3d._ents.get(main.player)
	check_true("run start: proxy registered", pmesh != null)
	if pmesh != null:
		check("run start: proxy mesh is the hull", _vcount(pmesh.mesh), n_merk)

	# --- 5. persistence ---
	mt.save_slot(1, main)
	var p1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save_1.save"))
	check("save: ship_hull rides the save", p1.get("ship_hull", ""), "merkaba")
	mt.ship_hull = "sierpinski"
	var ok: bool = mt.load_slot(1, main)
	check("load: slot loads", ok, true)
	check("load: hull restored", mt.ship_hull, "merkaba")
	check("load: fresh player wears it", main.player.hull, "merkaba")
	# junk value -> default
	_write("user://save_2.save", JSON.stringify({"ver": mt.SAVE_VER, "essence": 5, "ship_hull": 42}))
	ok = mt.load_slot(2, main)
	check("junk: non-string hull loads clean", ok, true)
	check("junk: falls back to default", mt.ship_hull, "sierpinski")
	# missing key (pre-N9 save) -> default
	_write("user://save_3.save", JSON.stringify({"ver": 0, "essence": 9, "level": 3, "score": 10}))
	ok = mt.load_slot(3, main)
	check("pre-N9: legacy save loads", ok, true)
	check("pre-N9: hull reads as default", mt.ship_hull, "sierpinski")
	mt.delete_slot(2)
	mt.delete_slot(3)
