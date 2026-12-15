extends SceneTree
# B11 (v7 T14) part 2: SHIELD SLAM.
#   gating (full AEGIS + stamina price), the release-edge trigger,
#   stamina deduction, the 10-bolt ring, and a real kill through the
#   normal bullet path. Timing notes inherited from _test_shield.gd:
#   process_frame runs BEFORE Controls re-snapshots the mouse, so an
#   injected press/release is first POLLED 1-2 frames later - every
#   window below is sized for that.

var fails := 0
var f := 0
var main
var p
var _slam_done := false
var _kill_done := false

func check(label: String, got, want) -> void:
	var ok: bool
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func mouse(btn: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = down
	Input.parse_input_event(ev)

func _on_frame() -> void:
	f += 1
	if p != null:
		p.facing = 0.0
		p.mouse_aim = false
		main.mouse_aim = false
		# FLAKE FIX (instrumented, true cause): the slam DOES fire on the release
		# edge — but stamina regen (+0.6/f once idle >= 30) lifts the spent bar
		# back over the `<= max-35` detector before the next frame samples it,
		# so the check passed or missed on tick-order luck. Pin the regen
		# idle-counter every frame: regen stays off, the slam's 35 is exact.
		p.stamina_idle = 0
	match f:
		1:
			main.start_game()
			main.tut_show = ""        # TUT_ASK card freezes step_game - clear it
			main.tut_queue.clear()
			p = main.player
			p.invuln = 0
		2:
			# --- gating: NOT full shield -> direct call must refuse ---
			p.shield_hp = p.shield_max - 1
			p.stamina = p.stamina_max
			var n0: int = main.bullets.size()
			check("blocked: shield not full", main.try_shield_slam(), false)
			check("blocked: no bolts", main.bullets.size() - n0, 0)
			check("blocked: stamina untouched", p.stamina, p.stamina_max)
			# --- gating: full shield, no stamina -> refuse ---
			p.shield_hp = p.shield_max
			p.stamina = 10.0
			check("blocked: no stamina", main.try_shield_slam(), false)
			check("blocked: stamina untouched (2)", p.stamina, 10.0)
			# --- arm the real trigger path: hold RMB (deflector up) ---
			p.stamina = p.stamina_max
			# hygiene: stray ambient damage can't touch the AEGIS mid-trigger
			# (the gating checks above already ran against a live field)
			p.invuln = 900
			mouse(MOUSE_BUTTON_RIGHT, true)
		5:
			check("RMB hold projects", p.deflector_up(), true)
			p.shield_hp = p.shield_max   # top up whatever grazed it since f2
			# release: the slam polls on the release edge
			mouse(MOUSE_BUTTON_RIGHT, false)
		6:
			# slam may not have been polled yet (Controls lags a frame or two)
			pass
	# --- dynamic: the slam lands within a few frames of the release ---
	if p != null and f >= 5 and not _slam_done:
		if p.stamina <= p.stamina_max - main.SLAM_STAMINA_COST:
			_slam_done = true
			check("slam fired on release", true, true)
			check("stamina spent", p.stamina, p.stamina_max - main.SLAM_STAMINA_COST)
			check("10 bolts spawned", main.bullets.size() >= main.SLAM_BOLTS, true)
			# bolt sanity: one of the ring bolts carries the slam damage
			var found := false
			for b in main.bullets:
				if b.dmg == int(ceil(main.SLAM_BOLT_DMG)):
					found = true
			check("slam bolt dmg", found, true)
			# spawn a chaser point-blank; the ring must kill it through
			# the normal bullet path (drops, combo, Rec.note_kill)
			main._spawn_of("chaser", p.position + Vector2(20.0, 0.0))
			check("chaser spawned", main.enemies.size() >= 1, true)
			p.stamina = p.stamina_max
		elif f >= 14:
			_slam_done = true
			check("slam fired on release", false, true)
	if p != null and _slam_done and not _kill_done and main.enemies.is_empty():
		_kill_done = true
		check("slam bolts killed chaser", main.enemies.size(), 0)
	elif p != null and _slam_done and f >= 40:
		_kill_done = true
		check("slam bolts killed chaser", main.enemies.size(), 0)
	if _slam_done and _kill_done:
		print("----")
		print("FAILS: ", fails)
		quit(0 if fails == 0 else 1)
