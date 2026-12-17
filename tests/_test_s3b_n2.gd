extends SceneTree
# ROADMAP §3b N2 v2 checks (2026-12-17):
#   - essence-feeding trigger helpers in spawn_director.gd
#   - fallen revisit policy constant (does not convert the boss cadence slot)
#   - demoted-boss signature tell phase in boss_base.gd (pause, fraction,
#     ring radius, clean return to fight, zero-duration tell)
# No user:// saves are read or written.
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . \
#      -s tests/_test_s3b_n2.gd

var fails := 0

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_FLOAT, TYPE_INT] and typeof(want) in [TYPE_FLOAT, TYPE_INT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-52s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	var SD = load("res://spawn_director.gd")
	var sd = SD.new()

	# --- essence-feeding trigger -----------------------------------------
	check("FALLEN_FEED_NEED", sd.FALLEN_FEED_NEED, 60.0)
	check("FALLEN_REVISIT_CONVERTS_SLOT", sd.FALLEN_REVISIT_CONVERTS_SLOT, false)
	check("revisit_converts_slot false", sd.revisit_converts_slot(), false)
	var r: Dictionary = sd.feed_tick(0.0, 10.0)
	check("feed 0+10 total", r["total"], 10.0)
	check("feed 0+10 not ready", r["ready"], false)
	r = sd.feed_tick(55.0, 5.0)
	check("feed 55+5 total", r["total"], 60.0)
	check("feed 55+5 ready", r["ready"], true)
	r = sd.feed_tick(50.0, 999.0)
	check("feed clamps at need", r["total"], 60.0)
	check("feed big gain ready", r["ready"], true)
	r = sd.feed_tick(30.0, -50.0)
	check("feed negative gain ignored", r["total"], 30.0)
	check("feed negative gain not ready", r["ready"], false)
	r = sd.feed_tick(-20.0, 5.0)
	check("feed clamps low at 0", r["total"], 0.0)
	r = sd.feed_tick(0.0, 25.0, 25.0)
	check("feed custom need total", r["total"], 25.0)
	check("feed custom need ready", r["ready"], true)
	check("feed_consume resets to 0", sd.feed_consume(), 0.0)
	check("fallen_forced needs ready", sd.fallen_forced(false, [1]), false)
	check("fallen_forced needs registry", sd.fallen_forced(true, []), false)
	check("fallen_forced ready + registry", sd.fallen_forced(true, [3, 1]), true)

	# --- tell phase on the shared boss brain -----------------------------
	var BB = load("res://boss_base.gd")
	var b = BB.new()
	b.game = null
	check("fresh boss not telling", b.is_tell_phase(), false)
	check("fresh boss tell frac 0", b.tell_frac(), 0.0)
	check("fresh boss ring radius 0", b.tell_ring_radius(), 0.0)
	# set up a fight-state boss at a known spot
	b.position = Vector2(800.0, 300.0)
	b.state = "fight"
	b.attack_timer = 1
	b.begin_fallen_tell(1.2)
	check("tell sets state tell", b.state, "tell")
	check("tell is_tell_phase", b.is_tell_phase(), true)
	check("tell starts at dur", b.tell_left, 1.2)
	check("tell frac starts 1", b.tell_frac(), 1.0)
	check("tell ring starts at 24", b.tell_ring_radius(), 24.0)
	var px0: float = b.position.x
	var py0: float = b.position.y
	var fired := false
	# 1.2 s = 72 fixed steps; during the first 71 the boss must hold still
	for i in 71:
		b.update(Vector2(10.0, 10.0))
		if b.current_pattern != "" or b.state == "telegraph":
			fired = true
	check_true("tell pauses attacks", not fired)
	check("tell still active at 71 steps", b.is_tell_phase(), true)
	check("tell holds position x", b.position.x, px0)
	check("tell holds position y", b.position.y, py0)
	check("tell attack_timer held", b.attack_timer, 1)
	check_true("tell frac shrinks", b.tell_frac() > 0.0 and b.tell_frac() < 0.1)
	b.update(Vector2(10.0, 10.0))   # 72nd step closes the tell
	check("tell ends after 1.2 s", b.is_tell_phase(), false)
	check("tell ends in fight", b.state, "fight")
	check_true("attack_timer >= 1 after tell", b.attack_timer >= 1)
	check("tell_left cleared", b.tell_left, 0.0)
	check("tell_frac 0 at end", b.tell_frac(), 0.0)
	# zero-duration tell goes straight to fight
	b.state = "fight"
	b.begin_fallen_tell(0.0)
	check("zero tell -> fight", b.state, "fight")
	check("zero tell not active", b.is_tell_phase(), false)
	check_true("zero tell attack_timer >= 1", b.attack_timer >= 1)
	# enter-state spawn: tell slides the boss to its enter_stop x, then fight
	var b2 = BB.new()
	b2.game = null
	b2.position = Vector2(float(Game.WIDTH) + b2.enter_x_off, 300.0)
	b2.state = "enter"
	b2.begin_fallen_tell(1.2)
	check("enter tell state", b2.state, "tell")
	var enter_x: float = b2.position.x
	for i in int(round(1.2 * 60.0)):
		b2.update(Vector2.ZERO)
	check_true("enter tell slides boss in", b2.position.x < enter_x)
	check_true("enter tell reaches stop", b2.position.x <= float(Game.WIDTH) * b2.enter_stop + 1.0)
	check("enter tell ends fighting", b2.state, "fight")
	# default brain path (never called begin_fallen_tell) stays untouched
	var b3 = BB.new()
	b3.game = null
	b3.state = "fight"
	b3.position = Vector2(800.0, 300.0)
	b3.attack_timer = 5
	b3.update(Vector2.ZERO)
	check("normal fight decrements attack_timer", b3.attack_timer, 4)
	check("normal fight not telling", b3.is_tell_phase(), false)
	b.free()
	b2.free()
	b3.free()

	print("S3B N2 FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(0 if fails == 0 else 1)
