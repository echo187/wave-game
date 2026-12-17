extends SceneTree
# Tier 3 #21 (2026-12-16) — new powerup types + tier visual variants:
#   A. constants: ORBITAL_DRONE_* / FIELD_* tables
#   B. PowerUp types "drone" / "field": colour, label, spin, 3-D visual
#   C. tier visual variants: TIER_RINGS / TIER_PIPS / TIER_RAYS / TIER_SCALE,
#      tier helpers clamp, tier_visual_spec distinct per tier, 3-D proxy scale
#   D. _grant_powerup: drone / field timers, tier scaling, extend + cap, toasts
#   E. decay: play only, expiry clears timers / cooldowns / ticks
#   F. orbital drone live: fixed-step fire cadence, fixed damage, aim at nearest
#      target, drone position radius, no target = no shot, no timer = no shot
#   G. static field live: every 15th fixed step bites enemies inside radius,
#      kills register, vaporises hostile shots inside, leaves outside alone,
#      no timer = no tick
#   H. start_game resets all #21 state
#   I. source wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
	if root.get_node_or_null("Meta") == null:
		print("Meta autoload missing"); quit(1); return
	_snapshot_all()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func _clear_tut() -> void:
	main.tut_show = ""
	main.tut_queue.clear()

func _play_ready() -> void:
	main.set_process(false)
	main.music_on = false
	main.director_cd = 100000000
	main.warp_t = 0.0
	main.player.invuln = 100000

func _fresh_play() -> void:
	main.start_game()
	_clear_tut()
	_play_ready()

func _clear_enemies() -> void:
	for e in main.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.enemies.clear()

func _clear_bullets() -> void:
	for b in main.bullets.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	main.bullets.clear()
	for eb in main.enemy_bullets.duplicate():
		if is_instance_valid(eb):
			eb.queue_free()
	main.enemy_bullets.clear()

func _grant(type: String, tier: int = 0):
	var pu = main._spawn_drop(type, main.player.position, tier)
	main._grant_powerup(pu)

