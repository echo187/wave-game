extends SceneTree
# B8 game-over screen capture: run deltas + "N NEW" + NEW HIGH SCORE row.
# _game_over writes the autosave, so all user://*.save files are snapshotted
# and restored (exact-state rule). Windowed run:
#   C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap29_gameover.gd
var main
var rec
var f := 0
var backups := []

func _write(path: String, text: String) -> void:
	var fr := FileAccess.open(path, FileAccess.WRITE)
	fr.store_string(text)
	fr.close()

func _snapshot() -> void:
	var d := DirAccess.open("user://")
	for fn in d.get_files():
		if fn.ends_with(".save"):
			backups.append(["user://" + fn, FileAccess.get_file_as_string("user://" + fn)])
			d.remove(fn)

func _restore() -> void:
	var d := DirAccess.open("user://")
	for fn in d.get_files():
		if fn.ends_with(".save"):
			d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	rec = root.get_node("Rec")
	_snapshot()
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 5:
		rec.save_path = "user://records_cap29.save"
		rec.run = {"kills_run": 37, "level_peak": 6, "combo_peak": 18}
		rec.run_unlocked = [{"id": "first_blood"}, {"id": "deep_diver"}]
		main.score = 54321
	if f == 8:
		main._game_over(false)
	if f == 20:
		root.get_viewport().get_texture().get_image().save_png("res://_cap29_gameover.png")
		print("SNAP gameover")
	if f == 24:
		_restore()
		if FileAccess.file_exists("user://records_cap29.save"):
			DirAccess.open("user://").remove("user://records_cap29.save")
		quit()
