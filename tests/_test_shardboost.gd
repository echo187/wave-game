extends SceneTree
# Tier 3 #20 (2026-12-16) — essence shard upgrades:
#   A. magnet-radius meta rank (LODESTONE):
#      - Meta catalog row id lodestone, max 3, base 50 (costs 50/200/450,
#        total 700, not gated)
#      - Meta.recompute sets player.shard_pickup_mult = 1 + 0.25 * rank;
#        Player.shard_collect_radius() = 32 * mult
#      - EssenceShard.check_collect(p, radius := 32.0) uses the passed radius
#      - live shard loop passes player.shard_collect_radius(): a shard 38px
#        away is missed at rank 0 (32) and grabbed at rank 1 (40)
#      - ranks ride saves (round trip + junk over-max dropped)
#   B. pickup streak bonus:
#      - Game.SHARD_STREAK_WINDOW 0.75 / STEP 5 / BONUS 0.10 / MAX_TIER 3
#      - in-play touched pickups build the streak; each 5-shard tier adds
#        +10% of the shard's base value (rounded up), capped at +30%
#      - timer expiry (0.75 s) drops the streak; decay runs in play only
#      - sweep payouts and warp vacuum never touch the streak (_collect_shard
#        with false, or warp_t > 0)
#      - start_game resets streak / timer / best
#   C. source wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
	match f:
		3:
			run_checks()
			mt.new_game()
			restore_all()
			quit(1 if fails > 0 else 0)

func _clear_tut() -> void:
	main.tut_show = ""
	main.tut_queue.clear()

func _make_shard(pos: Vector2, value: int):
	var ES = load("res://essence_shard.gd")
	var s = ES.new()
	s.game = main
	s.position = pos
	s.value = value
	s.active = true
	main.add_world(s)
	main.shards.append(s)
	return s

func _clear_shards() -> void:
	for s in main.shards.duplicate():
		if is_instance_valid(s):
			s.queue_free()
	main.shards.clear()

func _play_ready() -> void:
	main.set_process(false)
	main.music_on = false
	main.director_cd = 100000000
	main.player.invuln = 100000

# Direct touch pickup of a value-N shard at the player; returns essence gained.
func _pickup(value: int) -> int:
	var s = _make_shard(main.player.position, value)
	var before: int = mt.essence
	main._collect_shard(s)
	return mt.essence - before

