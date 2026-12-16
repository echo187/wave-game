extends SceneTree
# THRUSTER HOVER + SLAM (2026-12-14 part 2):
#  - pure logic on a detached Player: hop -> quick double-tap = slam, tap
#    after the window = hover, press while hovering = slam, gauge drain /
#    fuel-out cut / regen / min-gauge gate, slam landing flag, airborne()
#    gating through every airborne phase, entity_visual lift
#  - main/controls/hud source wiring regression

var fails := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-46s got %-9.4f want %-9.4f %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func new_player():
	var PlayerScr: GDScript = load("res://player.gd")
	return PlayerScr.new()

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	run_checks()
	main.queue_free()
	quit(1 if fails > 0 else 0)

func run_checks() -> void:
	var P: GDScript = load("res://player.gd")
	# --- ground hop still works, cooldown respected ---
	var p = new_player()
	check("ground press -> HOP", p.thrust_press(), P.TEV_HOP)
	check("airborne after hop", p.airborne(), true)
	for _k in 30: p.update()           # ride the arc to touchdown (0.5 s)
	# #6: the first frames after touchdown are the coyote window - ride it out
	for _k in P.COYOTE_FRAMES: p.update()
	check("press on cooldown -> NONE", p.thrust_press(), P.TEV_NONE)
	check("cooldown press stayed grounded", p.air_h, 0.0)
	# --- the chain: tap 2 ALWAYS hovers (even instantly), tap 3 slams ---
	var q = new_player()
	check("q hop", q.thrust_press(), P.TEV_HOP)
	for _k in 2: q.update()
	check("2nd tap -> THRUST (any timing)", q.thrust_press(), P.TEV_THRUST)
	for _k in 10: q.update()
	check("3rd tap -> SLAM", q.thrust_press(), P.TEV_SLAM)
	check("slam falling", q.slam_falling, true)
	check("not thrusting on slam", q.thrusting, false)
	var frames := 0
	while q.air_h > 0.0 and frames < 60:
		q.update(); frames += 1
	check("slam lands within 60 frames", q.slam_landed, true)
	check_near("slam lands at deck", q.air_h, 0.0)
	check("slam sets cooldown", q.air_cd > 0.0, true)
	# --- hover sustains on the gauge ---
	var r = new_player()
	r.thrust_press()
	for _k in 20: r.update()
	check("mid-hop tap -> THRUST", r.thrust_press(), P.TEV_THRUST)
	check("thrusting", r.thrusting, true)
	check("airborne while hovering", r.airborne(), true)
	var g0: float = r.thrust_gauge
	for _k in 30: r.update()
	check_near("gauge drains ~55/s", g0 - r.thrust_gauge, 30.0 * P.THRUST_DRAIN / 60.0, 0.01)
	check("hover height climbing", r.air_h > 60.0, true)
	check("visual lift rides air_h", r.entity_visual().get("off", Vector3.ZERO).y > 60.0, true)
	# --- fuel dry: cut + gentle descent + normal landing ---
	var guard := 0
	while r.thrusting and guard < 200:
		r.update(); guard += 1
	check("fuel out -> cut", r.cutting, true)
	check("cut is not a slam", r.slam_falling, false)
	guard = 0
	while r.air_h > 0.0 and guard < 120:
		r.update(); guard += 1
	check("cut lands softly", r.air_landed, true)
	# --- press while cutting down (fuel dry) also slams ---
	var s = new_player()
	s.thrust_press()
	s.update()
	s.thrust_press()                   # hover on
	s.thrust_gauge = 0.5               # force fuel-out next frame
	for _k in 2: s.update()
	check("cutting after fuel-out", s.cutting, true)
	check("press mid-cut -> SLAM", s.thrust_press(), P.TEV_SLAM)
	check("hover killed by slam", s.thrusting, false)
	check("dive active", s.slam_falling, true)
	# --- gauge regen while grounded, min-gauge gate ---
	var t = new_player()
	t.thrust_gauge = 0.0
	for _k in 60: t.update()
	check_near("regen ~30/s grounded", t.thrust_gauge, 30.0, 0.01)
	var u = new_player()
	u.thrust_gauge = P.THRUST_MIN - 1.0
	u.thrust_press()
	for _k in 20: u.update()
	check("low gauge refuses thrust", u.thrust_press(), P.TEV_NONE)
	check("still hopping, not thrusting", u.thrusting, false)
	# --- slam only off the deck ---
	var v = new_player()
	check("ground slam refused", v.try_slam(), false)
	check("static arc unchanged", P.jump_height(P.AIR_TIME / 2.0), P.HOP_PX)
	# --- source wiring regression ---
	var main_src := FileAccess.get_file_as_string("res://main.gd")
	check("main routes thrust_press", main_src.contains("player.thrust_press()"), true)
	check("main handles slam landing", main_src.contains("player.slam_landed"), true)
	check("main has slam impact", main_src.contains("func _slam_impact"), true)
	check("main hover exhaust", main_src.contains("player.thrusting and randf()"), true)
	var hud_src := FileAccess.get_file_as_string("res://hud.gd")
	check("hud draws THRUSTER gauge", hud_src.contains("\"THRUSTER\""), true)
	var ctl_src := FileAccess.get_file_as_string("res://controls.gd")
	check("controls page mentions SLAM", ctl_src.contains("SLAM"), true)
	# --- slam breach + grace (2026-12-14 part 4) ---
	var Wall: GDScript = load("res://wave_wall.gd")
	var w = Wall.new()
	w.x = 500.0
	w.cells = []
	for _k in 27:  # 1080px / CELL_H 40
		w.cells.append(true)
	# impact at the seam, mid-arena: every cell centre within SLAM_R comes down
	var breached: int = w.slam_breach(500.0, 540.0, P.SLAM_R)
	check_near("breach shatters cell band", float(breached), 7.0, 0.0)
	var still_solid := 0
	for c in w.cells:
		if c: still_solid += 1
	check("cells outside radius survive", still_solid, 20)
	check("breach flash armed", w.hit_flash > 0.0, true)
	# seam far away in x -> nothing falls (main gates on absf(e.x - pos.x))
	var w2 = Wall.new()
	w2.x = 500.0
	w2.cells = [true, true, true]
	check("far seam breaches nothing", w2.slam_breach(50.0, 540.0, P.SLAM_R), 0)
	# slam start buys the 0.2 s dive grace
	var g = new_player()
	check("no grace before slam", g.invuln, 0)
	g.thrust_press(); g.update(); g.thrust_press(); g.update()
	g.thrust_press()                   # hover -> slam
	check("slam buys invuln grace", g.invuln, 12)
	var m_src := FileAccess.get_file_as_string("res://main.gd")
	check("impact re-arms grace", m_src.contains("player.invuln = maxi(player.invuln, 12)"), true)
	check("impact plays hit crack", m_src.contains("play_sound(\"hit\")"), true)
	check("impact breaches walls", m_src.contains("slam_breach(pos.x, pos.y, player.SLAM_R)"), true)
	print(if_string(fails == 0, "thruster hover + slam OK", "FAILURES: %d" % fails))

func if_string(c: bool, a: String, b: String) -> String:
	return a if c else b
