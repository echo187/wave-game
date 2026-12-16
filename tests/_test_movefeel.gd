extends SceneTree
# Tier 1 #6 (2026-12-16) — movement polish: input buffering + coyote time for
# the thruster chain.
#   - buffer: a press that cannot act yet (hop cooldown) is remembered for
#     BUFFER_FRAMES fixed steps and fires when the cooldown ends
#   - buffer expires if the cooldown outlasts the window; a successful press
#     never arms the buffer; take_buffered_thrust() is NONE when no buffer
#   - coyote: a SLAM pressed within COYOTE_FRAMES after touchdown still lands;
#     the window expires; it is NOT set while airborne; try_slam() is still
#     refused on the deck with no coyote
#   - main wiring: buffered re-try in step_game + shared event FX helper

var fails := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-48s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func new_player():
	return load("res://player.gd").new()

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
	print("=== Tier 1 #6 input buffering + coyote time ===")

	# --- buffer: early press fires when the hop cooldown ends ----------------
	var p = new_player()
	check("fresh player: hop", p.thrust_press(), P.TEV_HOP)
	check("successful press leaves buffer empty", p.thrust_buf, 0)
	var guard := 0
	while p.airborne() and guard < 120:
		p.update(); guard += 1
	check("landed on deck", p.air_h, 0.0)
	# ride out the coyote window, then wait until the cooldown has <= 0.10 s left
	for _k in P.COYOTE_FRAMES + 1:
		p.update()
	check("coyote expired", p.coyote_t <= 0, true)
	var waited := 0
	while p.air_cd > 0.10 and waited < 200:
		p.update(); waited += 1
	check("cooldown still running", p.air_cd > 0.0, true)
	check("press during cooldown -> NONE", p.thrust_press(), P.TEV_NONE)
	check("press stored in buffer", p.thrust_buf > 0, true)
	var fired := 0
	var steps := 0
	while steps < 30:
		p.update(); steps += 1
		var ev: int = p.take_buffered_thrust()
		if ev != P.TEV_NONE:
			fired = ev
			break
	check("buffered press fires a HOP", fired, P.TEV_HOP)
	check("buffer cleared after firing", p.thrust_buf, 0)
	check("buffered hop is airborne", p.airborne(), true)

	# --- buffer expires when the cooldown outlasts the window ----------------
	var q = new_player()
	q.thrust_press()
	for _k in 40: q.update()        # hop + coyote gone, cd still ~0.3 s
	check("q on cooldown", q.air_cd > 0.15, true)
	check("q early press -> NONE", q.thrust_press(), P.TEV_NONE)
	check("q buffer armed", q.thrust_buf, P.BUFFER_FRAMES)
	var q_ev := 0
	for _k in P.BUFFER_FRAMES + 2:
		q.update()
		q_ev = q.take_buffered_thrust()
	check("expired buffer never fires", q_ev, P.TEV_NONE)
	check("buffer fully decayed", q.thrust_buf, 0)

	# --- no buffer: take_buffered_thrust is NONE -----------------------------
	var n = new_player()
	check("no buffer -> NONE", n.take_buffered_thrust(), P.TEV_NONE)

	# --- coyote: late slam after touchdown still lands -----------------------
	var c = new_player()
	c.thrust_press()
	guard = 0
	while c.airborne() and guard < 120:
		c.update(); guard += 1
	check("touchdown arms coyote", c.coyote_t > 0, true)
	check("late press in coyote -> SLAM", c.thrust_press(), P.TEV_SLAM)
	check("coyote slam dives right away", c.slam_falling, true)
	check("coyote slam paid invuln grace", c.invuln > 0, true)
	guard = 0
	while not c.slam_landed and guard < 20:
		c.update(); guard += 1
	check("coyote slam lands", c.slam_landed, true)

	# --- coyote expires ------------------------------------------------------
	var e = new_player()
	e.thrust_press()
	guard = 0
	while e.airborne() and guard < 120:
		e.update(); guard += 1
	for _k in P.COYOTE_FRAMES:
		e.update()
	check("coyote window expired", e.coyote_t <= 0, true)
	check("late press after coyote -> NONE", e.thrust_press(), P.TEV_NONE)
	check("expired coyote press is not a slam", e.slam_falling, false)

	# --- coyote only exists on the deck --------------------------------------
	var a = new_player()
	check("ground slam still refused fresh", a.try_slam(), false)
	a.thrust_press()
	for _k in 5: a.update()
	check("no coyote while airborne", a.coyote_t, 0)

	# --- main wiring ---------------------------------------------------------
	var src := FileAccess.get_file_as_string("res://main.gd")
	check("main passes press through helper", src.contains("_apply_thruster_event(player.thrust_press())"), true)
	check("main re-tries the buffer", src.contains("player.take_buffered_thrust()"), true)
	check("main gates on thrust_buf", src.contains("elif player.thrust_buf > 0:"), true)
	check("main defines event helper", src.contains("func _apply_thruster_event"), true)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
