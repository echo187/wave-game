extends SceneTree
# G3.7 verification: all three bosses with the shared 3-D sigil rig.
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap16.gd

var main
var f := 0
var stage := 0

const BOSSES := [
	["res://boss_aegis.gd", "_g37_aegis.png"],
	["res://boss_merkaba.gd", "_g37_merkaba.png"],
	["res://boss.gd", "_g37_solstice.png"],
]

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 10:
		main.start_game()
	if f >= 30 and (f - 30) % 60 == 0:
		if stage >= BOSSES.size():
			quit()
			return
		if main.boss != null and is_instance_valid(main.boss):
			main.boss.queue_free()
		var b = load(BOSSES[stage][0]).new()
		b.game = main
		main.add_world(b)
		b.setup(1)
		main.boss = b
		b.position = Game.CENTER + Vector2(120, 0)
		b.state = "fight"
		stage += 1
	if f >= 60 and (f - 60) % 60 == 0:
		var idx := (f - 60) / 60
		if idx < BOSSES.size() and main.boss != null and is_instance_valid(main.boss):
			root.get_viewport().get_texture().get_image().save_png("res://" + BOSSES[idx][1])
			print("SNAP ", BOSSES[idx][1])
