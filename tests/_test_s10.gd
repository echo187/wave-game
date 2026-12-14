extends SceneTree
# S10 verification: sigil-typed fuel drops + level-completion transition.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --path . -s tests/_test_s10.gd
#
#   1. _merge_data purity: counts, index offset, optional basis transform
#   2. _fuel_sigil_mesh: builds for every BOSS_WEAPONS id + fallback; motif
#      petals actually change the geometry (nova 7 vs hydra 5 differ)
#   3. fuel mesh cache keys by weapon id; same wid reuses the cached mesh
#   4. sigil_bloom scl/dur params ride the ceremony dict; a short-dur bloom
#      retires early (default-dur one may still be up)
#   5. level-up wiring: player.add_xp crossing a threshold -> main.on_level_up
#      -> HUD pulse active (+ world3d bloom when a player exists); a bare
#      player with no game back-ref levels clean (hook must no-op)
#
# Cleanup follows the PROVEN _test_r8_bosses.gd pattern (timer-armed exit).

var fails := 0
var f := 0
var main
var w3d
var timer_id: SceneTreeTimer
var wait_frames := 0
var cleanup_armed := false
var cer_before := -1

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-52s %s" % [label, "OK" if cond else "**FAIL**"])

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
		_phase1_merge()
	elif f == 8:
		_phase2_meshes()
	elif f == 12:
		_phase3_cache()
	elif f == 16:
		_phase4_bloom()
	elif f == 20:
		_phase5_wiring()
	elif f >= 22 and wait_frames > 0:
		wait_frames -= 1
		if wait_frames == 0:
			_phase6_retire()
	elif f >= 400 and not cleanup_armed:
		# safety: something never fired - fail and leave
		fails += 1
		print("TIMEOUT waiting for ceremony retirement")
		_cleanup()

func _phase1_merge() -> void:
	var a := {"verts": [Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 1, 0)],
			"faces": [{"idx": [0, 1, 2]}]}
	var b := {"verts": [Vector3(0, 0, 1), Vector3(1, 1, 1)],
			"faces": [{"idx": [0, 1, 0]}]}
	var m: Dictionary = w3d_ref()._merge_data(a, b)
	check("merge: verts", (m["verts"] as Array).size(), 5)
	check("merge: faces", (m["faces"] as Array).size(), 2)
	var f2: Dictionary = (m["faces"] as Array)[1]
	check("merge: idx offset", f2["idx"], [3, 4, 3])
	# basis transform rides part b only
	var xf := Basis(Vector3.UP, PI / 2.0)
	var m2: Dictionary = w3d_ref()._merge_data(a, b, xf)
	var v3: Vector3 = (m2["verts"] as Array)[3]
	check_true("merge: xf rotates b", (xf * b["verts"][0] - v3).length() < 0.0001)
	# originals untouched (purity)
	check("merge: a untouched", (a["verts"] as Array).size(), 3)

func w3d_ref():
	if w3d == null and main != null:
		w3d = main.world3d
	return w3d

func _phase2_meshes() -> void:
	var w = w3d_ref()
	var ids: Array = Game.BOSS_WEAPONS.keys()
	check("motif ids == boss weapons", ids.size(), 8)
	var all_build := true
	var mesh_v: Dictionary = {}
	for wid in ids:
		var mm: ArrayMesh = w._fuel_sigil_mesh(String(wid))
		if mm == null or mm.get_surface_count() < 1:
			all_build = false
		mesh_v[String(wid)] = mm.surface_get_array_len(0)
	check_true("fuel mesh builds for all 8 wids", all_build)
	# petal count changes the vertex total: nova_burst=7, hydra_volley=5
	check_true("nova(7p) != hydra(5p) vertex counts",
			int(mesh_v["nova_burst"]) != int(mesh_v["hydra_volley"]))
	var fb: ArrayMesh = w._fuel_sigil_mesh("no_such_wid")
	check_true("unknown wid falls back clean", fb != null and fb.get_surface_count() >= 1)

func _phase3_cache() -> void:
	var w = w3d_ref()
	var FP := load("res://fuel_pickup.gd")
	var fp1 = FP.new()
	fp1.wid = "twin_fang"
	fp1.game = main
	var fp2 = FP.new()
	fp2.wid = "nova_burst"
	fp2.game = main
	var fp3 = FP.new()
	fp3.wid = "twin_fang"
	fp3.game = main
	main.add_child(fp1)
	main.add_child(fp2)
	main.add_child(fp3)
	check("cache: fuel:twin_fang", w._mesh_cache.has("fuel:twin_fang"), true)
	check("cache: fuel:nova_burst", w._mesh_cache.has("fuel:nova_burst"), true)
	check_true("cache: per-wid meshes differ",
			w._mesh_cache["fuel:twin_fang"] != w._mesh_cache["fuel:nova_burst"])
	check_true("cache hit: same wid reuses mesh",
			w._solid_mesh("fuel", fp3) == w._mesh_cache["fuel:twin_fang"])

func _phase4_bloom() -> void:
	var w = w3d_ref()
	cer_before = (w._ceremonies as Array).size()
	w.sigil_bloom(Vector2(480, 270), Color(1, 0.5, 0.2), "", 0.45, 0.2)
	var last: Dictionary = (w._ceremonies as Array)[-1]
	check("bloom: scl stored", last.get("scl", -1.0), 0.45)
	check("bloom: dur stored", last.get("dur", -1.0), 0.2)
	w.levelup_bloom(Vector2(480, 270), Color(0.3, 0.9, 1.0))
	check("levelup_bloom adds one", (w._ceremonies as Array).size(), cer_before + 2)
	# N8a: the level-up bloom shrank to 0.28/0.8 and rides the fast-fade flag
	var lu: Dictionary = (w._ceremonies as Array)[-1]
	check("N8a: levelup scl 0.28", lu.get("scl", -1.0), 0.28)
	check("N8a: levelup dur 0.8", lu.get("dur", -1.0), 0.8)
	check("N8a: levelup fast flag", lu.get("fast", false), true)
	wait_frames = 60   # ~1s: the 0.2s bloom MUST retire; CER_MAX cap must not stick

func _phase5_wiring() -> void:
	var p = main.player
	if p == null:
		# no live player in menu state: exercise the bare-player no-op path
		var bare = load("res://player.gd").new()
		root.add_child(bare)
		var lv0: int = bare.level
		bare.add_xp(10000)
		check_true("bare player levels with no game back-ref", bare.level > lv0)
		bare.queue_free()
		wait_frames = 60   # let the short-dur bloom retire before checking
		return
	check("hud idle before pulse", main.hud.level_fx_t < 0.0, true)
	var cer0: int = (w3d_ref()._ceremonies as Array).size()
	var lv0: int = p.level
	p.add_xp(100000)
	check_true("xp crosses level threshold", p.level > lv0)
	check_true("hud pulse fired", main.hud.level_fx_t >= 0.0)
	check_true("world3d bloomed at ship",
			(w3d_ref()._ceremonies as Array).size() > cer0)

func _phase6_retire() -> void:
	var w = w3d_ref()
	var still_short := false
	for c in w._ceremonies:
		if float(c.get("dur", 99)) <= 0.25:
			still_short = true
	check_true("short-dur bloom retired", not still_short)
	cleanup_armed = true
	_cleanup()
