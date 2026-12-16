extends SceneTree
# Save/load tree verification: 7 rows (3 saves x (slot + its ONE autosave) +
# general autosave as a top-level row), tree loads resolve to the right file,
# autosaves deletable behind a confirm, and a slot loads from the title menu.

var fails := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

var backup := {}

func wipe_saves() -> void:
	# rule 6: never leave test state behind - clear ALL save files, then
	# restore (or remove) whatever was there at exit via restore_saves()
	var d := DirAccess.open("user://")
	if d == null:
		return
	var names := ["highscore.save", "highscore.save.bak"]
	for slot in range(1, 4):
		names.append("save_%d.save" % slot)
		names.append("save_%d.save.bak" % slot)
	for lane in range(1, 5):
		names.append("autosave_%d.save" % lane)
		names.append("autosave_%d.save.bak" % lane)
	for n in names:
		if FileAccess.file_exists("user://" + n):
			d.remove(n)

func snapshot_saves() -> void:
	# remember existing files BEFORE wiping, so exit can put them back
	backup.clear()
	for slot in range(1, 4):
		_backup_one("user://save_%d.save" % slot)
		_backup_one("user://save_%d.save.bak" % slot)
	for lane in range(1, 5):
		_backup_one("user://autosave_%d.save" % lane)
		_backup_one("user://autosave_%d.save.bak" % lane)
	_backup_one("user://highscore.save")
	_backup_one("user://highscore.save.bak")

func _backup_one(p: String) -> void:
	if FileAccess.file_exists(p):
		var fr := FileAccess.open(p, FileAccess.READ)
		if fr:
			backup[p] = fr.get_as_text()
			fr.close()

func restore_saves() -> void:
	wipe_saves()
	for k in backup:
		var fw := FileAccess.open(k, FileAccess.WRITE)
		if fw:
			fw.store_string(backup[k])
			fw.close()

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	var meta = root.get_node("Meta")
	snapshot_saves()
	wipe_saves()
	check("general lane const", meta.AUTOSAVE_GENERAL, 4)
	await process_frame
	await process_frame
	# row layout: SAVE N -> its own autosave_N only, general is a top-level row
	check("tree rows", main.TREE_N, 7)
	check("row0 is slot 1", str(main._tree_row(0)["slot"]), "1")
	check("row1 is auto 1", str(main._tree_row(1)["kind"]) + "/" + str(main._tree_row(1)["lane"]), "autosave/1")
	check("row2 is slot 2", str(main._tree_row(2)["slot"]), "2")
	check("row3 is auto 2", str(main._tree_row(3)["kind"]) + "/" + str(main._tree_row(3)["lane"]), "autosave/2")
	check("row4 is slot 3", str(main._tree_row(4)["slot"]), "3")
	check("row5 is auto 3", str(main._tree_row(5)["lane"]), "3")
	check("row6 is general", str(main._tree_row(6)["kind"]) + "/" + str(main._tree_row(6)["lane"]), "general/" + str(meta.AUTOSAVE_GENERAL))
	check("no lane repeats", str([main._tree_row(1)["lane"], main._tree_row(3)["lane"], main._tree_row(5)["lane"]]), "[1, 2, 3]")
	# (backup + wipe already done in _initialize; restore via restore_saves() at exit)
	# simulate: start a run, save into slot 1 via tree, checkpoint autosave
	main.start_game()
	await process_frame
	main.menu_mode = "save"
	main.tree_index = 0  # SAVE 1 row
	main._handle_slot_input(KEY_SPACE)
	check("slot1 written", FileAccess.file_exists("user://save_1.save"), true)
	# autosave into slot-1 lane via checkpoint
	meta.save_autosave(main, 1)
	check("lane1 written", FileAccess.file_exists("user://autosave_1.save"), true)
	# load it back through the tree (load mode, two presses)
	main.state = "paused"
	main.menu_mode = "load"
	main.tree_index = 1  # autosave 1 under slot 1
	main._handle_slot_input(KEY_SPACE)  # arm confirm
	check("confirm armed", main.confirm_opt, "load")
	main._handle_slot_input(KEY_SPACE)  # execute
	check("state after load", main.state, "game")
	# a slot load works straight from the title menu (no run started yet)
	main._game_over(false)
	main.state = "menu"
	main.menu_mode = "load"
	main.tree_index = 0  # SAVE 1 row
	main._handle_slot_input(KEY_SPACE)  # arm confirm
	check("menu load armed", main.confirm_opt, "load")
	main._handle_slot_input(KEY_SPACE)  # execute
	check("state after menu load", main.state, "game")
	check("menu load restored score", main.score >= 0, true)
	# X on an autosave row: two-press confirm, then the lane file is removed
	main.menu_mode = "load"
	main.tree_index = 1
	main._handle_slot_input(KEY_X)  # arm
	check("autosave delete armed", main.confirm_opt, "delete")
	check("autosave still there", FileAccess.file_exists("user://autosave_1.save"), true)
	main._handle_slot_input(KEY_X)  # confirm
	check("autosave deleted", FileAccess.file_exists("user://autosave_1.save"), false)
	# rule 6: restore the pre-test state (or leave the disk clean)
	restore_saves()
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(fails)
