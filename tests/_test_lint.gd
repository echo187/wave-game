extends SceneTree
# Lint guard (2026-12-14, user alert): every tests/*.gd must be a -s harness
# (extends SceneTree). A plain Node script fed to `-s` makes Godot pop the
# modal "Can't load the script ... doesn't inherit from SceneTree or
# MainLoop" alert - the user hit this twice now. Scratch scene-runners live
# in tools/scratch/, never in tests/.

var fails := 0

func _initialize():
	var d := DirAccess.open("res://tests")
	if d == null:
		print("cannot open res://tests")
		quit(1)
		return
	for fname in d.get_files():
		if not fname.ends_with(".gd"):
			continue
		var f := FileAccess.open("res://tests/" + fname, FileAccess.READ)
		if f == null:
			continue
		var first := f.get_line().strip_edges()
		f.close()
		if first != "extends SceneTree":
			fails += 1
			print("FAIL %s starts with: %s" % [fname, first])
	if fails == 0:
		print("lint: every tests/*.gd is a -s harness  OK")
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)
