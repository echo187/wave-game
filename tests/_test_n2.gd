extends SceneTree
# N2 (boss <-> enemy cycle) verification:
#   1. director pure logic: fallen_ok level/empty gates, pick_fallen range +
#      empty-registry safety, should_promote once-latch + threshold
#   2. main state: fallen_bosses registry starts empty; _mark_fallen appends,
#      dedupes and rejects junk indices
#   3. spawn path: "fallen" builds the RIGHT boss archetype as an elite
#      (elite=true, radius 46, hp/max_hp synced), with and without an index
#   4. promotion math: _promote_elite scales max_hp x1.6, full-heals, doubles
#      shard_base, latches via node meta; fresh enemies carry no latch
#   5. persistence: _capture carries the registry; _apply is junk-tolerant
#      (floats ok, strings/out-of-range dropped, dupes deduped) and a missing
#      key reads as nobody fallen (pre-N2 saves)
# Run: "C:/Tools/Godot_v4.7.2-stable_win64_console.exe" --headless --path . \
#      -s tests/_test_n2.gd

var fails := 0
var f := 0
var main
var sd   # spawn_director brain
var mt   # Meta autoload
var g    # Game autoload
var BB   # boss_base.gd, loaded at runtime (autoload-dependent class_name)

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-52s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	mt = root.get_node("Meta")
	g = root.get_node("Game")
	BB = load("res://boss_base.gd")
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 2:
		run_checks()
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)

func run_checks() -> void:
	sd = main.spawn_dir

	# --- 1. director pure logic ---
	check("constants: FALLEN_MIN_LEVEL", sd.FALLEN_MIN_LEVEL, 6)
	check("constants: PROMOTE_AFTER", sd.PROMOTE_AFTER, 18.0)
	check("constants: PROMOTE_HP_MULT", sd.PROMOTE_HP_MULT, 1.6)
	check("fallen_ok: too early", sd.fallen_ok(5, [0]), false)
	check("fallen_ok: nobody fallen", sd.fallen_ok(9, []), false)
	check("fallen_ok: level 6 + fallen", sd.fallen_ok(6, [0]), true)
	check("fallen_ok: deep run", sd.fallen_ok(30, [3]), true)
	check("pick_fallen: empty -> -1", sd.pick_fallen([], 0.5), -1)
	check("pick_fallen: r=0 first (index)", sd.pick_fallen([2, 5], 0.0), 0)
	check("pick_fallen: r~1 last (index)", sd.pick_fallen([2, 5], 0.999), 1)
	check("pick_fallen: single (index)", sd.pick_fallen([4], 0.5), 0)
	check("should_promote: under threshold", sd.should_promote(17.9, false), false)
	check("should_promote: at threshold", sd.should_promote(18.0, false), true)
	check("should_promote: already promoted", sd.should_promote(99.0, true), false)
	check("should_promote: fresh", sd.should_promote(0.0, false), false)

	# --- 2. registry state + _mark_fallen ---
	check("registry starts empty", main.fallen_bosses.size(), 0)
	main._mark_fallen(3)
	check("mark 3", str(main.fallen_bosses), "[3]")
	main._mark_fallen(3)
	check("mark 3 again dedupes", main.fallen_bosses.size(), 1)
	main._mark_fallen(8)
	main._mark_fallen(-1)
	check("out-of-range rejected", str(main.fallen_bosses), "[3]")
	main._mark_fallen(1)
	check("order preserved", str(main.fallen_bosses), "[3, 1]")

	# --- 3. spawn path (needs a live player: start the run) ---
	main.start_game()
	check("player alive after start_game", main.player != null, true)
	main.fallen_bosses = [3, 1]  # start_game() cleared the registry; re-arm for the spawn section
	main.level = 7
	main._spawn_of("fallen", Vector2(400.0, 300.0), 2)
	var e = main.enemies[main.enemies.size() - 1]
	check_true("fallen carries boss identity", e.get("boss_name") != null and e.get("elite") == true)
	check("fallen elite flag", e.elite, true)
	check("fallen radius", e.radius, 46.0)
	check("fallen hp synced", e.max_hp, e.hp)
	check("fallen base hp = (14+lvl*2)*8 (pre-mult)", int(float(e.max_hp) / maxf(1.0, g.total_mult("enemy_hp"))), int(ceil((14.0 + 7 * 2.0) * 8.0)))  # BALANCE2
	check("fallen game ref", e.game == main, true)
	check("fallen keeps its boss name", e.boss_name != "", true)
	check("registry untouched by spawn", str(main.fallen_bosses), "[3, 1]")
	# random fallback (no index) still builds SOME boss
	main._spawn_of("fallen", Vector2(500.0, 300.0), -1)
	var e2 = main.enemies[main.enemies.size() - 1]
	check_true("fallen fallback carries boss identity", e2.get("boss_name") != null and e2.elite)

	# --- 4. promotion math ---
	check("fresh enemy: no latch", e.has_meta("promoted"), false)
	var ch = main.enemies[0]
	var hp0 := int(ch.max_hp)
	var sb0 := int(ch.get("shard_base")) if ch.get("shard_base") != null else -1
	main._promote_elite(ch)
	check("promoted: max_hp x1.6", ch.max_hp, int(ceil(float(hp0) * 1.6)))
	check("promoted: full heal", ch.hp, ch.max_hp)
	check("promoted: latch set", ch.has_meta("promoted"), true)
	if sb0 >= 0:
		check("promoted: shards doubled", int(ch.shard_base), sb0 * 2)
	else:
		print("%-52s (no shard_base on this archetype - skipped)" % "promoted: shards doubled")

	# --- 5. persistence round-trip (in-memory; no files touched) ---
	main.fallen_bosses = [3, 1]
	var snap: Dictionary = mt._capture(main)
	check("capture carries registry", str(snap["fallen_bosses"]), "[3, 1]")
	# junk: float ok (JSON), string dropped, out-of-range dropped, dupes deduped
	mt._apply({"fallen_bosses": [3.0, "x", 9, -1, 3, 1]}, main)
	check("apply filters junk", str(main.fallen_bosses), "[3, 1]")
	# pre-N2 save (key missing) reads as nobody fallen
	mt._apply({"score": 10}, main)
	check("missing key -> empty", main.fallen_bosses.size(), 0)
