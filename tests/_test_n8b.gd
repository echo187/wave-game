extends SceneTree
# N8b verification: per-boss sacred-geometry sigil cores.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --path . -s tests/_test_n8b.gd
#
#   1. table: all 8 boss weapons carry a "core" spec; every type is known
#   2. builders: each of the 8 cores builds non-empty, finite geometry with
#      the exact expected vertex/face counts; the 8 are pairwise distinct;
#      the golden spiral stays inside the ring envelope; unknown type falls
#      back to the classic six-petal flower
#   3. integration: _build_sigils swaps the flower slot for the core mesh
#      (vertex counts match _core_data), keeps rings + weapon hue intact;
#      unknown wid keeps the flower fallback
#   4. regression: the S10 fuel glyph is untouched (flower-based per weapon)
#
# Cleanup follows the PROVEN _test_s10.gd pattern (frame-driven + timer exit).

var fails := 0
var f := 0
var main
var w3d

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-56s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-56s %s" % [label, "OK" if cond else "**FAIL**"])

func w3d_ref():
	if w3d == null and main != null:
		w3d = main.world3d
	return w3d

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _cleanup() -> void:
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	f += 1
	if f == 4:
		_phase1_table()
	elif f == 8:
		_phase2_builders()
	elif f == 12:
		_phase3_rigs()
	elif f == 16:
		_phase4_fuel()
		_cleanup()
	elif f >= 400:
		fails += 1
		print("TIMEOUT")
		_cleanup()

var octa_v := 0
var torus_v := 0

func _phase1_table() -> void:
	var w = w3d_ref()
	var ids: Array = Game.BOSS_WEAPONS.keys()
	check("motif ids == boss weapons", ids.size(), 8)
	var all_have := true
	var known := ["golden_spiral", "metatron", "hexagram", "pentagram",
			"cube_cage", "triquetra", "constellation", "hex_frame"]
	var types: Array = []
	for wid in ids:
		var motif: Dictionary = w.SIGIL_MOTIFS.get(String(wid), {})
		if not motif.has("core"):
			all_have = false
			continue
		var t := str((motif["core"] as Dictionary).get("type", ""))
		types.append(t)
		if not known.has(t):
			all_have = false
	check_true("all 8 wids carry a known core type", all_have)
	# each boss -> a DISTINCT motif (the whole point of N8b)
	var uniq := {}
	for t in types:
		uniq[t] = true
	check("distinct core types", uniq.size(), 8)
	# reference solid counts for the builder pins
	# runtime load, NOT a static Fx3d. ref: a global-class ref makes the -s
	# analyzer compile fx3d.gd -> background.gd -> player.gd before autoloads
	# register, spamming "Identifier not found: Controls" at startup.
	var Fx3dScr: GDScript = load("res://fx3d.gd")
	var octa: Dictionary = Fx3dScr.solid_data("octa")
	octa_v = (octa["verts"] as Array).size()
	torus_v = (w._torus_data(0.27, 0.016, 24, 6)["verts"] as Array).size()
	check("torus 24x6 verts", torus_v, 144)

func _core_counts(d: Dictionary) -> Array:
	return [(d["verts"] as Array).size(), (d["faces"] as Array).size()]

