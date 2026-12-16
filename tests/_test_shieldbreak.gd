extends SceneTree
# Tier 1 #8 (2026-12-16) — shield-break slow-mo beat:
#   - Game.BREAK_SLOWMO_DUR / BREAK_SLOWMO_SCALE constants
#   - break_slowmo_active / _shield_break_beat / _decay_break_slowmo /
#     slowmo_target: starts a 0.45 s slow window, re-triggers reset the full
#     beat (max, no stacking), decays to 0 in play only, free (chrono meter
#     and chrono_on untouched), chrono keeps its 0.35 target
#   - live: an AEGIS hit that empties the LAST layer (shield 1 -> 0) fires the
#     beat; an overshield absorb that leaves pips does not; a 3 -> 2 pip hit
#     does not; the next hit 1 -> 0 fires it again
#   - deflector burn-out wiring in _process -> _shield_break_beat

var fails := 0
var f := 0
var main
var mt
var p
var backups := []

var phase := 0
var deadline := 0
var c_before := 0

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-20s want %-20s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, v: bool) -> void:
	check(label, v, true)

func check_near(label: String, got: float, want: float, eps: float = 0.00001) -> void:
	check(label, absf(got - want) <= eps, true)

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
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
	mt = root.get_node("Meta")
	_snapshot_all()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 1:
		main.start_game()
		main.tut_show = ""
		main.tut_queue.clear()
		main.warp_t = 0.0
		main.spawn_timer = -99999
		p = main.player
		clear_field()
		setup_player(3, 0)
		return
	if f == 2 and phase == 0:
		unit_checks()
		launch(1, 0)
		phase = 1
		return
	if phase == 1:
		main.spawn_timer = -99999
		if p.invuln > 0:
			check("break: shield 1 -> 0", p.shield_hp, 0)
			check("break: shield_is_broken true", p.shield_is_broken(), true)
			check("break: beat count +1", main.break_slowmo_count, c_before + 1)
			check("break: beat timer active", main.break_slowmo_active(), true)
			check("break: beat timer > 0", main.break_slowmo_t > 0.0, true)
			check("break: chrono toggle untouched", main.chrono_on, false)
			check("break: chrono meter not spent", p.chrono >= 40.0, true)
			launch(3, 1)
			phase = 2
		elif f > deadline:
			check("break: hit landed in time", false, true)
			phase = 2
		return
	if phase == 2:
		main.spawn_timer = -99999
		if p.invuln > 0:
			check("overshield absorb: overshield 1 -> 0", p.overshield, 0)
			check("overshield absorb: shield pips kept", p.shield_hp, 3)
			check("overshield absorb: no beat", main.break_slowmo_count, c_before)
			launch(3, 0)
			phase = 3
		elif f > deadline:
			check("overshield: hit landed in time", false, true)
			phase = 3
		return
	if phase == 3:
		main.spawn_timer = -99999
		if p.invuln > 0:
			check("pip hit: shield 3 -> 2", p.shield_hp, 2)
			check("pip hit: shield_is_broken false", p.shield_is_broken(), false)
			check("pip hit: no beat", main.break_slowmo_count, c_before)
			launch(1, 0)
			phase = 4
		elif f > deadline:
			check("pip hit: hit landed in time", false, true)
			phase = 4
		return
	if phase == 4:
		main.spawn_timer = -99999
		if p.invuln > 0:
			check("second break: shield 1 -> 0", p.shield_hp, 0)
			check("second break: beat count +1", main.break_slowmo_count, c_before + 1)
			check("second break: beat timer active", main.break_slowmo_active(), true)
			wiring_checks()
			phase = 5
			restore_all()
			quit(1 if fails > 0 else 0)
		elif f > deadline:
			check("second break: hit landed in time", false, true)
			phase = 5
			restore_all()
			quit(1 if fails > 0 else 0)
		return

func clear_field() -> void:
	for e in main.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()
	for eb in main.enemy_bullets.duplicate():
		if is_instance_valid(eb):
			eb.queue_free()
	main.enemy_bullets.clear()

func setup_player(sh: int, oh: int) -> void:
	p.invincible = 0
	p.phase_timer = 0.0
	p.air_h = 0.0
	p.vel = Vector2.ZERO
	p.facing = 0.0
	p.invuln = 0
	p.shield_hp = sh
	p.overshield = oh
	p.overshield_decay = 0
	main.break_slowmo_t = 0.0

