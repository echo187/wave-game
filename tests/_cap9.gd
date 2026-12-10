extends SceneTree
# G2-batch verification: 16:9 menu, powerup solids (spike clamp), boss sigils
# in 3-D. Windowed run: Godot --path . -s tests/_cap9.gd

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 15:
		root.get_viewport().get_texture().get_image().save_png("res://_g2b_menu.png")
		print("SNAP _g2b_menu.png")
	if f == 20:
		main.start_game()
	if f == 30:
		# cluster of powerups near the player: rotation-spike watch
		main._spawn_drop("speed", main.player.position + Vector2(150, -40))
		main._spawn_drop("shield", main.player.position + Vector2(-160, 60))
		main._spawn_drop("weapon", main.player.position + Vector2(40, 140))
	if f == 40:
		main.score = 9999   # force the boss trigger next frame
	if f == 120:
		root.get_viewport().get_texture().get_image().save_png("res://_g2b_powerups.png")
		print("SNAP _g2b_powerups.png")
	# teleport the boss into frame + force fight state so the sigil rings
	# (drawn only when active/fighting) are on-screen for the snap
	if f == 150 and main.boss != null:
		main.boss.position = Game.CENTER + Vector2(120, 0)
		main.boss.state = "fight"
	# two frames far apart so the counter-rotation is visible
	if f > 150 and main.boss != null and main.boss.active:
		var n: int = get_meta("shots", 0)
		set_meta("shots", n + 1)
		if n == 40:
			root.get_viewport().get_texture().get_image().save_png("res://_g2b_boss.png")
			print("SNAP _g2b_boss.png")
		if n == 120:
			root.get_viewport().get_texture().get_image().save_png("res://_g2b_boss2.png")
			print("SNAP _g2b_boss2.png")
			quit()
