extends SceneTree
# #8 PERFECT-DEFLECT PARRY sim coverage:
#   - the parry window opens on the shield RAISE edge and shuts PARRY_WINDOW
#     steps later; re-raise re-opens it; a held arc never re-opens it
#   - a shot caught INSIDE the window is a perfect parry: FREE (no charge),
#     the enemy shot is consumed and a player-side "parry" bolt spawns flying
#     at the nearest threat, with the parry flash set
#   - a shot caught OUTSIDE the window is the ordinary absorb: charge spent,
#     nothing reflected
#   - the reflected bolt actually kills the threat it was aimed at
#   - contact (melee) parry: raise-window catch kills the chaser for free
# Deterministic: main._process is off and the sim is driven by hand through
# main.step_game() (pattern: _test_blackhole / _test_p5_drops_sim).
# Ambient spawns cannot intrude: spawn_interval is >= 80 steps at L1 and the
# whole suite stays under ~100 steps; clear_field() also re-zeros spawn_timer.

var fails := 0
var main
var p
var f := 0

func check(label: String, got, want) -> void:
	# numeric-aware compare (proj_hp is a FLOAT)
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

func _on_frame():
	f += 1
	if f == 2:
		main.start_game()
		main.set_process(false)  # we drive the steps by hand
		await process_frame
		await run_checks()
		main.queue_free()
		quit(1 if fails > 0 else 0)
	await process_frame

func step(n: int = 1) -> void:
	for _i in n:
		main.step_game()

func clear_field() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	for eb in main.enemy_bullets.duplicate():
		eb.queue_free()
	main.enemy_bullets.clear()
	main.spawn_timer = 0   # keep the ambient drip from any sub-test

func mk_dart(at: Vector2):
	# runtime load(): static refs poison -s compilation (ROADMAP §4 rule).
	# OctaDart._ready resets position on tree entry -> set it AFTER add_world.
	var d = load("res://octa_dart.gd").new()
	d.game = main
	main.add_world(d)
	d.position = at
	main.enemies.append(d)
	return d

func run_checks() -> void:
	p = main.player
	var PW: int = int(p.PARRY_WINDOW)   # instance read: no parse-time class ref
	p.position = Vector2(640.0, 420.0)
	p.invuln = 0
	p.invincible = 0
	p.facing = 0.0
	p.mouse_aim = false
	main.tut_show = ""
	main.tut_queue.clear()
	clear_field()

	# --- 1) the window state machine (fixed-step, fully deterministic) ---
	check("no window before raise", p.parry_active(), false)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await process_frame            # let Input settle the button state
	step()
	check("window opens on raise", p.parry_active(), true)
	check("raise resets parry_age", p.parry_age < PW, true)
	# parry_age is 0 on the raise step, +1 per held step: after this loop it is
	# PW-1 (still open), one more step makes it PW (shut: age < PW fails).
	for _i in PW - 1:
		step()
	check("window open at PW-1", p.parry_active(), true)
	step()
	check("window shut at PW", p.parry_active(), false)
	step(5)
	check("held arc never re-opens", p.parry_active(), false)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await process_frame
	step()
	check("window shut while released", p.parry_active(), false)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await process_frame
	step()
	check("re-raise re-opens window", p.parry_active(), true)

	# --- 2) perfect bullet parry: free + reflected at the nearest threat ---
	# Threat = TriangleChaser: deterministic straight-line approach (y homes on the
	# player, and spawn y == player y, so no drift) + a 30 px hit_radius. NOT an
	# OctaDart: its _ready randomizes base_y/phase (a +-70 px sine zigzag) that the
	# spawn position cannot override, so a straight parry bolt would connect only
	# by luck -- that flakiness is exactly what this rewrite kills.
	main._spawn_of("chaser", p.position + Vector2(260.0, 0.0))
	var threat = main.enemies[main.enemies.size() - 1]
	main.spawn_enemy_bullet(p.position + Vector2(14.0, 6.0), Vector2.ZERO)
	var hp0: float = p.proj_hp
	var nb0: int = main.bullets.size()
	step()
	check("parry consumes enemy shot", main.enemy_bullets.is_empty(), true)
	check("perfect parry is FREE", p.proj_hp, hp0)
	check("parry bolt spawned", main.bullets.size(), nb0 + 1)
	var pb = main.bullets[main.bullets.size() - 1]
	check("parry bolt type", pb.type, "parry")
	check("parry bolt flies at threat", pb.vel.x > 0.0, true)
	check("parry flash set", p.parry_flash > 0.0, true)

	# --- 3) the reflected bolt kills the threat ---
	# bolt 26 px/step right, chaser 3 px/step left -> head-on contact in ~8 steps
	# (elite rolls only tweak hp/speed; dmg 4+level one-shots either variant).
	var steps := 0
	while threat.active and steps < 40:
		step()
		steps += 1
	check("parry bolt killed the threat", threat.active, false)

	# --- 4) held arc (window shut): the ordinary absorb ---
	step(15)
	check("window still shut while held", p.parry_active(), false)
	mk_dart(p.position + Vector2(220.0, 0.0))   # a threat the absorb must NOT feed
	main.spawn_enemy_bullet(p.position + Vector2(14.0, 6.0), Vector2.ZERO)
	var hp1: float = p.proj_hp
	var nb1: int = main.bullets.size()
	step()
	check("absorb spends a charge", p.proj_hp < hp1, true)
	check("absorb reflects nothing", main.bullets.size(), nb1)
	check("absorb consumes enemy shot", main.enemy_bullets.is_empty(), true)
	check("no parry flash on absorb", p.parry_flash, 0.0)

	# --- 5) contact (melee) parry: raise-window catch kills for free ---
	mouse(MOUSE_BUTTON_RIGHT, false)
	await process_frame
	step()
	clear_field()
	mouse(MOUSE_BUTTON_RIGHT, true)
	await process_frame
	step()                        # raise edge -> window opens
	check("window open for contact test", p.parry_active(), true)
	main._spawn_of("chaser", p.position + Vector2(26.0, 0.0))
	var hp2: float = p.proj_hp
	var ne: int = main.enemies.size()
	step()
	check("contact parry kills chaser", main.enemies.size(), ne - 1)
	check("contact parry is FREE", p.proj_hp, hp2)

	# --- 6) an empty arc has no window at all ---
	p.proj_hp = 0.0
	mouse(MOUSE_BUTTON_RIGHT, false)
	await process_frame
	step()
	mouse(MOUSE_BUTTON_RIGHT, true)
	await process_frame
	step()
	check("empty arc: no window", p.parry_active(), false)
	check("empty arc: not projecting", p.deflector_up(), false)

	if fails > 0:
		print("PARRY TEST FAILS: %d" % fails)
	else:
		print("PARRY TEST ALL PASS")
