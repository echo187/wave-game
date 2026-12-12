extends SceneTree
# R6.5 charge-shot FX capture: wind-up motes + full-charge pulse, then the
# fire_charge launch flash. Windowed run:
#   C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap27_chargefx.gd
var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 20:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 24:
		main.player.charging = true
	if f == 82:
		root.get_viewport().get_texture().get_image().save_png("res://_cap27_wind.png")
		print("SNAP windup")
		var pl = main.player
		var near := 0
		for p in main.particles:
			if is_instance_valid(p) and p.life > 0 and p.position.distance_to(pl.position) < 60.0:
				near += 1
		print("DBG charge=", pl.charge, " particles=", main.particles.size(), " near=", near,
				" fx_tick=", pl.fx_tick if "fx_tick" in pl else -1)
		var w3 = main.world3d
		print("DBG disc_inst=", w3._pm_disc.multimesh.visible_instance_count
				if w3 and w3._pm_disc else "nodisc", " particle_src=",
				w3.particle_src.size() if w3 else -1)
		for p in main.particles:
			if is_instance_valid(p) and p.life > 0 and p.size == 4.0:
				print("  mote life=", p.life, " rel=", (p.position - pl.position).round(),
						" vel=", p.vel, " aim=", p.aim_dir)
	if f == 84:
		main.fire_charge()
	if f == 88:
		root.get_viewport().get_texture().get_image().save_png("res://_cap27_fire.png")
		print("SNAP fire")
	if f == 90:
		quit(0)
