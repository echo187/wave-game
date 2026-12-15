extends SceneTree
# R1 dual-shield verification:
#   - capped pools (F1): aegis base 3 + hull only, deflector base 6 + hull only,
#     NO level scaling anymore
#   - deflector_up() follows the hold (poll-based, so a synthetic RMB hold works)
#   - frontal hits are absorbed by the deflector (charge spent, attacker dies,
#     NO i-frames, combo untouched); rear hits fall through to the aegis
#   - HOLDING THE ARC DRAINS IT: charges burn continuously while projected,
#     and the arc drops (deflector_up -> false) when the bar empties
#   - recharge: paused while projected, resumes when released
#
# Input/timing notes (same family as _test_chrono.gd): Controls polls Input and
# mouse-button state survives parse_input_event injection across frames, so a
# real "hold" can be simulated. BUT headless frame deltas are HUGE (~0.1s):
# at 0.7 charges/s the 6-charge bar burns out in ~9 frames and a 300-frame
# recharge takes ~3 frames. Every window below is sized for that reality.

var fails := 0
var f := 0
var main
var p
var wall
var wall_placed := 0
var _recharge_done := false
var _rear_done := false

func check(label: String, got, want) -> void:
	# numeric-aware compare: proj_hp is now a FLOAT, so 6.0 must equal 6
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
	# RACE FIX: injected mouse-button events can arm mouse_aim, which lerps
	# facing toward the headless cursor at (0,0). Pin facing through the whole
	# combat window so frontal-vs-rear resolution is deterministic.
	if p != null and f >= 5 and f <= 14:
		p.facing = 0.0
		p.mouse_aim = false
		main.mouse_aim = false
		p.invincible = 0   # spawn protection must not gate the collision steps
	match f:
		1:
			main.start_game()
			main.tut_show = ""        # TUT_ASK card freezes step_game - clear it
			main.tut_queue.clear()
			p = main.player
		2:
			# F1: pools are capped — level no longer grows them
			check("aegis base 3", p.shield_max, 3)
			check("deflector base 6", p.proj_max, 6)
			check("deflector starts full", p.proj_hp, 6)
			p.level = 14
			root.get_node("Meta").recompute(p)
			check("LV14: aegis still 3 (F1)", p.shield_max, 3)
			check("LV14: deflector still 6", p.proj_max, 6)
			p.level = 1
			root.get_node("Meta").recompute(p)
			p.shield_hp = p.shield_max
			p.proj_hp = p.proj_max
			mouse(MOUSE_BUTTON_RIGHT, true)   # begin the hold
		5:
			check("RMB hold projects", p.deflector_up(), true)
			# a chaser right in the nose + a stationary bullet at point-blank
			p.facing = 0.0
			main._spawn_of("chaser", p.position + Vector2(26.0, 0.0))
			# (14,6) is inside the ±75° nose cone; dead-side/broadside shots
			# would rightly fall through to the aegis
			main.spawn_enemy_bullet(p.position + Vector2(14.0, 6.0), Vector2.ZERO)
			check("setup: 1 enemy live", main.enemies.size(), 1)
		8:
			check("frontal hits absorbed", p.proj_hp < 6, true)
			check("chaser destroyed by deflect", main.enemies.size(), 0)
			check("no i-frames from deflect", p.invuln, 0)
			check("aegis untouched by frontals", p.shield_hp, 3)
			# now a hit from BEHIND while still projected: deflector must NOT
			# cover it — the aegis eats it instead
			p.facing = 0.0
			main._spawn_of("chaser", p.position + Vector2(-26.0, 0.0))
		# (rear-hit checks moved to the dynamic section below: headless frame
		#  deltas are irregular, so the collision can land 1-3 frames late)
		# DRAIN: several frames of hold (hits already cost 2 whole pips) must
		# have burned at least 2 more charges, and the arc must be spent.
		13:
			# SLOW-DRAIN REGRESSION (the old int-truncation bug burned a whole
			# pip EVERY frame — "right click drains instantly"). Two frontal
			# hits above already cost 2 pips; ~8 held frames of 0.45/s drain
			# must have eaten LESS than one more. The bar must still be alive.
			check("drain is slow, not per-frame", p.proj_hp > p.proj_max - 3.0, true)
			check("arc survives sustained hold", p.deflector_up(), true)
			# recharge discipline: bar restored, button STILL down — the
			# recharge counter must stay pinned at 0 while held
			p.proj_hp = p.proj_max
			p.proj_recharge = 0
			p.invuln = 0
		15:
			check("recharge paused while held", p.proj_recharge, 0)
			# release: pin TWO frames from a full recharge. (Headless frame
			# deltas are irregular — sometimes tiny, sometimes ~0.1s — so a
			# frame-count window races; the 300-frame threshold crossed in ONE
			# step is deterministic. The sustained recharge path is already
			# covered by the drain checks + "paused while held".)
			mouse(MOUSE_BUTTON_RIGHT, false)
			# Kill the drain for the recharge phase: the release is first
			# POLLED a frame or two after it is queued, so a late drain tick
			# would otherwise nibble a pip mid-window and race the check below.
			# (Sustained drain is already proven by the frames 5–13 checks.)
			p.proj_drain = 0.0
			p.proj_hp = p.proj_max - 1
			p.proj_recharge = p.proj_recharge_max - 1
		# Timing quirk: process_frame runs BEFORE Controls re-snapshots the
		# mouse, so the release (queued at 15) is first POLLED at frame 17 — the
		# recharge pin therefore lands between 17 and 19. Check at 19.
		19:
			# R1 regression: a wave wall SURVIVES a deflect (the one enemy
			# that is not destroyed) — it must cost exactly ONE pip and
			# shatter its contact cell, not re-trigger every physics step
			# and eat the whole bar in a handful of frames. Create the wall
			# OFFSCREEN (its _ready parks it there) and re-press the hold;
			# the dynamic phase below places it once Controls has actually
			# polled the press (a contact before the poll would unfairly
			# fall through to the aegis).
			p.invuln = 0
			p.facing = 0.0
			wall = load("res://wave_wall.gd").new()   # runtime load: static refs fail to compile here
			main.add_world(wall)
			main.enemies.append(wall)
			mouse(MOUSE_BUTTON_RIGHT, true)

	# --- rear-hit phase (DYNAMIC: the chaser spawned at frame 8 needs at
	# least one physics step to reach the player; pass when it lands, fail on
	# a deadline so a genuine regression still surfaces) ---
	if p != null and f >= 9 and not _rear_done and f <= 15:
		if p.shield_hp == 2:
			_rear_done = true
			check("rear hit fell to aegis", p.shield_hp, 2)
			check("rear hit granted i-frames", p.invuln > 0, true)
		elif f >= 15:
			_rear_done = true
			check("rear hit fell to aegis", p.shield_hp, 2)
			check("rear hit granted i-frames", p.invuln > 0, true)

	# --- recharge phase (DYNAMIC: the release is polled a frame or two after
	# it is queued; pass as soon as the pin tops out, fail after a grace) ---
	if p != null and f >= 17 and not _recharge_done:
		if p.proj_hp == p.proj_max:
			_recharge_done = true
			check("recharge resumed on release", p.proj_hp, p.proj_max)
		elif f >= 25:
			_recharge_done = true
			check("recharge resumed on release", p.proj_hp, p.proj_max)

	# --- wall phase (DYNAMIC: keyed off when Controls actually polls the
	# hold, which lags the injected press by a frame or two) ---
	if wall != null and wall_placed == 0 and f >= 21 \
			and root.get_node("Controls").pressed("shield"):
		wall_placed = f
		p.proj_hp = p.proj_max   # normalize: recharge may still be topping out
		for i in wall.cells.size():
			wall.cells[i] = true   # fully solid: the player's row is solid
		wall.x = p.position.x + 8.0   # inside the contact window, right of the nose
	if wall_placed > 0 and f == wall_placed + 3:
		check("wall contact costs ONE pip", p.proj_hp, p.proj_max - 1)
		check("deflect shatters ONE cell", wall.cells.count(true), wall.cells.size() - 1)
		# BURN-OUT via real drain: nearly empty + a fast drain rate -> the
		# arc must drop on its own (drain ticks in fractional steps now).
		p.proj_drain = 100.0
		p.proj_hp = 0.5
	if wall_placed > 0 and f == wall_placed + 8:
		check("drain burns the arc to zero", p.proj_hp <= 0.0, true)
		check("empty deflector drops", p.deflector_up(), false)
		mouse(MOUSE_BUTTON_RIGHT, false)
		quit(1 if fails > 0 else 0)
