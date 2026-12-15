extends SceneTree
# Level-transition loot sweep (2026-12-14 user playtest: "shards are still
# there and the powerups are also" after the boss warp). _sweep_pickups()
# must drain shards (essence banked via _collect_shard) and powerups
# (granted via _grant_powerup - the exact touch path) on the ceremony.

var main
var meta
var fails := 0
var f := 0
var done := false

func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%-46s %s" % [name, "OK" if ok else "FAIL"])

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	meta = root.get_node("Meta")
	process_frame.connect(_on_frame)

func _finish():
	if done:
		return
	done = true
	print("FAILURES: %d" % fails)
	quit(0 if fails == 0 else 1)

func _on_frame():
	f += 1
	if f == 8:
		main.start_game()
		main.state = "game"
		# --- shards: essence must be banked by the sweep
		var e0: int = meta.essence
		main.spawn_shards(Vector2(400.0, 300.0), 5, 4)
		_check("shards spawned", main.shards.size() >= 4)
		main.step_game()
		main._sweep_pickups()
		var live_shards := 0
		for s in main.shards:
			if is_instance_valid(s) and s.active:
				live_shards += 1
		_check("sweep drains every shard", live_shards == 0)
		_check("sweep banks shard essence", meta.essence > e0)
		# --- powerup: the grant path must fire (weapon_powerup rises)
		var wp0: float = main.player.weapon_powerup
		var pu = main._spawn_drop("weapon", Vector2(420.0, 300.0))
		_check("powerup spawned", pu.active and main.powerups.has(pu))
		main._sweep_pickups()
		_check("sweep grants the powerup", not main.powerups.has(pu))
		_check("weapon grant applied", main.player.weapon_powerup > wp0)
		# --- fuel cells: every boss kill rains 12 of them; the sweep must bank
		# them too (2026-12-14 playtest: fuel rained into the next level)
		var wid: String = root.get_node("Game").BOSS_WEAPONS.keys()[0]
		var fc0: int = meta.fuel_count(wid)
		main.spawn_fuel_drop(Vector2(440.0, 300.0), wid, 3)
		_check("fuel spawned", main.fuel_pickups.size() >= 3)
		main._sweep_pickups()
		_check("sweep drains every fuel cell", main.fuel_pickups.is_empty())
		_check("sweep banks the fuel", meta.fuel_count(wid) > fc0)
		# --- shards ride the floor scroll (2026-12-14): they drift left with the
		# world at the powerup rate instead of hovering in place. Dismiss any
		# tutorial card first - a showing card legitimately freezes step_game.
		main.tut_queue.clear()
		main.tut_show = ""
		main.spawn_shards(Vector2(900.0, 300.0), 5, 1)
		var sh2 = main.shards[main.shards.size() - 1]
		var sx0: float = sh2.position.x
		for _i in 30:
			main.step_game()
		_check("shard rides the floor scroll", sh2.position.x < sx0 - 50.0)
		# --- singularity unfolds at the SHIP, not the grab point
		var pu3 = main._spawn_drop("hole", Vector2(60.0, 60.0))
		var bh0: int = main.blackholes.size()
		main._grant_powerup(pu3)
		var bh = main.blackholes[main.blackholes.size() - 1] if main.blackholes.size() > bh0 else null
		_check("singularity spawned", bh != null)
		_check("singularity anchors at the ship", bh != null and bh.position == main.player.position)
		main.tut_queue.clear()
		main.tut_show = ""
		# --- phase 2: the vacuum must absorb DURING the blackout (2026-12-14
		# user: "absorbed during the black hole sequence, not after") - shards
		# far from the ship must stream in and bank while warp_t is STILL > 0
		main.warp_t = 3.4
		main.warp_pos_done = false
		var e1: int = meta.essence
		main.spawn_shards(Vector2(60.0, 60.0), 5, 3)
		# ship reset must NOT fire while the iris is still opening (act 1):
		# the ship is on-screen, so it stays where it is
		main.player.position = Vector2(700.0, 300.0)
		main.step_game()
		_check("no ship snap before blackout", main.player.position == Vector2(700.0, 300.0))
		# step until the iris has closed (act 2) - the one-shot reset must land there
		while main.warp_t > 3.4 * 0.58 and not main.warp_pos_done:
			main.step_game()
		_check("ship resets during blackout", main.warp_pos_done and main.player.position.x == 220.0)
		var steps := 0
		while not main.shards.is_empty() and main.warp_t > 0.0 and steps < 300:
			main.step_game()
			steps += 1
		_check("vacuum absorbs during warp", main.shards.is_empty() and main.warp_t > 0.0)
		_check("vacuum banks the essence", meta.essence > e1)
		_finish()
	if f > 60:
		_finish()