func run_checks() -> void:
	print("=== Tier 3 #21 powerup drops (orbital drone / static field / tier visuals) ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://powerup.gd")

	# ================= A. constants ===========================================
	check("ORBITAL_DRONE_DUR", G.ORBITAL_DRONE_DUR, 12.0)
	check("ORBITAL_DRONE_MAX", G.ORBITAL_DRONE_MAX, 60.0)
	check("ORBITAL_DRONE_RADIUS", G.ORBITAL_DRONE_RADIUS, 52.0)
	check("ORBITAL_DRONE_EVERY", G.ORBITAL_DRONE_EVERY, 24)
	check("ORBITAL_DRONE_SPIN", G.ORBITAL_DRONE_SPIN, 0.055)
	check("ORBITAL_DRONE_DMG", G.ORBITAL_DRONE_DMG, 1.0)
	check("FIELD_DUR", G.FIELD_DUR, 10.0)
	check("FIELD_MAX", G.FIELD_MAX, 60.0)
	check("FIELD_RADIUS", G.FIELD_RADIUS, 96.0)
	check("FIELD_TICK_EVERY", G.FIELD_TICK_EVERY, 15)
	check("FIELD_TICK_DMG", G.FIELD_TICK_DMG, 1)
	check("drone color distinct", G.ORBITAL_DRONE_COLOR != G.FIELD_COLOR, true)

	# ================= B. PowerUp types =======================================
	var pu = P.new()
	pu.type = "drone"
	check("drone color", pu._color(), G.ORBITAL_DRONE_COLOR)
	check("drone label D", pu._label(), "D")
	pu.timer = 1.0
	var v_drone: Dictionary = pu.entity_visual()
	check("drone entity visual has basis", v_drone.has("basis"), true)
	pu.type = "field"
	check("field color", pu._color(), G.FIELD_COLOR)
	check("field label F", pu._label(), "F")
	var v_field: Dictionary = pu.entity_visual()
	check("field entity visual has basis", v_field.has("basis"), true)
	check("drone vs field col differ", v_drone.get("col") != v_field.get("col"), true)
	check("drone vs field basis differ", str(v_drone.get("basis")) != str(v_field.get("basis")), true)
	pu.free()

	# ================= C. tier visual variants ================================
	check("TIER_RINGS table", str(P.TIER_RINGS), "[0, 1, 2, 3]")
	check("TIER_PIPS table", str(P.TIER_PIPS), "[0, 1, 2, 4]")
	check("TIER_RAYS table", str(P.TIER_RAYS), "[0, 0, 4, 8]")
	check("TIER_SCALE table", str(P.TIER_SCALE), "[1.0, 1.06, 1.12, 1.2]")
	var pv = P.new()
	pv.type = "shield"
	var specs := []
	for t in [0, 1, 2, 3]:
		pv.tier = t
		check("tier %d rings" % t, pv.tier_rings(), P.TIER_RINGS[t])
		check("tier %d pips" % t, pv.tier_pips(), P.TIER_PIPS[t])
		check("tier %d rays" % t, pv.tier_rays(), P.TIER_RAYS[t])
		check("tier %d scale" % t, pv.tier_scale(), P.TIER_SCALE[t])
		var ev: Dictionary = pv.entity_visual()
		check("tier %d proxy scale" % t, float(ev.get("scale", -1.0)), P.TIER_SCALE[t])
		var spec: Dictionary = pv.tier_visual_spec()
		check("tier %d spec rings/pips/rays" % t,
				str([spec.get("rings"), spec.get("pips"), spec.get("rays")]),
				str([P.TIER_RINGS[t], P.TIER_PIPS[t], P.TIER_RAYS[t]]))
		specs.append(spec)
	var distinct := true
	for a in specs.size():
		for b in range(a + 1, specs.size()):
			var sa: Dictionary = specs[a]
			var sb: Dictionary = specs[b]
			if sa.get("rings") == sb.get("rings") and sa.get("pips") == sb.get("pips") \
					and sa.get("rays") == sb.get("rays") and sa.get("scale") == sb.get("scale"):
				distinct = false
	check("all 4 tier specs distinct", distinct, true)
	pv.tier = 9
	check("tier clamp high rings", pv.tier_rings(), P.TIER_RINGS[3])
	check("tier clamp high scale", pv.tier_scale(), P.TIER_SCALE[3])
	pv.tier = -3
	check("tier clamp low rings", pv.tier_rings(), P.TIER_RINGS[0])
	check("tier clamp low scale", pv.tier_scale(), P.TIER_SCALE[0])
	pv.free()

	# ================= D. grant powerups ======================================
	_fresh_play()
	main.toast_text = ""
	check("fresh: drone_t 0", main.drone_t, 0.0)
	check("fresh: field_t 0", main.field_t, 0.0)
	check("fresh: drone inactive", main.drone_active(), false)
	check("fresh: field inactive", main.field_active(), false)
	_grant("drone", 0)
	check("drone t0 grants 12s", main.drone_t, 12.0)
	check("drone active", main.drone_active(), true)
	check("drone toast", main.toast_text.contains("ORBITAL DRONE"), true)
	_grant("drone", 1)
	check("drone tier1 adds 24s -> 36", main.drone_t, 36.0)
	check("drone tier1 toast overrides", main.toast_text, "UNCOMMON DRONE ×2")
	_grant("drone", 3)
	check("drone tier3 caps at 60", main.drone_t, 60.0)
	_grant("field", 0)
	check("field t0 grants 10s", main.field_t, 10.0)
	check("field active", main.field_active(), true)
	check("field toast", main.toast_text.contains("STATIC FIELD"), true)
	_grant("field", 2)
	check("field tier2 adds 30s -> 40", main.field_t, 40.0)
	main.field_t = 55.0
	_grant("field", 1)
	check("field caps at 60", main.field_t, 60.0)

	# ================= E. decay ===============================================
	main.state = "title"
	main.drone_t = 12.0
	main.field_t = 10.0
	main._decay_superpowers(2.0)
	check("paused: drone no decay", main.drone_t, 12.0)
	check("paused: field no decay", main.field_t, 10.0)
	check("paused: drone inactive", main.drone_active(), false)
	main.state = "game"
	main.drone_fire_cd = 5
	main.field_tick = 7
	main._decay_superpowers(2.0)
	check("play: drone decays to 10", main.drone_t, 10.0)
	check("play: field decays to 8", main.field_t, 8.0)
	main._decay_superpowers(10.0)
	check("expiry: drone_t 0", main.drone_t, 0.0)
	check("expiry: drone_fire_cd reset", main.drone_fire_cd, 0)
	check("expiry: field_t 0", main.field_t, 0.0)
	check("expiry: field_tick reset", main.field_tick, 0)
	check("expiry: drone inactive", main.drone_active(), false)
	check("expiry: field inactive", main.field_active(), false)

	# ================= F. orbital drone live ==================================
	_fresh_play()
	_clear_enemies()
	_clear_bullets()
	main.player.position = Vector2(640.0, 360.0)
	main.drone_t = 12.0
	main.drone_angle = 0.0
	main.drone_fire_cd = 0
	main.drone_fire_total = 0
	main.bullets.clear()
	main.step_game()
	check("no target: no drone shot", main.drone_fire_total, 0)
	check("no target: cooldown armed", main.drone_fire_cd, G.ORBITAL_DRONE_EVERY)
	check("drone pos radius 52", main.orbital_drone_pos().distance_to(main.player.position), G.ORBITAL_DRONE_RADIUS)

	var tgt = main._spawn_of("chaser", main.player.position + Vector2(220.0, 0.0))
	tgt.hp = 999
	main.drone_angle = 0.0
	main.drone_fire_cd = 0
	main.step_game()
	check("drone fires on first active step", main.drone_fire_total, 1)
	check("drone shot added", main.bullets.size(), 1)
	if main.bullets.size() > 0:
		var b = main.bullets[main.bullets.size() - 1]
		check("drone shot type normal", b.type, "normal")
		check("drone shot fixed dmg 1", b.dmg, 1)
		var want_from: Vector2 = main.player.position + Vector2.from_angle(0.0 + G.ORBITAL_DRONE_SPIN) * G.ORBITAL_DRONE_RADIUS
		check("drone shot starts at drone", b.position.distance_to(want_from) < 30.0, true)
		var aim: Vector2 = (tgt.position - b.position).normalized()
		check("drone shot aims at target", Vector2.from_angle(b.vel.angle()).dot(aim) > 0.95, true)
		check("drone angle advanced", absf(main.drone_angle - G.ORBITAL_DRONE_SPIN) < 0.0001, true)
	for _i in 23:
		main.step_game()
	check("23 more steps: no new drone shot", main.drone_fire_total, 1)
	main.step_game()
	check("24th step: second drone shot", main.drone_fire_total, 2)
	# no timer = no shot, even with cooldown 0 and a target alive
	main.drone_t = 0.0
	main.drone_fire_cd = 0
	var before_total: int = main.drone_fire_total
	main.step_game()
	check("drone_t 0: no shot", main.drone_fire_total, before_total)

	# ================= G. static field live ===================================
	_fresh_play()
	_clear_enemies()
	_clear_bullets()
	main.player.position = Vector2(640.0, 360.0)
	main.field_t = 10.0
	main.field_tick = 0
	main.field_zap_total = 0
	var near_e = main._spawn_of("chaser", main.player.position + Vector2(60.0, 0.0))
	near_e.hp = 999
	var far_e = main._spawn_of("chaser", main.player.position + Vector2(420.0, 0.0))
	far_e.hp = 999
	var EBScr: GDScript = load("res://enemy_bullet.gd")
	var eb_in = EBScr.new()
	eb_in.position = main.player.position + Vector2(30.0, 0.0)
	main.enemy_bullets.append(eb_in)
	var eb_out = EBScr.new()
	eb_out.position = main.player.position + Vector2(320.0, 0.0)
	main.enemy_bullets.append(eb_out)
	var near_hp0: int = near_e.hp
	var far_hp0: int = far_e.hp
	for _i in 14:
		main.step_game()
	check("14 steps: field_tick 14", main.field_tick, 14)
	check("14 steps: inside enemy untouched", near_e.hp, near_hp0)
	check("14 steps: inside bullet still there", main.enemy_bullets.has(eb_in), true)
	main.step_game()
	check("15th step: tick wraps to 0", main.field_tick, 0)
	check("15th step: inside enemy bitten", near_e.hp, near_hp0 - G.FIELD_TICK_DMG)
	check("15th step: outside enemy untouched", far_e.hp, far_hp0)
	check("15th step: inside bullet vaporised", main.enemy_bullets.has(eb_in), false)
	check("15th step: outside bullet kept", main.enemy_bullets.has(eb_out), true)
	check("field_zap_total counts enemy + bullet", main.field_zap_total >= 2, true)

	# kill path: a 1-hp enemy inside the ring dies and pays kill credit
	_clear_enemies()
	_clear_bullets()
	main.player.position = Vector2(640.0, 360.0)
	main.field_t = 10.0
	main.field_tick = G.FIELD_TICK_EVERY - 1
	var vic = main._spawn_of("chaser", main.player.position + Vector2(50.0, 0.0))
	vic.hp = 1
	var score0: int = main.score
	main.step_game()
	check("field kill: enemy inactive", vic.active, false)
	check("field kill: score credited", main.score > score0, true)

	# no timer = no tick
	_clear_enemies()
	_clear_bullets()
	main.field_t = 0.0
	main.field_tick = G.FIELD_TICK_EVERY - 1
	var eb_keep = EBScr.new()
	eb_keep.position = main.player.position + Vector2(20.0, 0.0)
	main.enemy_bullets.append(eb_keep)
	main.step_game()
	check("field_t 0: tick counter frozen", main.field_tick, G.FIELD_TICK_EVERY - 1)
	check("field_t 0: bullet untouched", main.enemy_bullets.has(eb_keep), true)

	# ================= H. start_game resets ===================================
	main.drone_t = 20.0
	main.drone_angle = 1.5
	main.drone_fire_cd = 5
	main.drone_fire_total = 3
	main.field_t = 20.0
	main.field_tick = 7
	main.field_zap_total = 4
	main.start_game()
	_clear_tut()
	check("start_game: drone_t 0", main.drone_t, 0.0)
	check("start_game: drone_angle 0", main.drone_angle, 0.0)
	check("start_game: drone_fire_cd 0", main.drone_fire_cd, 0)
	check("start_game: drone_fire_total 0", main.drone_fire_total, 0)
	check("start_game: field_t 0", main.field_t, 0.0)
	check("start_game: field_tick 0", main.field_tick, 0)
	check("start_game: field_zap_total 0", main.field_zap_total, 0)

	# ================= I. source wiring =======================================
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	var pusrc := FileAccess.get_file_as_string("res://powerup.gd")
	var gsrc := FileAccess.get_file_as_string("res://game_constants.gd")
	check("constants table #21", gsrc.contains("const ORBITAL_DRONE_DUR := 12.0"), true)
	check("field radius const", gsrc.contains("const FIELD_RADIUS := 96.0"), true)
	check("powerup drone case", pusrc.contains("\"drone\":\n\t\t\treturn \"D\"   # #21 orbital drone"), true)
	check("powerup field case", pusrc.contains("\"field\":\n\t\t\treturn \"F\"   # #21 static field"), true)
	check("powerup tier tables", pusrc.contains("const TIER_PIPS := [0, 1, 2, 4]"), true)
	check("powerup tier spec helper", pusrc.contains("func tier_visual_spec() -> Dictionary:"), true)
	check("powerup proxy scale", pusrc.contains("\"scale\": tier_scale()"), true)
	check("main grant drone branch", msrc.contains("\"drone\":\n\t\t\t# #21: ORBITAL DRONE"), true)
	check("main grant field branch", msrc.contains("\"field\":\n\t\t\t# #21: STATIC FIELD"), true)
	check("main kill drop drone", msrc.contains("_spawn_drop(\"drone\", e.position)"), true)
	check("main kill drop field", msrc.contains("_spawn_drop(\"field\", e.position)"), true)
	check("main decays superpowers in play", msrc.contains("_decay_superpowers(delta)   # #21"), true)
	check("main steps superpowers", msrc.contains("_step_superpowers()"), true)
	check("main resets drone in start_game", msrc.contains("drone_t = 0.0   # #21: fresh support powerups"), true)
	check("player draws field ring", psrc.contains("game.field_active()"), true)
	check("player draws orbital drone", psrc.contains("game.drone_active()"), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
