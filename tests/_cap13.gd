extends SceneTree
# G3.2 triage: one of every enemy type at known spots + shards + drops,
# full entity/proxy census, snap. Run:
#   timeout 120 "C:/tools/Godot_v4.7.2-stable_win64.exe" --path . -s tests/_cap13.gd
var main
var f := 0

func _nm(n) -> String:
	var s = n.get_script()
	if s != null:
		return str(s.resource_path.get_file())
	return n.get_class()

func _initialize():
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _census(tag: String):
	print("=== CENSUS ", tag, " ===")
	print("player pos=", main.player.position, " wpn=", main.player.weapon_level,
		" col=", main.player.ship_color(), " has3d=", main.world3d.has_entity(main.player))
	var b = main.boss
	if b != null and is_instance_valid(b):
		print("BOSS ", _nm(b), " pos=", b.position, " state=", b.get("state"),
			" has3d=", main.world3d.has_entity(b), " kind=", main.world3d._ent_kind.get(b, {}))
	else:
		print("BOSS none")
	print("cam pos=", main.cam.position, " zoom=", main.cam.zoom)
	for an in ["enemies", "shards", "powerups", "bullets", "particles", "enemy_bullets"]:
		var arr = main.get(an)
		if arr == null:
			continue
		var line := ""
		for n in arr:
			line += _nm(n) + "@" + str(n.position) + " "
		print(an + "(" + str(arr.size()) + "): " + line)
	print("=== PROXIES ===")
	for n in main.world3d._ents.keys():
		var k = main.world3d._ent_kind.get(n, {})
		print("  proxy ", _nm(n), " kind=", k.get("kind"), " px=", k.get("px"), " pos=", n.position)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
	if f == 40:
		main.level = 3
		main.score = 170
		var spots := {
			"chaser": Vector2(main.player.position.x + 130, main.player.position.y - 20),
			"mine": Vector2(Game.WIDTH * 0.55, Game.HEIGHT * 0.70),
			"dart": Vector2(Game.WIDTH * 0.62, Game.HEIGHT * 0.35),
			"spinner": Vector2(Game.WIDTH * 0.70, Game.HEIGHT * 0.55),
			"nova": Vector2(Game.WIDTH * 0.82, Game.HEIGHT * 0.72),
			"golem": Vector2(Game.WIDTH * 0.38, Game.HEIGHT * 0.80),
			"wall": Vector2(Game.WIDTH * 0.90, Game.HEIGHT * 0.30),
		}
		for kind in spots:
			main._spawn_of(kind)
			var e = main.enemies.back()
			e.position = spots[kind]
		for i in range(8):
			main.spawn_shard(Vector2(Game.WIDTH * 0.68 + (i % 4) * 34, Game.HEIGHT * 0.42 + (i / 4) * 30), 3)
		main._spawn_drop("shield", Vector2(Game.WIDTH * 0.30, Game.HEIGHT * 0.30))
	if f == 45:
		# G3.3b: one of every bullet type + an enemy orb + every drop type,
		# spawned 3 frames before the census so all proxies are mid-flight
		var by: float = Game.HEIGHT * 0.55
		for i in range(6):
			var t: String = ["normal", "spread", "hyper", "twin_fang", "nova_burst", "homing_lance"][i]
			main.add_bullet(Vector2(Game.WIDTH * 0.20 + i * Game.WIDTH * 0.045, by), 0.0, t)
		main.fire_charge()
		main.spawn_enemy_bullet(Vector2(Game.WIDTH * 0.50, Game.HEIGHT * 0.20), Vector2(-6.0, 2.0), 0.0)
		var drops := {
			"weapon": Vector2(Game.WIDTH * 0.25, Game.HEIGHT * 0.55),
			"health": Vector2(Game.WIDTH * 0.35, Game.HEIGHT * 0.15),
			"energy": Vector2(Game.WIDTH * 0.45, Game.HEIGHT * 0.85),
			"stamina": Vector2(Game.WIDTH * 0.55, Game.HEIGHT * 0.12),
			"invincible": Vector2(Game.WIDTH * 0.15, Game.HEIGHT * 0.75),
			"speed": Vector2(Game.WIDTH * 0.75, Game.HEIGHT * 0.15),
			"xp": Vector2(Game.WIDTH * 0.60, Game.HEIGHT * 0.62),
		}
		for dt in drops:
			main._spawn_drop(dt, drops[dt])
	if f == 50:
		main.score = 9999  # force the Solstice boss (next_boss_score = 600)
		# G3.2b: park the mouse so the ship's facing is non-zero and we can
		# verify the 3-D aim fix. Cursor at bottom-right of the arena.
		main.player.mouse_aim = true
		main.player.aim_point = main.player.position + Vector2(120, 80)  # down-right
		print("aim set: mouse_aim=true aim_point=", main.player.aim_point)
	if f == 95:
		if main.boss != null and is_instance_valid(main.boss):
			main.boss.position = Vector2(Game.WIDTH * 0.62, Game.HEIGHT * 0.50)
			main.boss.state = "fight"
			print("boss placed: ", _nm(main.boss))
	if f == 48:
		# census BEFORE the f50 boss trigger: the boss entrance clears the field
		_census("t48")
		root.get_viewport().get_texture().get_image().save_png("res://_g32_a.png")
		print("SNAP _g32_a.png")
	if f == 135:
		_census("t135")
		root.get_viewport().get_texture().get_image().save_png("res://_g32_b.png")
		print("SNAP _g32_b.png")
		quit()
