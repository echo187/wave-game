extends Node
var main
func _ready() -> void:
	main = get_tree().root.get_node("Main")
	await get_tree().process_frame
	main.start_game()
	for e in main.enemies.duplicate(): e.queue_free()
	main.enemies.clear()
	for b in main.bullets.duplicate(): b.queue_free()
	main.bullets.clear()
	await get_tree().process_frame
	var d := OctaDart.new()
	main.add_child(d)
	main.enemies.append(d)
	d.setup(1)
	d.position = Vector2(500, 300)
	var b := Projectile.new()
	b.vel = Vector2(1, 0)
	b.position = Vector2(500, 300)
	main.add_child(b)
	main.bullets.append(b)
	print("before: state=", main.state, " enemies=", main.enemies.size(), " d.hp=", d.hp, " d.pos=", d.position)
	main.step_game()
	print("after1: d.active=", d.active, " d.hp=", d.hp, " bullets=", main.bullets.size(), " shards=", main.shards.size(), " score=", main.score)
	get_tree().quit()
