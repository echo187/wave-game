extends SceneTree
# G1.6 sacred-ring capture: for each boss, force fight state and snap the
# sigil rings, force telegraph for the flare snap, then kill and snap the
# outward ring burst. Old bosses are parked off-screen instead of freed.

var main
var f := 0
var wait := 0
var idx := 0
var stage := 0
var scripts := ["res://boss.gd", "res://boss_merkaba.gd", "res://boss_aegis.gd"]
var names := ["solstice", "merkaba", "aegis"]

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _snap(n: String):
	root.get_viewport().get_texture().get_image().save_png("res://" + n)
	print("SNAP ", n)

func _on_frame():
	f += 1
	if f == 3:
		main.start_game()
		stage = 1
		wait = 8
		return
	if stage == 0:
		return
	wait -= 1
	if wait > 0:
		return
	match stage:
		1:
			var b = load(scripts[idx]).new()
			b.game = main
			main.boss_count = 0
			main.boss = b
			main.add_world(b)
			b.setup(main.player.level)
			b.position = Vector2(640.0, 240.0)
			stage = 2
			wait = 30
		2:
			var b2 = main.boss
			if b2 != null and is_instance_valid(b2):
				b2.state = "fight"
				b2.position = Vector2(640.0, 240.0)
			_snap("_g16_%s_fight.png" % names[idx])
			stage = 3
			wait = 8
		3:
			var b3 = main.boss
			if b3 != null and is_instance_valid(b3):
				b3.state = "telegraph"
			_snap("_g16_%s_tele.png" % names[idx])
			var b4 = main.boss
			if b4 != null and is_instance_valid(b4):
				b4.hp = 1
				b4.check_hit(b4.position, 99999)
			stage = 4
			wait = 25
		4:
			_snap("_g16_%s_death.png" % names[idx])
			var old = main.boss
			if old != null and is_instance_valid(old):
				old.position = Vector2(-5000.0, -5000.0)
			idx += 1
			if idx >= scripts.size():
				quit()
				return
			stage = 1
			wait = 10
