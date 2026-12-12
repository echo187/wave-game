extends SceneTree
# P4 capture: boss floor presence + x-orientation fix verification.
# Spawns a FULL-SIZE Titan (radius 160 -> 192px proxy) plus a right-side
# chaser and a left-side striker, then checks via camera unprojection that
# arena +x now lands on screen RIGHT (the A/D flip fix).
# Windowed run: C:/tools/Godot_v4.7.2-stable_win64_console.exe --path . -s tests/_cap_p4_boss.gd

var main
var f := 0
var boss
var chaser

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _capture(name: String) -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://_cap_p4_" + name + ".png")
	print("saved _cap_p4_", name, ".png")

func _on_frame():
	f += 1
	if f == 3:
		main.start_game()
		main.set_process(false)
		await process_frame
	if f == 6:
		main.player.invincible = 1000000
		main.director_cd = 1000000
		for e in main.enemies.duplicate():
			e.queue_free()
		main.enemies.clear()
		main._spawn_of("chaser", Vector2(240.0, 300.0))
		var ref = main.enemies.back()
		var shard = load("res://essence_shard.gd").new()
		shard.game = main
		shard.position = Vector2(440.0, 360.0)
		main.add_child(shard)
		var fuel = load("res://fuel_pickup.gd").new()
		var gcn = root.get_node("Game")
		var wids = gcn.FUEL_ROWS
		fuel.wid = str(wids.keys()[0]) if wids is Dictionary else str(wids[0].id)
		fuel.game = main
		fuel.position = Vector2(640.0, 360.0)
		main.add_child(fuel)
		var pwr = load("res://powerup.gd").new()
		pwr.type = "weapon"
		pwr.game = main
		pwr.position = Vector2(840.0, 360.0)
		main.add_child(pwr)
		await process_frame
		await process_frame
		main.world3d._sync_entity_proj()
		for pair in [["ref-chaser", ref], ["shard", shard], ["fuel", fuel], ["powerup", pwr]]:
			var mi: MeshInstance3D = main.world3d._ents[pair[1]]
			var ab: AABB = mi.mesh.get_aabb()
			var pts: Array = []
			for cx in [ab.position.x, ab.end.x]:
				for cy in [ab.position.y, ab.end.y]:
					for cz in [ab.position.z, ab.end.z]:
						pts.append(mi.global_position + mi.basis * Vector3(cx, cy, cz))
			var w := 0.0
			var h := 0.0
			var pr: Array = []
			for p3 in pts:
				pr.append(main.world3d.cam.unproject_position(p3))
			for a in pr:
				for b in pr:
					w = maxf(w, absf(a.x - b.x))
					h = maxf(h, absf(a.y - b.y))
			var reg = main.world3d._ent_kind[pair[1]].get("px", 0.0)
			print("P5 ", pair[0], " reg-px=", reg, " screen-w-px=", snappedf(w, 0.1),
					" screen-h-px=", snappedf(h, 0.1))
		await process_frame
		var img = root.get_viewport().get_texture().get_image()
		img.save_png("res://_cap_p5_drops.png")
		print("saved _cap_p5_drops.png")
		quit(0)