func launch(new_sh: int, new_oh: int) -> void:
	clear_field()
	setup_player(new_sh, new_oh)
	main.break_slowmo_t = 0.0
	c_before = main.break_slowmo_count
	p.chrono = 40.0
	main.chrono_on = false
	main.chrono_active = false
	# stationary hostile shot right on the hull (point-blank, no deflector up)
	main.spawn_enemy_bullet(p.position + Vector2(10.0, 0.0), Vector2.ZERO)
	deadline = f + 40

func unit_checks() -> void:
	print("=== Tier 1 #8 shield-break slow-mo beat ===")
	var G = root.get_node("Game")
	check("BREAK_SLOWMO_DUR", G.BREAK_SLOWMO_DUR, 0.45)
	check("BREAK_SLOWMO_SCALE", G.BREAK_SLOWMO_SCALE, 0.35)
	check("scale is a slow-mo value", G.BREAK_SLOWMO_SCALE < 1.0, true)
	# starting state
	main.break_slowmo_t = 0.0
	main.break_slowmo_count = 0
	main.chrono_active = false
	main.chrono_on = false
	check("idle: not active", main.break_slowmo_active(), false)
	check("idle: target 1.0", main.slowmo_target(), 1.0)
	# trigger
	p.chrono = 40.0
	check("trigger returns true in play", main._shield_break_beat(), true)
	check("trigger: timer = full dur", main.break_slowmo_t, G.BREAK_SLOWMO_DUR)
	check("trigger: active", main.break_slowmo_active(), true)
	check("trigger: count 1", main.break_slowmo_count, 1)
	check("trigger: target = break scale", main.slowmo_target(), G.BREAK_SLOWMO_SCALE)
	check("trigger: chrono meter untouched", p.chrono, 40.0)
	check("trigger: chrono toggle off", main.chrono_on, false)
	# decay in play
	main._decay_break_slowmo(0.2)
	check_near("decay 0.2 -> 0.25 left", main.break_slowmo_t, 0.25)
	check("still active at 0.25", main.break_slowmo_active(), true)
	# re-trigger refills to full (max, not stacked)
	check("re-trigger true", main._shield_break_beat(), true)
	check_near("re-trigger refills full dur", main.break_slowmo_t, G.BREAK_SLOWMO_DUR)
	check("re-trigger count 2", main.break_slowmo_count, 2)
	main._decay_break_slowmo(0.3)
	check_near("decay 0.3 -> 0.15 left", main.break_slowmo_t, 0.15)
	main._decay_break_slowmo(0.2)
	check_near("decay to zero clamps at 0", main.break_slowmo_t, 0.0)
	check("expired: not active", main.break_slowmo_active(), false)
	check("expired: target back to 1.0", main.slowmo_target(), 1.0)
	# chrono keeps its own target, break does not change it
	main.chrono_active = true
	check("chrono on: target 0.35", main.slowmo_target(), 0.35)
	main._shield_break_beat()
	check("chrono + break: target still 0.35", main.slowmo_target(), 0.35)
	main.chrono_active = false
	main.break_slowmo_t = 0.0
	main.break_slowmo_count = 0
	# paused / non-game: no trigger, no decay, not active
	main.state = "paused"
	check("paused: trigger refused", main._shield_break_beat(), false)
	check("paused: timer stays 0", main.break_slowmo_t, 0.0)
	check("paused: count stays 0", main.break_slowmo_count, 0)
	main.state = "game"
	main._shield_break_beat()
	main.state = "paused"
	check("paused: not active mid-beat", main.break_slowmo_active(), false)
	check("paused: target 1.0 mid-beat", main.slowmo_target(), 1.0)
	main._decay_break_slowmo(0.1)
	check_near("paused: no decay mid-beat", main.break_slowmo_t, G.BREAK_SLOWMO_DUR)
	main.state = "game"
	main.break_slowmo_t = 0.0
	main.break_slowmo_count = 0

func wiring_checks() -> void:
	var src := FileAccess.get_file_as_string("res://main.gd")
	check("wiring: AEGIS break call sites x2", src.count("if player.shield_is_broken():   # #8: shield-break slow-mo beat"), 2)
	check("wiring: deflector burn-out triggers beat", src.contains("if proj_before > 0.0 and player.proj_hp <= 0.0:\n\t\t\t\t_shield_break_beat()"), true)
	check("wiring: _process decays the beat", src.contains("_decay_break_slowmo(delta)"), true)
	check("wiring: time_scale uses slowmo_target", src.contains("var target_ts := slowmo_target()"), true)
	check("wiring: bullet-time blend includes break", src.contains("var bt_target := 1.0 if (chrono_active or break_slowmo_active()) else 0.0"), true)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