func run_checks() -> void:
	print("=== Tier 3 #20 essence shard upgrades (LODESTONE + pickup streak) ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")
	var ES: GDScript = load("res://essence_shard.gd")

	# ================= A. LODESTONE meta rank =================================
	var row := {}
	for u in mt.UPGRADES:
		if str(u.get("id", "")) == "lodestone":
			row = u
	check("catalog has lodestone row", row.size() > 0, true)
	check("row name LODESTONE", str(row.get("name", "")), "LODESTONE")
	check("row desc pickup radius", str(row.get("desc", "")), "+25% shard pickup radius")
	check("row max 3", int(row.get("max", 0)), 3)
	check("row base 50", int(row.get("base", 0)), 50)
	check("row not extended-gated", int(row.get("ext_from", 0)), 0)
	mt.new_game()
	check("fresh rank 0", mt.rank_of("lodestone"), 0)
	check("cost rank 1 = 50", mt.cost_of("lodestone"), 50)
	mt.essence = 5000
	check("buy rank 1", mt.buy("lodestone"), true)
	check("cost rank 2 = 200", mt.cost_of("lodestone"), 200)
	check("buy rank 2", mt.buy("lodestone"), true)
	check("cost rank 3 = 450", mt.cost_of("lodestone"), 450)
	check("buy rank 3", mt.buy("lodestone"), true)
	check("rank 3 reached", mt.rank_of("lodestone"), 3)
	check("cannot buy past max", mt.buy("lodestone"), false)
	check("spent 700 total", 5000 - mt.essence, 700)
	check("refund matches spend", mt.refund_cost("lodestone"), 700)

	var p = P.new()
	check_near("base radius const 32", p.SHARD_PICKUP_RADIUS, 32.0)
	check_near("fresh player mult 1.0", p.shard_pickup_mult, 1.0)
	check_near("fresh player radius 32", p.shard_collect_radius(), 32.0)
	for r in range(0, 4):
		mt.ranks["lodestone"] = r
		p.level = 1
		mt.recompute(p)
		check_near("rank %d mult = 1+0.25r" % r, p.shard_pickup_mult, 1.0 + 0.25 * r)
		check_near("rank %d radius = 32*mult" % r, p.shard_collect_radius(), 32.0 * (1.0 + 0.25 * r))
	mt.ranks["lodestone"] = 3
	mt.apply_to_player(p)
	check_near("apply_to_player keeps radius mult", p.shard_collect_radius(), 32.0 * 1.75)

	# EssenceShard.check_collect radius parameter
	var sh_test = ES.new()
	sh_test.position = Vector2(100.0, 100.0)
	check("shard default: 40px away missed", sh_test.check_collect(Vector2(140.0, 100.0)), false)
	check("shard default: 31px away grabbed", sh_test.check_collect(Vector2(131.0, 100.0)), true)
	sh_test.active = true
	check("shard radius 41: 40px away grabbed", sh_test.check_collect(Vector2(140.0, 100.0), 41.0), true)
	sh_test.queue_free()

	# Live shard loop uses the player radius
	mt.new_game()
	main.start_game()
	_clear_tut()
	_play_ready()
	_clear_shards()
	main.warp_t = 0.0
	main.player.position = Vector2(500.0, 500.0)
	mt.ranks["lodestone"] = 0
	mt.recompute(main.player)
	check_near("live rank 0 radius 32", main.player.shard_collect_radius(), 32.0)
	var sh_far = _make_shard(main.player.position + Vector2(38.0, 0.0), 1)
	main.step_game()
	check("rank 0: 38px shard not collected", main.shards.has(sh_far), true)
	check("rank 0: shard still active", sh_far.active, true)
	_clear_shards()
	main.shard_streak = 0
	main.shard_streak_t = 0.0
	mt.ranks["lodestone"] = 1
	mt.recompute(main.player)
	check_near("live rank 1 radius 40", main.player.shard_collect_radius(), 40.0)
	main.player.position = Vector2(500.0, 500.0)
	var sh_near = _make_shard(main.player.position + Vector2(38.0, 0.0), 1)
	var e_before: int = mt.essence
	main.step_game()
	check("rank 1: 38px shard collected", main.shards.has(sh_near), false)
	check("rank 1: essence banked", mt.essence > e_before, true)

	# Save round trip + junk rank
	mt.ranks["lodestone"] = 2
	mt.recompute(main.player)
	mt.save_slot(1, main)
	mt.ranks["lodestone"] = 0
	var ok: bool = mt.load_slot(1, main)
	check("load ok", ok, true)
	check("load restores rank 2", mt.rank_of("lodestone"), 2)
	check_near("loaded player radius rank 2", main.player.shard_collect_radius(), 32.0 * 1.5)
	var slot: String = mt.slot_path(1)
	var fr := FileAccess.open(slot, FileAccess.READ)
	var saved: Dictionary = JSON.parse_string(fr.get_as_text())
	fr.close()
	saved["ranks"]["lodestone"] = 99
	_write(slot, JSON.stringify(saved))
	var ok2: bool = mt.load_slot(1, main)
	check("load junk rank ok", ok2, true)
	check("junk rank over max dropped", mt.rank_of("lodestone"), 0)
	check_near("dropped rank -> base radius", main.player.shard_collect_radius(), 32.0)

	# ================= B. pickup streak bonus =================================
	check("SHARD_STREAK_WINDOW", G.SHARD_STREAK_WINDOW, 0.75)
	check("SHARD_STREAK_STEP", G.SHARD_STREAK_STEP, 5)
	check("SHARD_STREAK_BONUS", G.SHARD_STREAK_BONUS, 0.10)
	check("SHARD_STREAK_MAX_TIER", G.SHARD_STREAK_MAX_TIER, 3)

	mt.new_game()
	main.start_game()
	_clear_tut()
	_play_ready()
	_clear_shards()
	main.warp_t = 0.0
	main.director_cd = 100000000
	check("fresh run: streak 0", main.shard_streak, 0)
	check("fresh run: timer 0", main.shard_streak_t, 0.0)
	check("fresh run: best 0", main.shard_streak_best, 0)
	var base_exp: int = int(float(10) * G.total_mult("essence") * main.player.essence_mult())
	var bonus10: int = int(ceil(float(base_exp) * 0.10))
	var bonus20: int = int(ceil(float(base_exp) * 0.20))
	var bonus30: int = int(ceil(float(base_exp) * 0.30))
	print("  (base shard value %d, bonuses %d / %d / %d)" % [base_exp, bonus10, bonus20, bonus30])

	# pickups 1..4: no tier, plain value
	var plain_ok := true
	for i in range(1, 5):
		var d: int = _pickup(10)
		if d != base_exp:
			plain_ok = false
	check("pickups 1-4 pay plain base value", plain_ok, true)
	check("after 4: streak 4", main.shard_streak, 4)
	check("after 4: best 4", main.shard_streak_best, 4)
	check("after 4: tier 0", main.shard_streak_tier(), 0)
	check_near("after 4: mult 1.0", main.shard_streak_bonus_mult(), 1.0)
	check_near("after 4: timer = window", main.shard_streak_t, G.SHARD_STREAK_WINDOW)
	# 5th: tier 1 (+10%)
	check("5th pickup: base + ceil(10%)", _pickup(10), base_exp + bonus10)
	check("after 5: streak 5", main.shard_streak, 5)
	check("after 5: tier 1", main.shard_streak_tier(), 1)
	check_near("tier 1 mult 1.10", main.shard_streak_bonus_mult(), 1.10)
	check("6th pickup: still tier 1", _pickup(10), base_exp + bonus10)
	# climb to 10 (tier 2) and 15 (tier 3)
	for _i in 2:
		_pickup(10)   # 7, 8
	check("9th pickup: still tier 1", _pickup(10), base_exp + bonus10)
	check("10th pickup: tier 2 bonus", _pickup(10), base_exp + bonus20)
	check("after 10: streak 10", main.shard_streak, 10)
	check("after 10: tier 2", main.shard_streak_tier(), 2)
	check_near("tier 2 mult 1.20", main.shard_streak_bonus_mult(), 1.20)
	check("11th pickup: tier 2 bonus", _pickup(10), base_exp + bonus20)
	for _i in 3:
		_pickup(10)   # 12, 13, 14
	check("15th pickup: tier 3 bonus", _pickup(10), base_exp + bonus30)
	check("after 15: tier 3", main.shard_streak_tier(), 3)
	check_near("tier 3 mult 1.30", main.shard_streak_bonus_mult(), 1.30)
	# cap at tier 3
	for _i in 4:
		_pickup(10)   # 16..19
	check("20th pickup: capped tier 3", _pickup(10), base_exp + bonus30)
	check("after 20: streak 20", main.shard_streak, 20)
	check("after 20: best 20", main.shard_streak_best, 20)
	check("after 20: tier capped 3", main.shard_streak_tier(), 3)

	# decay: in play only, expiry resets streak
	main._decay_shard_streak(0.5)
	check_near("decay 0.5 -> timer 0.25", main.shard_streak_t, 0.25)
	check("decay 0.5 keeps streak", main.shard_streak, 20)
	main.state = "title"
	main._decay_shard_streak(0.2)
	check_near("paused: no decay", main.shard_streak_t, 0.25)
	main.state = "game"
	main._decay_shard_streak(0.25)
	check_near("expiry: timer 0", main.shard_streak_t, 0.0)
	check("expiry: streak resets 0", main.shard_streak, 0)
	check_near("expiry: mult 1.0", main.shard_streak_bonus_mult(), 1.0)
	check("after expiry: plain pickup", _pickup(10), base_exp)
	check("after expiry: streak 1", main.shard_streak, 1)
	check("best survives expiry", main.shard_streak_best, 20)

	# sweep / vacuum payouts never touch the streak
	main.shard_streak = 0
	main.shard_streak_t = 0.0
	var cs = _make_shard(main.player.position, 10)
	var before_skip: int = mt.essence
	main._collect_shard(cs, false)
	check("skip flag: plain value", mt.essence - before_skip, base_exp)
	check("skip flag: streak stays 0", main.shard_streak, 0)
	check("skip flag: timer stays 0", main.shard_streak_t, 0.0)
	_clear_shards()
	for _i in 6:
		_make_shard(Vector2(400.0, 300.0), 10)
	var before_sweep: int = mt.essence
	main._sweep_pickups()
	check("sweep 6 shards: plain total", mt.essence - before_sweep, 6 * base_exp)
	check("sweep: streak stays 0", main.shard_streak, 0)
	check("sweep: shards drained", main.shards.is_empty(), true)
	# warp vacuum guard (direct collect while warp_t > 0)
	main.warp_t = 1.0
	var before_warp: int = mt.essence
	check("warp pickup: plain value", _pickup(10), base_exp)
	check("warp pickup: streak stays 0", main.shard_streak, 0)
	main.warp_t = 0.0
	var before_warp2: int = mt.essence
	for _i in 5:
		_pickup(10)
	check("back in play: 5th shard gets tier bonus", mt.essence - before_warp2, 4 * base_exp + base_exp + bonus10)

	# start_game resets streak state
	main.shard_streak = 9
	main.shard_streak_t = 0.5
	main.shard_streak_best = 12
	main.start_game()
	_clear_tut()
	check("start_game resets streak", main.shard_streak, 0)
	check("start_game resets timer", main.shard_streak_t, 0.0)
	check("start_game resets best", main.shard_streak_best, 0)

	# ================= C. source wiring =======================================
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var mtsrc := FileAccess.get_file_as_string("res://meta.gd")
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	var esrc := FileAccess.get_file_as_string("res://essence_shard.gd")
	check("meta catalog has lodestone id", mtsrc.contains("{\"id\": \"lodestone\","), true)
	check("meta recompute reads lodestone rank", mtsrc.contains("rank_of(\"lodestone\")"), true)
	check("player has radius const", psrc.contains("const SHARD_PICKUP_RADIUS := 32.0"), true)
	check("player has shard_collect_radius()", psrc.contains("return SHARD_PICKUP_RADIUS * shard_pickup_mult"), true)
	check("shard check_collect takes radius", esrc.contains("func check_collect(p: Vector2, radius: float = 32.0) -> bool:"), true)
	check("main loop passes player radius", msrc.contains("if s.check_collect(player.position, player.shard_collect_radius()):   # #20: LODESTONE radius"), true)
	check("main sweep skips streak", msrc.contains("_collect_shard(s, false)   # #20: sweep payouts skip the streak"), true)
	check("main vacuum skips streak", msrc.contains("_collect_shard(s, false)   # #20: warp vacuum skips the streak"), true)
	check("main decays streak in play", msrc.contains("_decay_shard_streak(delta)   # #20"), true)
	check("main notes streak pickup", msrc.contains("_note_shard_pickup()"), true)
	check("main resets streak in start_game", msrc.contains("shard_streak = 0   # #20: fresh pickup streak"), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
