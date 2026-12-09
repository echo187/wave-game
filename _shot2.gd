extends Node
var main

func _ready() -> void:
	main = get_node("Main")
	await get_tree().process_frame
	main.start_game()
	var p = main.player
	p.invincible = 999999
	# new platonic drops in a row
	var types := ["health", "energy", "stamina"]
	for i in types.size():
		var pu := PowerUp.new()
		pu.type = types[i]
		main.add_child(pu)
		main.powerups.append(pu)
		pu.position = Vector2(360.0 + i * 130.0, 520.0)
	# classic drops for comparison
	var classic := ["weapon", "shield", "speed", "xp"]
	for i in classic.size():
		var pu := PowerUp.new()
		pu.type = classic[i]
		main.add_child(pu)
		main.powerups.append(pu)
		pu.position = Vector2(200.0 + i * 150.0, 660.0)
	for _i in 15:
		await get_tree().process_frame
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png("res://_shot_new_drops.png")
	print("SHOT SAVED")
	get_tree().quit()
