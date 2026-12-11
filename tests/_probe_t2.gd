extends SceneTree
# probe: why does T2 find no shard after the spinner dies?
var f := 0
var main
var sp

func bullet(pos: Vector2) -> void:
	var b = load("res://projectile.gd").new()
	b.vel = Vector2(1, 0)
	b.position = pos
	main.add_child(b)
	main.bullets.append(b)

func _initialize() -> void:
	var scene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _step() -> void:
	main.step_game()

func _on_frame() -> void:
	f += 1
	if f == 1:
		main.start_game()
	if f == 2:
		main.set_process(false)
		for e in main.enemies.duplicate(): e.queue_free()
		main.enemies.clear()
		for b in main.bullets.duplicate(): b.queue_free()
		main.bullets.clear()
		for s in main.shards: s.queue_free()
		main.shards.clear()
		main._spawn_of("spinner", Vector2(500, 400))
		sp = main.enemies[main.enemies.size() - 1]
		print("spinner at ", sp.position, " hp=", sp.hp)
	if f == 3:
		bullet(sp.position)
		_step()
		print("after hit1: hp=", sp.hp if is_instance_valid(sp) else "<dead>", " spinner_pos=", sp.position if is_instance_valid(sp) else "-")
	if f == 4:
		if is_instance_valid(sp):
			bullet(sp.position)
		_step()
		print("after hit2: spinner valid=", is_instance_valid(sp), " in enemies=", main.enemies.has(sp))
		print("shards now: ", main.shards.size())
		for s in main.shards:
			print("  shard at ", s.position, " value=", s.value, " vel=", s.vel, " dist_to_500_400=", s.position.distance_to(Vector2(500,400)))
		quit(0)
