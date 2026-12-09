extends SceneTree
# G1.1 depth-staging capture: print the stage curve, register two icos
# (horizon vs camera) + a shard row into the REAL game arrays so update()
# runs, assert the resulting scale/alpha, then snap.
# NOTE: no top-level refs to game classes (Fx3d/Game) - in --script mode the
# script compiles before autoloads register, poisoning the dependency cache.

var main
var f := 0
var icos: Array = []

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 4:
		main.start_game()
	if f == 8:
		var fx = load("res://fx3d.gd")
		print("STAGE curve:")
		for y in [60.0, 200.0, 336.0, 500.0, 700.0, 780.0]:
			var s = fx.stage(y)
			print("  y=", y, " scale=", snappedf(s.x, 0.001), " haze=", snappedf(s.y, 0.001))
		for cfg in [[560.0, 130.0], [560.0, 700.0]]:
			var ic = load("res://ico_spinner.gd").new()
			ic.game = main
			ic.base_y = cfg[1]
			main.add_world(ic)
			ic.position = Vector2(cfg[0], cfg[1])
			main.enemies.append(ic)
			icos.append(ic)
		for i in 4:
			var sh = load("res://essence_shard.gd").new()
			sh.position = Vector2(180.0 + 90.0 * i, 640.0)
			main.add_world(sh)
			main.shards.append(sh)
		var eb = load("res://enemy_bullet.gd").new()
		eb.position = Vector2(500.0, 620.0)
		eb.vel = Vector2(0.0, 6.0)
		main.add_world(eb)
		main.enemy_bullets.append(eb)
	if f == 24:
		for i in icos.size():
			var ic = icos[i]
			if ic == null or not is_instance_valid(ic):
				continue
			print("ICO[", i, "] y=", snappedf(ic.position.y, 1.0), " scale=", snappedf(ic.scale.x, 0.001), " alpha=", snappedf(ic.modulate.a, 0.001), " df=", snappedf(ic.df, 0.001))
		for sh in main.shards:
			if sh != null and is_instance_valid(sh):
				print("SHARD y=", snappedf(sh.position.y, 1.0), " scale=", snappedf(sh.scale.x, 0.001), " alpha=", snappedf(sh.modulate.a, 0.001))
				break
		for eb in main.enemy_bullets:
			if eb != null and is_instance_valid(eb):
				print("BULLET y=", snappedf(eb.position.y, 1.0), " scale=", snappedf(eb.scale.x, 0.001))
				break
	if f == 34:
		root.get_viewport().get_texture().get_image().save_png("res://_g11_stage.png")
		print("SNAP _g11_stage.png")
		quit()
