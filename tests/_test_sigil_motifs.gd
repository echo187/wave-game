extends SceneTree
# S9 verification: sigil weapon-tells + wave-clear sigil ceremony.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --path . -s tests/_test_sigil_motifs.gd
#
#   1. SIGIL_MOTIFS covers exactly the 8 BOSS_WEAPONS ids (both directions)
#   2. _flower_data petals generalisation: vertex count == (petals+2) tori,
#      and petals=6 reproduces the legacy 7+1 rosette
#   3. every boss script exposes boss_visual().wid == weapon_id, and each
#      motif builds: ring count matches the table, wcol == weapon hue, and
#      _update_sigils runs clean on a live boss instance (all 8 motifs)
#   4. sigil_bloom: ceremony spawns, concurrent cap holds, entries retire
#      after CER_DUR
#
# Cleanup follows the PROVEN _test_r8_bosses.gd pattern (timer-armed exit,
# never free the tree from process_frame).

var fails := 0
var f := 0
var main
var phase := 0
var w3d
var timer_id: SceneTreeTimer
var wait_frames := 0
var cleanup_armed := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-8s want %-8s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _cleanup() -> void:
	if process_frame.is_connected(_on_frame):
		process_frame.disconnect(_on_frame)
	quit(0 if fails == 0 else 1)

func _on_frame() -> void:
	if phase == 30:
		if not cleanup_armed:
			cleanup_armed = true
			print("ALL OK" if fails == 0 else "FAILS: %d" % fails)
			timer_id = create_timer(0.05, false)
			timer_id.timeout.connect(_cleanup)
		return
	f += 1
	if f > 6000:
		print("TIMEOUT in phase ", phase); quit(2); return
	match phase:
		0:
			main.start_game()
			main.state = "game"
			main.music_on = false
			main.set_process(false)
			w3d = main.world3d
			check("world3d exists", w3d != null, true)
			phase = 1
		1:
			_table_checks()
			phase = 2
		2:
			_flower_checks()
			phase = 3
		3:
			_motif_build_checks()
			phase = 4
		4:
			_ceremony_checks()
			phase = 5
			# headless frames run FASTER than 60 Hz, so a frame count would
			# under-count wall-clock CER_DUR — wait on a real timer instead.
			wait_frames = -1
			timer_id = create_timer(w3d.CER_DUR + 0.4, false)
			timer_id.timeout.connect(_on_retire_check)
		5:
			pass  # _on_retire_check moves us to 30

func _on_retire_check() -> void:
	check("ceremonies retired", w3d._ceremonies.size(), 0)
	phase = 30

func _table_checks() -> void:
	var wids: Array = Game.BOSS_WEAPONS.keys()
	check("weapon count", wids.size(), 8)
	check("motif count", w3d.SIGIL_MOTIFS.size(), 8)
	for wid in wids:
		check("motif for %s" % wid, w3d.SIGIL_MOTIFS.has(wid), true)
	for mid in w3d.SIGIL_MOTIFS.keys():
		check("weapon for motif %s" % mid, Game.BOSS_WEAPONS.has(mid), true)

func _flower_checks() -> void:
	# vertex count = (petals+1) petal tori + centre + rim = (petals+2) tori
	var t32: int = w3d._torus_data(0.4, 0.016, 32, 6)["verts"].size()
	var t64: int = w3d._torus_data(0.8, 0.016, 64, 6)["verts"].size()
	for p in [5, 6, 7]:
		var fd: Dictionary = w3d._flower_data(0.8, 0.016, p)
		check("flower(%d) verts" % p, fd["verts"].size(), t32 * (p + 1) + t64)
	# legacy regression: petals=6 == the old 7-circle (centre + 6 petals) + rim rosette
	check("flower default petals", w3d._flower_data(0.8, 0.016)["verts"].size(), t32 * 7 + t64)
	# spiral + stretched-bead builders produce geometry
	var sp: Dictionary = w3d._spiral_beads_data(1.0, 1.3, 0.3, 22, 0.05)
	check("spiral has verts", sp["verts"].size() > 0, true)
	var br: Dictionary = w3d._beaded_ring_data(1.2, 0.012, 8, 0.05, 2.4)
	check("stretched ring has verts", br["verts"].size() > 0, true)

func _motif_build_checks() -> void:
	var paths := ["res://boss.gd", "res://boss_aegis.gd", "res://boss_merkaba.gd",
			"res://boss_hydra.gd", "res://boss_titan.gd", "res://boss_prism.gd",
			"res://boss_choir.gd", "res://boss_monolith.gd"]
	for path in paths:
		var b = load(path).new()
		b.game = main
		b.setup(5)
		var wid: String = b.weapon_id
		check("%s wid channel" % wid, b.boss_visual().get("wid", ""), wid)
		var motif: Dictionary = w3d.SIGIL_MOTIFS.get(wid, {})
		check("%s has motif" % wid, motif.is_empty(), false)
		var mi := MeshInstance3D.new()
		var s: Dictionary = w3d._build_sigils(mi, wid)
		var want_rings := 1
		if motif.has("rings"):
			want_rings = motif["rings"].size()
		check("%s ring count" % wid, s["rings"].size(), want_rings)
		check("%s wcol == hue" % wid, s["wcol"], Color(Game.BOSS_WEAPONS[wid]["color"]))
		check("%s flower built" % wid, s["flower"].mesh != null, true)
		# drive two frames of the per-frame update on a live boss node
		main.add_child(b)
		w3d._update_sigils(b, s)
		w3d._update_sigils(b, s)
		b.queue_free()
		mi.free()
	# fallback rig for an unknown id still builds (two rings)
	var mi2 := MeshInstance3D.new()
	var s2: Dictionary = w3d._build_sigils(mi2, "no_such_weapon")
	check("fallback rings", s2["rings"].size(), 2)
	mi2.free()

func _ceremony_checks() -> void:
	w3d.sigil_bloom(Game.CENTER, Color.RED, "nova_burst")
	check("bloom spawns", w3d._ceremonies.size(), 1)
	for _i in 4:
		w3d.sigil_bloom(Game.CENTER, Color.BLUE, "null_void")
	check("bloom cap holds", w3d._ceremonies.size(), int(w3d.CER_MAX))
