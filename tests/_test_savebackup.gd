extends SceneTree
# #2 last-good backup save copy:
#   - first save writes no .bak; a later save keeps the previous good file
#   - corrupt main file -> load falls back to the .bak (flag + summary + score)
#   - a corrupt main never clobbers a good backup on the next save
#   - too-new main is still REFUSED (no silent backup load)
#   - both files corrupt -> refused with the corrupted message
#   - autosave lanes get the same backup + fallback
#   - delete removes main AND backup
# Any pre-existing user:// .save / .bak files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-18s want %-18s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
	fw.store_string(text)
	fw.close()

func _read_json(path: String) -> Dictionary:
	var p = JSON.parse_string(FileAccess.get_file_as_string(path))
	return p if p is Dictionary else {}

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			if fr:
				backups.append(["user://" + fn, fr.get_as_text()])
				fr.close()
			d.remove(fn)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak"):
				d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _initialize() -> void:
	mt = root.get_node("Meta")
	_snapshot_all()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
		8:
			restore_all()
			quit(1 if fails > 0 else 0)

func run_tests() -> void:
	# 1. first save writes no backup; the second keeps the first as .bak
	main.score = 111
	mt.essence = 50
	mt.save_slot(1, main)
	check("slot written", FileAccess.file_exists("user://save_1.save"), true)
	check("no .bak on first save", FileAccess.file_exists("user://save_1.save.bak"), false)
	main.score = 222
	mt.essence = 75
	mt.save_slot(1, main)
	check("backup created on overwrite", FileAccess.file_exists("user://save_1.save.bak"), true)
	var b1 := _read_json("user://save_1.save.bak")
	var m1 := _read_json("user://save_1.save")
	check("backup holds previous score", int(b1.get("score", -1)), 111)
	check("backup holds previous essence", int(b1.get("essence", -1)), 50)
	check("main holds new score", int(m1.get("score", -1)), 222)

	# 2. corrupt main -> load from backup
	_write("user://save_1.save", "{bad json!!")
	mt.last_load_used_backup = false
	var ok: bool = mt.load_slot(1, main)
	check("corrupt main: load succeeds", ok, true)
	check("backup flag set", mt.last_load_used_backup, true)
	check("backup load: no error line", mt.last_load_error, "")
	check("backup load: score 111", main.score, 111)
	check("backup load: essence 50", mt.essence, 50)
	var s: Dictionary = mt.slot_summary(1)
	check("summary falls back to backup", s.get("empty", true), false)
	check("summary flagged backup", s.get("backup", false), true)
	check("summary score is backup", int(s.get("score", -1)), 111)

	# 3. corrupt main never overwrites a good backup on the next save
	mt.save_slot(1, main)   # disk main is corrupt; game state score = 111
	var bk := _read_json("user://save_1.save.bak")
	check("corrupt main kept good backup", int(bk.get("score", -1)), 111)
	main.score = 333
	mt.save_slot(1, main)
	var bk2 := _read_json("user://save_1.save.bak")
	check("good main becomes new backup", int(bk2.get("score", -1)), 111)
	ok = mt.load_slot(1, main)
	check("normal load ok", ok, true)
	check("normal load: no backup flag", mt.last_load_used_backup, false)
	check("normal load: score 333", main.score, 333)

	# 4. too-new main is refused; backup is NOT silently loaded
	var future := {"ver": mt.SAVE_VER + 5, "essence": 1, "score": 2}
	_write("user://save_1.save", JSON.stringify(future))
	mt.last_load_used_backup = true
	ok = mt.load_slot(1, main)
	check("too-new main refused", ok, false)
	check("too-new did not use backup", mt.last_load_used_backup, false)
	check("too-new error kept", mt.last_load_error.find("NEWER") >= 0, true)
	check("summary still flags too_new", mt.slot_summary(1).get("too_new", false), true)

	# 5. both files corrupt -> refused with the corrupted message
	_write("user://save_1.save", "{bad")
	_write("user://save_1.save.bak", "also bad")
	ok = mt.load_slot(1, main)
	check("both corrupt refused", ok, false)
	check("both corrupt: error line", mt.last_load_error.find("CORRUPTED") >= 0, true)
	check("both corrupt: summary empty", mt.slot_summary(1).get("empty", true), true)

	# 6. autosave lanes: backup + fallback
	main.score = 500
	mt.save_autosave(main, 0, true)
	var lane: int = mt.current_autosave_lane()
	var apath: String = mt.autosave_path(lane)
	check("autosave: no .bak on first write", FileAccess.file_exists(apath + ".bak"), false)
	main.score = 600
	mt.save_autosave(main, 0, true)
	check("autosave backup created", FileAccess.file_exists(apath + ".bak"), true)
	_write(apath, "{broken")
	ok = mt.load_autosave(main)
	check("autosave backup load ok", ok, true)
	check("autosave used backup", mt.last_load_used_backup, true)
	check("autosave backup score 500", main.score, 500)
	check("autosave summary flagged", mt.autosave_summary(lane).get("backup", false), true)

	# 7. delete removes main AND backup
	mt.delete_slot(1)
	check("delete removes slot main", FileAccess.file_exists("user://save_1.save"), false)
	check("delete removes slot backup", FileAccess.file_exists("user://save_1.save.bak"), false)
	mt.delete_autosave(lane)
	check("delete removes autosave main", FileAccess.file_exists(apath), false)
	check("delete removes autosave backup", FileAccess.file_exists(apath + ".bak"), false)
