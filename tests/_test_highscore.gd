extends SceneTree
# R3 high-score truth verification:
#   the high score is DERIVED from save slots + autosave - never its own file.
#   - no save games  -> high score 0 (the legacy false highscore.save is discarded)
#   - shown value    -> max(saved best, live score): grows with the current run,
#     and past the saved best once the live score overtakes it
#   - slot write     -> high score = that slot's score
#   - slot delete    -> high score drops to the next best
#   - score gains are clamped by Game.SCORE_CAP (no overflow)
# Any pre-existing user://highscore.save or save slots are backed up and restored.
# NOTE: autoloads (Game/Meta) are not statically resolvable from a SceneTree
# script - they are fetched via root.get_node() at runtime, like _test_mods.gd.

var fails := 0
var f := 0
var main
var g   # Game autoload
var mt  # Meta autoload
var had_hs := false
var hs_backup := ""
var slots_backup := []  # [path, text] pairs

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	g = root.get_node("Game")
	mt = root.get_node("Meta")
	# back up legacy highscore file + all save slots
	var hs := "user://highscore.save"
	if FileAccess.file_exists(hs):
		had_hs = true
		var fr := FileAccess.open(hs, FileAccess.READ)
		if fr:
			hs_backup = fr.get_as_text()
			fr.close()
	for slot in range(1, 4):
		for suf in ["", ".bak"]:
			var p := "user://save_%d.save%s" % [slot, suf]
			if FileAccess.file_exists(p):
				var fr := FileAccess.open(p, FileAccess.READ)
				if fr:
					slots_backup.append([p, fr.get_as_text()])
					fr.close()
	# lanes 1..3 are slot lanes, lane 4 is the GENERAL lane (unsaved games)
	for lane in range(1, 5):
		for suf in ["", ".bak"]:
			var ap := "user://autosave_%d.save%s" % [lane, suf]
			if FileAccess.file_exists(ap):
				var fr := FileAccess.open(ap, FileAccess.READ)
				if fr:
					slots_backup.append([ap, fr.get_as_text()])
					fr.close()
	# remove everything so we start from a true fresh state
	var d := DirAccess.open("user://")
	if d:
		if d.file_exists(hs):
			d.remove("highscore.save")
		# GOTCHA (found 2026-12-12): these guards used bare relative names
		# ("save_1.save") with FileAccess.file_exists, which does NOT resolve
		# against user:// - the check was always false and NOTHING was ever
		# deleted or backed up. Guard via the DirAccess itself (its cwd IS
		# user://), which is also what remove() resolves against.
		for slot in range(1, 4):
			for suf in ["", ".bak"]:
				var p := "save_%d.save%s" % [slot, suf]
				if d.file_exists(p):
					d.remove(p)
		for lane in range(1, 5):
			for suf in ["", ".bak"]:
				var ap := "autosave_%d.save%s" % [lane, suf]
				if d.file_exists(ap):
					d.remove(ap)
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
	var hud = main.hud
	hud.game = main  # make sure the live score feeds shown_high_score()
	# 1. fresh state: no save games -> high score is 0
	check("fresh: high score", hud.high_score, 0)
	check("fresh: shown high score", hud.shown_high_score(), 0)
	# 2. legacy false file is gone (was deleted at boot)
	check("legacy highscore.save removed", FileAccess.file_exists("user://highscore.save"), false)
	# 2b. with no saves the shown high score just follows the live score
	main.score = 1234
	check("live score -> shown grows", hud.shown_high_score(), 1234)
	# reset the run state so the slot checks below are clean
	main.score = 0
	# 3. simulate a save game with a known score, then re-derive
	main.score = 4242
	mt.save_slot(1, main)
	hud.load_high_score()
	check("after slot-1 save", hud.high_score, 4242)
	# 4. a better score in another slot raises the best
	main.score = 9999
	mt.save_slot(2, main)
	hud.load_high_score()
	check("after better slot-2 save", hud.high_score, 9999)
	# 5. deleting the best slot drops the derived best to the next one
	mt.delete_slot(2)
	hud.load_high_score()
	check("after deleting best slot", hud.high_score, 4242)
	# 6. autosave counts too (active lane, which is slot 2 after the save above)
	main.score = 77777
	mt.save_autosave(main)
	hud.load_high_score()
	check("after autosave", hud.high_score, 77777)
	check("autosave landed in lane 2", FileAccess.file_exists("user://autosave_2.save"), true)
	# 6b. once the live score overtakes the saved best, the shown value climbs with it
	main.score = 88888
	check("live score past saved best", hud.shown_high_score(), 88888)
	# 7. score clamp: an absurd gain can never exceed SCORE_CAP
	main.score = g.SCORE_CAP - 10
	main.register_kill(100000, Vector2(300, 300), Color.WHITE)
	check("score clamped to cap", main.score, g.SCORE_CAP)
	# 8. no separate highscore file is ever written again
	check("no highscore file written", FileAccess.file_exists("user://highscore.save"), false)
	# 9. with every slot emptied the saved best drops back to 0 and the shown
	# value is again just the live score
	main.score = 55555
	for slot in range(1, 4):
		mt.delete_slot(slot)
		mt.delete_autosave(slot)
	hud.load_high_score()
	check("slots emptied -> saved best 0", hud.high_score, 0)
	check("slots emptied -> shown = live score", hud.shown_high_score(), 55555)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	if had_hs:
		var fr := FileAccess.open("user://highscore.save", FileAccess.WRITE)
		if fr:
			fr.store_string(hs_backup)
			fr.close()
	for pair in slots_backup:
		var fr := FileAccess.open(pair[0], FileAccess.WRITE)
		if fr:
			fr.store_string(pair[1])
			fr.close()
