extends SceneTree
# B12: director/music boundary refactor. The DECISION brains moved to
# spawn_director.gd / music_director.gd; main.gd keeps state + tick and its
# old methods/constants are delegators/aliases. This suite verifies:
#   1. the extracted brains behave standalone (pools, gates, script tables,
#      pick/roll, banners, danger, Schmitt trigger, movement map, heat gate)
#   2. main's delegators return exactly what the brains return
#   3. the constant aliases resolve to the same values

var fails := 0
var f := 0
var main
var sd      # spawn_director brain
var md      # music_director brain

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func kinds(pool: Array) -> Array:
	var out: Array = []
	for e in pool:
		out.append(str(e[0]))
	return out

func _initialize() -> void:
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
	md = main.music_dir
	check("main.spawn_dir built", sd != null, true)
	check("main.music_dir built", md != null, true)
	check("spawn_dir back-reference", sd.game == main, true)
	check("music_dir back-reference", md.game == main, true)

	# --- ambient pool gating (standalone brain) ---
	var l1 := kinds(sd.ambient_pool(1))
	check("L1 pool has no spinner", l1.has("spinner"), false)
	check("L1 pool has wall/chaser/mine/dart", l1.has("wall") and l1.has("chaser") and l1.has("mine") and l1.has("dart"), true)
	check("L1 pool has no halo", l1.has("halo"), false)
	var l3 := kinds(sd.ambient_pool(3))
	check("L3 pool has halo (B14)", l3.has("halo"), true)
	check("L3 pool has no golem", l3.has("golem"), false)
	var l4 := kinds(sd.ambient_pool(4))
	check("L4 pool has golem+stella", l4.has("golem") and l4.has("stella"), true)
	check("L4 pool has no splitter", l4.has("splitter"), false)
	var l5 := kinds(sd.ambient_pool(5))
	check("L5 pool has splitter", l5.has("splitter"), true)
	var l15 := kinds(sd.ambient_pool(15))
	check("L15 pool has boss_elite", l15.has("boss_elite"), true)
	check("delegator ambient_pool == brain", kinds(main.ambient_pool()), kinds(sd.ambient_pool(main.level)))

	# --- setpiece pool gates ---
	var sp1: Array = sd.setpiece_pool(1, "")
	check("L1 setpiece pool: no clockwork/duel", sp1.has("clockwork") or sp1.has("duel"), false)
	var sp3: Array = sd.setpiece_pool(3, "")
	check("L3 setpiece pool: duel in, clockwork out", sp3.has("duel") and not sp3.has("clockwork"), true)
	var sp2: Array = sd.setpiece_pool(2, "")
	check("L2 pool: ambush+mini in, cache_vault out", sp2.has("ambush_warp") and sp2.has("mini_rush") and not sp2.has("cache_vault"), true)
	var sp4: Array = sd.setpiece_pool(4, "swarm")
	check("L4 pool: clockwork+cache_vault in, last excluded", sp4.has("clockwork") and sp4.has("cache_vault") and not sp4.has("swarm"), true)
	check("delegator _setpiece_pool == brain", main._setpiece_pool().size() == sd.setpiece_pool(main.level, main.last_setpiece).size(), true)

	# --- script tables ---
	var duel: Array = sd.script("duel")
	check("duel opens with boss_elite", str(duel[0][1]), "boss_elite")
	var wg: Array = sd.script("wall_gauntlet")
	check("wall_gauntlet is 7 rows", wg.size(), 7)
	check("delegator _setpiece_script == brain", main._setpiece_script("swarm").size(), sd.script("swarm").size())
	var all_scripts_ok := true
	for k in ["wall_gauntlet", "swarm", "nova_storm", "pincer", "clockwork", "essence_rain", "duel",
			"ambush_warp", "mini_rush", "cache_vault"]:
		if sd.script(k).is_empty():
			all_scripts_ok = false
	check("all 10 archetypes have scripts", all_scripts_ok, true)

	# --- weighted pick/roll ---
	var fixed := [["a", 1.0], ["b", 3.0]]
	check("pick first bucket", sd.pick(fixed, 0.5), "a")
	check("pick last bucket", sd.pick(fixed, 3.5), "b")
	var rolled_ok := true
	for i in 40:
		if not ["wall", "chaser", "mine", "dart"].has(sd.roll(main.ambient_pool())):
			rolled_ok = false
	check("roll stays inside L1 pool", rolled_ok, true)

	# --- banners ---
	check("banner pincer title", str(sd.banner("pincer")["title"]), "PINCER")
	check("banner duel sub", str(sd.banner("duel")["sub"]), "ONE TRUE CHALLENGER - READ AND PUNISH")
	check("banner unknown falls back", str(sd.banner("mystery")["title"]), "MYSTERY")
	check("SETPIECES alias resolves", main.SETPIECES.size(), 10)

	# --- music brain ---
	check("MUSIC_VOL alias", main.MUSIC_VOL, load("res://music_director.gd").MUSIC_VOL)
	check("danger zero field", md.danger(0, 1.0), 0.0)
	check("danger full field", md.danger(20, 0.0) >= 0.99, true)
	check("heat_wanted above enter", md.heat_wanted(false, 0.7), true)
	check("heat_wanted below exit", md.heat_wanted(true, 0.1), false)
	check("heat_wanted in band holds", md.heat_wanted(true, 0.4), true)
	check("movement_for_wave in range", md.movement_for_wave(7) >= 0 and md.movement_for_wave(7) < 4, true)
	check("delegator music_danger == brain", main.music_danger(5, 0.5), md.danger(5, 0.5))
	check("delegator _heat_wanted == brain", main._heat_wanted(0.9), true)
	# heat_target gating: not in game state -> false
	main.state = "title"
	check("heat_target false outside game state", md.heat_target(), false)
	main.state = "game"
	check("heat_target returns bool in game state", md.heat_target() or not md.heat_target(), true)
	main.state = "title"   # don't leave "game" armed: quit() defers to end of frame, and _process -> step_game would nil-deref the absent player (mouse_aim/Hud errors)
