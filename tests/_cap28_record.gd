extends SceneTree
# B8 RECORD screen capture: seeds fake lifetime stats (in memory only - the
# autoload's save_path is repointed to a temp file that gets deleted), opens
# title -> RECORD. Windowed run:
#   C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap28_record.gd
var main
var rec  # Rec autoload - not statically resolvable from a -s script
var f := 0
const CAP_PATH := "user://records_cap28.save"

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	rec = root.get_node("Rec")
	process_frame.connect(_on_frame)

func _on_frame():
	f += 1
	if f == 5:
		# repoint BEFORE any stat writes so the real records.save is untouched
		rec.save_path = CAP_PATH
		rec.stats = {"kills": 247, "boss_kills": 2, "phases": 12, "charges": 31,
			"runs": 4, "play_seconds": 2650, "kills_bulwark": 9, "kills_chaser": 140}
		rec.peaks = {"combo_peak": 18, "score_peak": 27400, "level_peak": 6}
		var now := Time.get_unix_time_from_system()
		rec.unlocked = {"first_blood": now - 90000, "chain_ace": now - 80000,
			"boss_slayer": now - 70000, "deep_diver": now - 60000, "score_25k": now - 50000}
		main.state = "menu"
		main.menu_mode = "record"
	if f == 20:
		root.get_viewport().get_texture().get_image().save_png("res://_cap28_record.png")
		print("SNAP record")
	if f == 24:
		if FileAccess.file_exists(CAP_PATH):
			DirAccess.open("user://").remove(CAP_PATH)
		quit()
