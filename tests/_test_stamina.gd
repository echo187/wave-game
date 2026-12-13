extends SceneTree
# B5 (T9) verification: squared-speed drain curve (pure seam), the 0.5 s
# regen gate, and the idle counter resetting on real boosted steps (input
# injected via parse_input_event, keys read from the live Controls binds).

var fails := 0
var f := 0
var p

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-18s want %-18s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_close(label: String, got: float, want: float, tol := 0.001) -> void:
	var ok := absf(got - want) <= tol
	if not ok:
		fails += 1
	print("%-52s got %-18s want ~%-18s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func key(kc: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = down
	Input.parse_input_event(ev)

func _initialize() -> void:
	p = load("res://player.gd").new()
	root.add_child(p)
	process_frame.connect(_on_frame)

var boost_key := KEY_SHIFT
var up_key := KEY_W

func _on_frame() -> void:
	f += 1
	match f:
		2:
			# read the LIVE binds (user keybinds.json may remap)
			var bb: Array = root.get_node("Controls").binds.get("boost", [])
			var ub: Array = root.get_node("Controls").binds.get("move_up", [])
			if bb.size() > 0:
				boost_key = int(bb[0].get("code", KEY_SHIFT))
			if ub.size() > 0:
				up_key = int(ub[0].get("code", KEY_W))
			curve_tests()
			gate_tests()
		3:
			# hold the keys a frame BEFORE the live test: injected key state
			# lands on the following frame (parse_input_event is deferred)
			key(up_key, true)
			key(boost_key, true)
		4:
			boost_live_tests()
		30:
			# release everything, let idle counter prove the gate
			key(boost_key, false)
			key(up_key, false)
		32:
			# keys released (state lands next frame): idle must climb again
			for i in range(5):
				p.update()
		34:
			check("idle resets after release... counts up", p.stamina_idle >= 4, true)
			quit(1 if fails > 0 else 0)

func curve_tests() -> void:
	# --- pure drain curve, no mods ---
	check_close("drain(0) = 0.5x base", p.stamina_drain(0.0), 1.05 * 0.5)
	check_close("drain(ref) = 1.0x base", p.stamina_drain(16.0), 1.05)
	check_close("drain(ref/2) mid", p.stamina_drain(8.0), 1.05 * (0.5 + 0.5 * 0.25))
	check_close("drain cap @ 1.5x ref", p.stamina_drain(24.0), 1.05 * (0.5 + 0.5 * 2.25))
	check_close("drain capped beyond", p.stamina_drain(80.0), 1.05 * 1.625)
	var mono := true
	var prev := -1.0
	for s in range(0, 60, 3):
		var d: float = p.stamina_drain(float(s))
		if d < prev - 1e-9:
			mono = false
		prev = d
	check("drain monotonic to cap", mono, true)
	# --- mod interactions ---
	p.loadout.append("afterburner")
	check_close("afterburner drain(0)", p.stamina_drain(0.0), 0.7 * 0.5)
	check_close("afterburner drain(ref)", p.stamina_drain(16.0), 0.7)
	p.loadout.erase("afterburner")
	p.loadout.append("runner")
	check_close("runner drain(ref)", p.stamina_drain(16.0), 1.05 * 1.5)
	p.loadout.append("runner")
	p.loadout.append("afterburner")
	check_close("runner+afterburner drain(ref)", p.stamina_drain(16.0), 0.7 * 1.5)
	p.loadout.clear()

func gate_tests() -> void:
	# --- regen gate: no trickle before the breather elapses ---
	p.stamina = 50.0
	p.stamina_idle = 0
	p.update()
	check_close("no regen at idle=0", p.stamina, 50.0)
	p.stamina_idle = p.STAMINA_REGEN_DELAY - 1
	p.update()
	check_close("no regen at delay-1", p.stamina, 50.0)
	p.stamina_idle = p.STAMINA_REGEN_DELAY
	p.update()
	check_close("regen resumes at delay", p.stamina, 50.6)
	# idle counter climbs with no boost input
	var idle_before: int = p.stamina_idle
	p.update()
	check("idle climbs without boost", p.stamina_idle, idle_before + 1)

func boost_live_tests() -> void:
	# --- live boosted steps: drain applied, idle pinned to 0 ---
	p.stamina = 100.0
	p.stamina_idle = 0
	p.vel = Vector2.ZERO
	key(up_key, true)
	key(boost_key, true)
	for i in range(6):
		p.update()
	check("stamina drained while boosting", p.stamina < 100.0, true)
	check("idle pinned at 0 while boosting", p.stamina_idle, 0)
	var drained: float = 100.0 - p.stamina
	# 6 steps of drain(vel) — vel ramps from 0, so expect >= 6*drain(0) and
	# <= 6*drain(ref): sanity window around the pure curve
	check("drain within curve window (lo)", drained >= 6.0 * p.stamina_drain(0.0) - 0.5, true)
	check("drain within curve window (hi)", drained <= 6.0 * p.stamina_drain(16.0) + 0.5, true)
	# release: regen must NOT resume instantly
	key(up_key, false)
	key(boost_key, false)
	p.stamina = 50.0   # isolate: release is DEFERRED one frame, so this tick
	p.update()        # may still drain — assert no +0.6 regen spike instead
	check("no regen on release frame", p.stamina <= 50.0 + 1e-6, true)
