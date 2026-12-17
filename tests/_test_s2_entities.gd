extends SceneTree
# ROADMAP §2 slice — Entities (2026-12-17):
#   #35 thruster: air-control tuning helpers, region-tinted plume setter,
#       fuel-saver mastery ranks + hover xp + scaled drain
#   #36 singularity: pull radius multiplier (pull_r), infall audio cadence,
#       stretch cue helper, source wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var main
var backups := []

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-52s got %-14.5f want %-14.5f %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
	if fw == null:
		return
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
	_snapshot_all()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	run_checks()
	main.queue_free()
	restore_all()
	quit(1 if fails > 0 else 0)

func new_player():
	return load("res://player.gd").new()

func run_checks() -> void:
	print("=== §2 entities: #35 thruster + #36 singularity ===")
	var P: GDScript = load("res://player.gd")

	# --- #35 air-control tuning helpers ------------------------------------
	check("air control mult > 1", P.AIR_CONTROL_MULT > 1.0, true)
	var p = new_player()
	check("grounded air control 1.0", p.air_control_mult(), 1.0)
	check("grounded drag", p.air_drag(), P.GROUND_DRAG)
	check("hop press", p.thrust_press(), P.TEV_HOP)
	check_near("airborne air control mult", p.air_control_mult(), P.AIR_CONTROL_MULT)
	check_near("airborne drag", p.air_drag(), P.AIR_CONTROL_DRAG)
	check("air keeps more drift speed", P.AIR_CONTROL_DRAG > P.GROUND_DRAG, true)
	# hover also counts as airborne
	for _k in 4: p.update()
	check("hover press", p.thrust_press(), P.TEV_THRUST)
	check_near("hovering air control mult", p.air_control_mult(), P.AIR_CONTROL_MULT)

	# --- #35 plume tint -----------------------------------------------------
	var q = new_player()
	check("default plume tint", q.plume_tint, Color(0.4, 0.85, 1.0))
	var tint := Color(0.95, 0.55, 0.30)
	q.set_plume_tint(tint)
	check("set_plume_tint stores colour", q.plume_tint, tint)
	# entity_visual still returns the ship colour key
	check("entity_visual has col", q.entity_visual().has("col"), true)

	# --- #35 fuel-saver mastery --------------------------------------------
	var m = new_player()
	check("fresh mastery rank 0", m.thrust_mastery_rank(), 0)
	check_near("rank 0 drain mult", m.thrust_drain_mult(), 1.0)
	check("add 0 xp -> false", m.add_thrust_mastery(0), false)
	check("add 119 xp -> no rank", m.add_thrust_mastery(119), false)
	check("add 1 xp -> rank 1", m.add_thrust_mastery(1), true)
	check("rank 1", m.thrust_mastery_rank(), 1)
	check_near("rank 1 drain mult 0.88", m.thrust_drain_mult(), 0.88)
	check("add below rank 2 -> false", m.add_thrust_mastery(100), false)
	check("cross rank 2 -> true", m.add_thrust_mastery(80), true)
	check("rank 2", m.thrust_mastery_rank(), 2)
	check_near("rank 2 drain mult 0.76", m.thrust_drain_mult(), 0.76)
	check("rank caps at 2", m.add_thrust_mastery(9999), false)
	check("rank stays 2", m.thrust_mastery_rank(), 2)
	# hover awards xp and scaled drain applies on the fixed step
	var h = new_player()
	h.thrust_press()
	for _k in 4: h.update()
	check("h enters hover", h.thrust_press(), P.TEV_THRUST)
	var xp0: int = h.thrust_mastery_xp
	for _k in P.THRUST_XP_EVERY_FRAMES:
		h.update()
	check("hover earns mastery xp", h.thrust_mastery_xp > xp0, true)
	check("hover xp +1 per cadence", h.thrust_mastery_xp - xp0, 1)
	# rank 1 drain measured over one fixed step while hovering
	var d = new_player()
	d.thrust_press()
	for _k in 4: d.update()
	d.thrust_press()           # ignite hover
	d.thrust_mastery_xp = 120  # force rank 1
	check("d rank 1", d.thrust_mastery_rank(), 1)
	d._thrust_xp_tick = 0
	var g0: float = d.thrust_gauge
	d.update()
	check_near("rank 1 drains 0.88x", g0 - d.thrust_gauge, P.THRUST_DRAIN * 0.88 / 60.0)

	# --- #36 blackhole pull radius + infall/stretch helpers ----------------
	var BH: GDScript = load("res://blackhole.gd")
	var bh = BH.new()
	check("PULL_R unchanged", BH.PULL_R, 300.0)
	check_near("default pull_r = PULL_R", bh.pull_r(), 300.0)
	bh.pull_scale = 1.5
	check_near("pull_r scales x1.5", bh.pull_r(), 450.0)
	bh.pull_scale = 3.0
	check_near("pull_r scales x3", bh.pull_r(), 900.0)
	bh.pull_scale = 99.0
	check_near("pull_r clamps x3", bh.pull_r(), 900.0)
	check_near("stretch at centre ~1", bh.stretch_amount(0.001), 1.0, 0.001)
	check_near("stretch at half range", bh.stretch_amount(BH.STRETCH_R * 0.5), 0.5)
	check("stretch at rim range 0", bh.stretch_amount(BH.STRETCH_R), 0.0)
	check("stretch far away 0", bh.stretch_amount(BH.STRETCH_R + 50.0), 0.0)
	check("infall tick 0 false", bh.should_play_infall(0), false)
	check("infall tick 1 false (unfold separate)", bh.should_play_infall(1), false)
	check("infall tick 42 true", bh.should_play_infall(BH.INFALL_SFX_EVERY), true)
	check("infall tick 43 false", bh.should_play_infall(BH.INFALL_SFX_EVERY + 1), false)
	check("infall tick 84 true", bh.should_play_infall(BH.INFALL_SFX_EVERY * 2), true)
	bh.queue_free()

	# #36 pull_r drives the drag check: a bullet inside 450 survives at x1.5,
	# then is erased once the hole is back at x1.0
	main.state = "game"
	var bh2 = BH.new()
	bh2.game = main
	main.add_world(bh2)
	bh2.position = Vector2(500.0, 300.0)
	main.blackholes.append(bh2)
	bh2.set_physics_process(false)
	bh2.pull_scale = 1.5
	var eb_in = load("res://enemy_bullet.gd").new()
	eb_in.game = main
	main.add_world(eb_in)
	eb_in.position = Vector2(900.0, 300.0)   # d = 400 < 450
	main.enemy_bullets.append(eb_in)
	bh2._physics_process(1.0 / 60.0)
	check("pulled radius x1.5 vaporises d=400", main.enemy_bullets.has(eb_in), false)
	var eb_out = load("res://enemy_bullet.gd").new()
	eb_out.game = main
	main.add_world(eb_out)
	eb_out.position = Vector2(900.0, 300.0)  # d = 400 > 300
	bh2.pull_scale = 1.0
	main.enemy_bullets.append(eb_out)
	bh2._physics_process(1.0 / 60.0)
	check("base radius leaves d=400 alone", main.enemy_bullets.has(eb_out), true)
	main.blackholes.erase(bh2)
	bh2.queue_free()
	eb_out.queue_free()
	main.enemy_bullets.erase(eb_out)
	main.state = "menu"

	# --- source wiring ------------------------------------------------------
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	check("player wires air_control_mult", psrc.contains("* air_control_mult()"), true)
	check("player wires air_drag", psrc.contains("vel *= air_drag()"), true)
	check("player wires thrust_drain_mult", psrc.contains("THRUST_DRAIN * thrust_drain_mult() * hull_thrust_drain_mult() / 60.0"), true)
	check("player draws plume_tint", psrc.contains("var engc := plume_tint.lerp(col, 0.35)"), true)
	check("player has sync_plume_tint", psrc.contains("func sync_plume_tint() -> void:"), true)
	var bsrc := FileAccess.get_file_as_string("res://blackhole.gd")
	check("blackhole reads hole_pull_mult", bsrc.contains("meta.get(\"hole_pull_mult\")"), true)
	check("blackhole plays hole_infall", bsrc.contains("game.play_sound(\"hole_infall\")"), true)
	check("blackhole physics uses pull_r", bsrc.contains("var pr := pull_r()"), true)
	check("blackhole draw uses stretch_amount", bsrc.contains("stretch_amount(d)"), true)

	print("§2 ENTITIES FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
