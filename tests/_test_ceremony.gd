extends SceneTree
# Wave-ceremony gate test (2026-12-14): the warp ceremony fires ONLY when the
# last boss of a duo falls, and when it does it nukes the field + re-centers
# the player. Headless; drives main via natural fixed steps.

var main
var fails := 0
var f := 0
var reset_checked := false

func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%-44s %s" % [name, "OK" if ok else "FAIL"])

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_tutorial = false  # sim suite: TUT cards freeze step_game (main.gd:3897)
	process_frame.connect(_on_frame)

func _mk_boss(idx: int, x: float):
	var b = main._make_boss(idx)
	b.game = main
	main.add_world(b)
	b.setup(main.player.level)
	b.cycle_idx = idx
	b.position = Vector2(x, 300.0)
	return b

func _on_frame():
	f += 1
	if f == 10:
		main.start_game()
		main.tut_show = ""      # start_game() re-arms TUT_ASK unconditionally
		main.tut_queue.clear()
		main.state = "game"
		main.director_cd = 100000000
		main.player.invuln = 100000
		# stock the field: ships for the ceremony nuke to eat
		for i in range(4):
			var e = load("res://triangle_chaser.gd").new()
			main.add_world(e)
			main.enemies.append(e)
			e.position = Vector2(500.0 + i * 80.0, 200.0)
		main.boss = _mk_boss(0, 800.0)
		main.boss2 = _mk_boss(1, 900.0)
		return
	if f == 14:
		# kill the PRIMARY first; park the player away from center so the
		# re-center check can't pass by accident
		main.player.position = Vector2(300.0, 600.0)
		main.boss.active = false
		return
	if f == 22:
		_check("duo: warp stays off", main.warp_t <= 0.0 and main.warp_banner_done)
		_check("duo: field untouched", main.enemies.size() == 4)
		_check("duo: player NOT moved", main.player.position.distance_to(Game.CENTER) > 100.0)
		_check("duo: second boss alive", main.boss2 != null)
		# now the second boss falls: ceremony must fire
		main.boss2.active = false
		return
	if f == 40:
		_check("last kill: warp starts", main.warp_t > 0.0)
		_check("last kill: banner queued", not main.warp_banner_done)
		_check("field nuked", main.enemies.size() == 0)
		_check("enemy fire nuked", main.enemy_bullets.size() == 0)
		# 2026-12-14 (user playtest): the reset is gated behind the blackout -
		# the ship is STILL ON-SCREEN while the iris opens, so it must NOT
		# teleport there (it was parked at 300,600 at f==14).
		_check("no snap while iris opens", main.player.position.distance_to(
				Vector2(300.0, 600.0)) < 2.0)
		_check("player invulnerable thru fade", main.player.invuln > 0)
		return
	# the moment the iris closes, the one-shot reset must land the ship on spawn
	if not reset_checked and main.warp_pos_done and main.warp_t > 0.0:
		reset_checked = true
		_check("ship resets during blackout", main.player.position.distance_to(
				Vector2(main.PLAYER_SPAWN_X, Game.HEIGHT * 0.5)) < 6.0)
	# wait for the blackout to end, then confirm the ship stayed put
	if f > 100 and main.warp_t <= 0.0:
		_check("reset fired", reset_checked)
		_check("ship at spawn after warp", main.player.position.distance_to(
				Vector2(main.PLAYER_SPAWN_X, Game.HEIGHT * 0.5)) < 6.0)
		_check("warp over", true)
		print("FAILURES: %d" % fails)
		quit(1 if fails > 0 else 0)
	if f > 900:
		print("TIMEOUT")
		quit(1)
