extends SceneTree
# P10 capture: LATE-frame check of background (dome+stars) vs floor apron.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap30_bg.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _ray_floor_hit(cam: Camera3D, uv: Vector2) -> String:
	# Cast the camera ray through screen uv (0..1, y down) and find where it
	# crosses the y=0 floor plane (if it does within the dome).
	var from := cam.project_ray_origin(Vector2(uv.x, uv.y) * Vector2(1024, 576))
	var dir := cam.project_ray_normal(Vector2(uv.x, uv.y) * Vector2(1024, 576))
	if dir.y >= -0.0001:
		return "sky"
	var t := -from.y / dir.y
	var p := from + dir * t
	if t > 500.0:
		return "sky(>500)"
	return "floor@z=%.1f t=%.1f" % [p.z, t]

func _on_frame():
	f += 1
	if f == 30:
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
	if f == 300:
		var cam: Camera3D = main.world3d.cam
		print("CAM pos=", cam.global_position, " fwd=", -cam.global_transform.basis.z)
		for uv in [Vector2(0.5, 0.0), Vector2(0.5, 0.15), Vector2(0.5, 0.3), Vector2(0.0, 0.5), Vector2(1.0, 0.5)]:
			print("RAY uv=", uv, " -> ", _ray_floor_hit(cam, uv))
		root.get_viewport().get_texture().get_image().save_png("res://_cap30_bg.png")
		print("SNAP p10_bg")
		for mp in [main.music_player, main.music_player_b, main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	if f == 302:
		quit()
	await process_frame