func _phase2_builders() -> void:
	var w = w3d_ref()
	var specs := {
			"golden_spiral": {}, "metatron": {}, "hexagram": {}, "pentagram": {},
			"cube_cage": {}, "triquetra": {}, "constellation": {}, "hex_frame": {}}
	var built := {}
	var finite := true
	for t in specs:
		var d: Dictionary = w._core_data({"type": String(t)})
		var c := _core_counts(d)
		if int(c[0]) <= 0 or int(c[1]) <= 0:
			finite = false
		built[String(t)] = c
		for v in d["verts"]:
			var vv: Vector3 = v
			if not is_finite(vv.x) or not is_finite(vv.y) or not is_finite(vv.z):
				finite = false
				break
	check_true("all 8 cores build non-empty finite geometry", finite)
	# exact counts (rod = 8 verts, bead = octa, circle = 24x6 torus)
	check("spiral verts 36 beads", built["golden_spiral"][0], 36 * octa_v)
	check("metatron verts 13 tori", built["metatron"][0], 13 * torus_v)
	check("hexagram verts", built["hexagram"][0], 2 * (3 * 8 + 3 * octa_v))
	check("pentagram verts", built["pentagram"][0], 5 * 8 + 5 * octa_v)
	check("cube cage verts 24 rods", built["cube_cage"][0], 24 * 8)
	check("triquetra verts", built["triquetra"][0], 3 * torus_v + octa_v)
	check("dipper verts 7 rods + 7 stars", built["constellation"][0], 7 * 8 + 7 * octa_v)
	check("hex frame verts", built["hex_frame"][0], 6 * 8 + octa_v)
	# pairwise distinct silhouettes (verts AND faces)
	var sigs := {}
	var dup := false
	for t in built:
		var key := str(built[t])
		if sigs.has(key):
			dup = true
		sigs[key] = true
	check_true("all 8 (verts,faces) distinct", not dup)
	# golden spiral stays inside the ring envelope (twin_fang ring1 = 1.18)
	var sd: Dictionary = w._core_data({"type": "golden_spiral"})
	var rmax := 0.0
	for v in sd["verts"]:
		var vv: Vector3 = v
		rmax = maxf(rmax, Vector2(vv.x, vv.y).length())
	check_true("spiral extent < 0.95 (got %.3f)" % rmax, rmax < 0.95)
	# fallback contract: unknown / empty spec == classic six-petal flower
	var fl: Dictionary = w._flower_data(0.8, 0.016, 6)
	check("bogus type -> flower", _core_counts(w._core_data({"type": "bogus"}))[0],
			(fl["verts"] as Array).size())
	check("empty spec -> flower", _core_counts(w._core_data({}))[0],
			(fl["verts"] as Array).size())

func _flower_verts(mi: MeshInstance3D) -> int:
	return mi.mesh.surface_get_array_len(0)

# _raw_faceted_mesh is UNINDEXED: every triangle pushes its own 3 verts,
# so the mesh vertex array is faces.size() * 3 long.
func _mesh_len(data: Dictionary) -> int:
	return (data["faces"] as Array).size() * 3

func _phase3_rigs() -> void:
	var w = w3d_ref()
	var ids: Array = Game.BOSS_WEAPONS.keys()
	var ok := true
	var wcol_ok := true
	for wid in ids:
		var mi := MeshInstance3D.new()
		var s: Dictionary = w._build_sigils(mi, String(wid))
		var rig: Node3D = s["rig"]
		var fl: MeshInstance3D = s["flower"]
		var want: int = _mesh_len(w._core_data(w.SIGIL_MOTIFS[String(wid)]["core"]))
		if _flower_verts(fl) != want:
			ok = false
		if rig.get_child_count() != (s["rings"] as Array).size() + 1:
			ok = false
		var wc: Color = s["wcol"]
		if wc != Game.BOSS_WEAPONS[String(wid)]["color"]:
			wcol_ok = false
		mi.free()
	check_true("every rig's flower slot == its core mesh", ok)
	check_true("weapon hue still rides the core slot", wcol_ok)
	# unknown wid keeps the classic rosette fallback
	var mi2 := MeshInstance3D.new()
	var s2: Dictionary = w._build_sigils(mi2, "no_such_wid")
	var fl2: MeshInstance3D = s2["flower"]
	var fv: int = _mesh_len(w._flower_data(0.8, 0.016, 6))
	check("unknown wid -> flower fallback", _flower_verts(fl2), fv)
	mi2.free()

func _phase4_fuel() -> void:
	# S10 fuel glyph is intentionally flower-based (weapon icon, not boss id)
	var w = w3d_ref()
	var ok := true
	var counts := {}
	for wid in Game.BOSS_WEAPONS.keys():
		var mm: ArrayMesh = w._fuel_sigil_mesh(String(wid))
		if mm == null or mm.get_surface_count() < 1:
			ok = false
			continue
		counts[String(wid)] = mm.surface_get_array_len(0)
	check_true("fuel glyphs still build for all 8 wids", ok)
	check_true("nova(7p) != hydra(5p) fuel verts",
			int(counts.get("nova_burst", -1)) != int(counts.get("hydra_volley", -2)))
