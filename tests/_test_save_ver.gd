extends SceneTree
# B7 save schema versioning verification:
#   - every write stamps "ver": SAVE_VER
#   - pre-B7 saves (no ver field) load via the migration chain (read as ver 0)
#   - saves from a NEWER game are REFUSED (no half-load, friendly error line)
#   - a too-new save is never clobbered by an autosave score-guard overwrite
#   - corrupt-but-present files get a friendly error, empty slots stay silent
#   - summaries carry ver + too_new for the menu
# Any pre-existing user:// save files are backed up and restored.
# NOTE: autoloads (Game/Meta) are not statically resolvable from a SceneTree
# script - fetched via root.get_node() at runtime, like _test_highscore.gd.

var fails := 0
var f := 0
var main
var g   # Game autoload
var mt  # Meta autoload
var backups := []  # [path, text] pairs

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _write(path: String, text: String) -> void:
	var fr := FileAccess.open(path, FileAccess.WRITE)
	fr.store_string(text)
	fr.close()

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			backups.append(["user://" + fn, fr.get_as_text()])
			fr.close()
			d.remove(fn)

func restore_all() -> void:
	# exact-state restore: drop everything this run created, then put back
	# only what was there before (a backup-less run must not litter user://)
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak"):
				d.remove(fn)
	for pair in backups:
		_write(pair[0], pair[1])

func _initialize() -> void:
	g = root.get_node("Game")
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
	var SV: int = mt.SAVE_VER
	# 1. every write stamps ver
	main.score = 1234
	mt.save_slot(1, main)
	var p1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save_1.save"))
	# JSON parses every number as FLOAT — int() it, same discipline as meta._apply
	check("slot write stamps ver", int(p1.get("ver", -1)), SV)
	mt.save_autosave(main, 0, true)
	var lane: int = mt.current_autosave_lane()
	var pa: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mt.autosave_path(lane)))
	check("autosave stamps ver", int(pa.get("ver", -1)), SV)

	# 2. pre-B7 legacy save (no ver field) migrates and loads
	var legacy := {"essence": 777, "ranks": {"hull": 2}, "level": 5, "score": 4321,
		"position": [220.0, 400.0], "timestamp": 1}
	_write("user://save_2.save", JSON.stringify(legacy))
	var ok: bool = mt.load_slot(2, main)
	check("legacy (ver 0) save loads", ok, true)
	check("legacy: last_load_error empty", mt.last_load_error, "")
	check("legacy: essence restored", mt.essence, 777)
	check("legacy: score restored", main.score, 4321)
	check("legacy: level restored", main.player.level if main.player else -1, 5)
	check("legacy: _ver_of reads missing as 0", mt._ver_of(legacy), 0)

	# 3. too-new save is refused, cleanly
	var future := {"ver": SV + 5, "essence": 1, "score": 2}
	_write("user://save_3.save", JSON.stringify(future))
	var score_before: int = main.score
	var ess_before: int = mt.essence
	ok = mt.load_slot(3, main)
	check("too-new save refused", ok, false)
	check("refusal has friendly error", mt.last_load_error != "", true)
	check("refusal names newer version", mt.last_load_error.find("NEWER") >= 0, true)
	check("refusal: no half-load (score)", main.score, score_before)
	check("refusal: no half-load (essence)", mt.essence, ess_before)
	check("refusal: slot untouched on disk", FileAccess.get_file_as_string("user://save_3.save") == JSON.stringify(future), true)

	# 4. too-new autosave: load refused + score-guard never clobbers it
	_write(mt.autosave_path(lane), JSON.stringify(future))
	ok = mt.load_autosave(main)
	check("too-new autosave refused", ok, false)
	check("score-guard won't clobber too-new lane", mt.can_overwrite_autosave(lane, 99999999), false)

	# 5. migration chain unit checks
	var m = mt._migrate({"ver": 0})
	check("_migrate tags v0", m.get("ver", -1), SV)
	check("_migrate refuses future", mt._migrate({"ver": SV + 1}).is_empty(), true)
	var mc = mt._migrate({"ver": "junk"})
	check("garbage ver treated as v0", mc.get("ver", -1), SV)

	# 6. summaries expose ver + too_new
	var s3: Dictionary = mt.slot_summary(3)
	check("summary: too-new flagged", s3.get("too_new", false), true)
	check("summary: ver carried", s3.get("ver", -1), SV + 5)
	var s1: Dictionary = mt.slot_summary(1)
	check("summary: current save not flagged", s1.get("too_new", false), false)
	check("summary: current ver", s1.get("ver", -1), SV)

	# 7. corrupt-but-present file: friendly error; empty slot: silence
	_write("user://save_3.save", "{not json!!")
	ok = mt.load_slot(3, main)
	check("corrupt save refused", ok, false)
	check("corrupt: friendly error", mt.last_load_error.find("CORRUPTED") >= 0, true)
	mt.delete_slot(3)
	mt.load_slot(3, main)  # missing file: no error line expected
	check("missing slot: no error line", mt.last_load_error, "")

	# 8. legacy file migrated once, then re-saves carrying ver
	mt.save_slot(2, main)
	var p2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save_2.save"))
	check("migrated save re-saves with ver", int(p2.get("ver", -1)), SV)
