extends SceneTree
# Tier 0 #1 + #2 (2026-12-16):
#   #1a autoload config validation at boot (validate_autoloads: healthy live
#        config + broken stubs reported)
#   #1b crash-safe atomic saves (no stale .tmp, overwrite works) + boot_watchdog
#        (heals corrupt main from valid backup; leaves too-new / no-backup alone;
#        removes orphan .tmp)
#   #2  corruption diff report (diagnose_save findings + last_load_report set
#        on load, empty for a clean save)
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

class StubGame:
	var BOSS_AFFIXES := {"a": {"name": "N", "desc": "D"}}
	var SHIP_HULLS := [{"id": "a"}]
	var LEVEL_BUFFS := {"a": {"name": "N"}}

class StubMeta:
	var UPGRADES := [{"id": "a", "max": 1, "base": 1}]

class StubControls:
	var K_KEY := "key"
	var K_MOUSE := "mouse"
	var K_PAD := "pad"
	var K_AXIS := "axis"
	var PAGE := [["a", "A"]]
	var DEFAULTS := {"a": [{"kind": "key", "code": 65}]}

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-48s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _has_line(lines: Array, needle: String) -> bool:
	for l in lines:
		if str(l).find(needle) >= 0:
			return true
	return false

func _write(path: String, text: String) -> void:
	var fw := FileAccess.open(path, FileAccess.WRITE)
	fw.store_string(text)
	fw.close()

func _snapshot_all() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for fn in d.get_files():
		if fn.ends_with(".save") or fn.ends_with(".bak") or fn.ends_with(".tmp"):
			var fr := FileAccess.open("user://" + fn, FileAccess.READ)
			if fr:
				backups.append(["user://" + fn, fr.get_as_text()])
				fr.close()
			d.remove(fn)

func restore_all() -> void:
	var d := DirAccess.open("user://")
	if d:
		for fn in d.get_files():
			if fn.ends_with(".save") or fn.ends_with(".bak") or fn.ends_with(".tmp"):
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
		10:
			restore_all()
			quit(1 if fails > 0 else 0)

func run_tests() -> void:
	print("=== Tier 0 #1 boot validation / watchdog + #2 load report ===")
	# --- #1a autoload config validation --------------------------------------
	check("live autoload config healthy", main.autoload_problems.size(), 0)
	check("validate_autoloads() live = []", main.validate_autoloads().size(), 0)
	check("healthy stubs accepted", main.validate_autoloads(StubGame.new(), StubMeta.new(), StubControls.new()).size(), 0)
	var g := StubGame.new()
	g.BOSS_AFFIXES = {}
	var mg := StubMeta.new()
	mg.UPGRADES = [{"id": "a", "max": 1, "base": 1}, {"id": "a", "max": 0, "base": 0}]
	var cg := StubControls.new()
	cg.DEFAULTS = {"a": [{"kind": "bogus", "code": 1}]}
	cg.PAGE = [["a", "A"], ["b", "B"]]
	var probs: Array = main.validate_autoloads(g, mg, cg)
	check("broken BOSS_AFFIXES reported", _has_line(probs, "BOSS_AFFIXES"), true)
	check("duplicate upgrade id reported", _has_line(probs, "DUPLICATE id: a"), true)
	check("upgrade max/base reported", _has_line(probs, "max < 1"), true)
	check("unknown binding kind reported", _has_line(probs, "UNKNOWN BINDING KIND"), true)
	check("page action without default reported", _has_line(probs, "MISSING action: b"), true)
	var cg2 := StubControls.new()
	cg2.PAGE = [["a", "A"], ["b", "B"]]
	cg2.DEFAULTS = {"a": [{"kind": "key", "code": 65}], "z": [{"kind": "pad", "code": 1}]}
	var probs2: Array = main.validate_autoloads(StubGame.new(), StubMeta.new(), cg2)
	check("default action not in page reported", _has_line(probs2, "NOT IN PAGE: z"), true)
	var cg3 := StubControls.new()
	cg3.DEFAULTS = {"a": [{"kind": "axis", "code": 1, "dir": 0}]}
	check("bad axis dir reported", _has_line(main.validate_autoloads(StubGame.new(), StubMeta.new(), cg3), "NEEDS dir"), true)

	# --- #1b crash-safe atomic write + watchdog ------------------------------
	var p1: String = mt.slot_path(1)
	main.score = 123
	mt.essence = 45
	mt.save_slot(1, main)
	check("save written", FileAccess.file_exists(p1), true)
	check("no .tmp left after save", FileAccess.file_exists(p1 + ".tmp"), false)
	main.score = 456
	mt.save_slot(1, main)
	var cur1 = JSON.parse_string(FileAccess.get_file_as_string(p1))
	check("atomic overwrite lands new score", int(cur1.get("score", -1)), 456)
	# orphan tmp cleanup
	_write(p1 + ".tmp", "half written")
	mt.boot_watchdog()
	check("orphan .tmp removed by watchdog", FileAccess.file_exists(p1 + ".tmp"), false)
	# corrupt main + valid backup -> healed
	var good_bak := JSON.stringify({"ver": mt.SAVE_VER, "essence": 77, "score": 321})
	_write(p1 + ".bak", good_bak)
	_write(p1, "{corrupt!!")
	var rep: Array = mt.boot_watchdog()
	check("watchdog repaired corrupt slot", rep.has(p1), true)
	check("watchdog list stored", mt.last_watchdog_repairs.has(p1), true)
	var healed = JSON.parse_string(FileAccess.get_file_as_string(p1))
	check("healed main has backup score", int(healed.get("score", -1)), 321)
	check("healed main has backup essence", int(healed.get("essence", -1)), 77)
	check("second watchdog finds nothing", mt.boot_watchdog().size(), 0)
	# too-new main + valid backup -> left refused, not replaced
	var p2: String = mt.slot_path(2)
	var future := JSON.stringify({"ver": mt.SAVE_VER + 5, "score": 9})
	_write(p2, future)
	_write(p2 + ".bak", good_bak)
	check("too-new main not repaired", mt.boot_watchdog().has(p2), false)
	check("too-new main text unchanged", FileAccess.get_file_as_string(p2), future)
	# corrupt main + corrupt backup -> left alone
	var p3: String = mt.slot_path(3)
	_write(p3, "{bad")
	_write(p3 + ".bak", "also bad")
	check("no valid backup -> not repaired", mt.boot_watchdog().has(p3), false)
	check("no valid backup -> main untouched", FileAccess.get_file_as_string(p3), "{bad")

	# --- #2 corruption diff report -------------------------------------------
	mt.save_slot(1, main)
	check("diagnose clean save = []", mt.diagnose_save(p1).size(), 0)
	_write(p1, "{bad json")
	check("diagnose bad json", mt.diagnose_save(p1), ["FILE IS NOT VALID JSON"])
	_write(p1, JSON.stringify({"ver": mt.SAVE_VER + 2, "score": 1}))
	check("diagnose too-new", _has_line(mt.diagnose_save(p1), "NEWER GAME"), true)
	var junk := {
		"ver": mt.SAVE_VER, "essence": -5, "level": 0, "score": 10,
		"ranks": {"hull": 99, "bogus": 1}, "nuke_stock": 99,
		"ship_hull": "nope", "fuel": {"hull": 3}, "rank_bad": 1,
		"run_buffs": {"power": 1, "nope": 2}, "position": [1],
	}
	_write(p1, JSON.stringify(junk))
	var diag: Array = mt.diagnose_save(p1)
	check("report: unknown field", _has_line(diag, "UNKNOWN FIELD: rank_bad"), true)
	check("report: badge essence", _has_line(diag, "ESSENCE"), true)
	check("report: level", _has_line(diag, "LEVEL IS NOT >= 1"), true)
	check("report: ranks bad entries", _has_line(diag, "RANKS: 2 BAD ENTRIES"), true)
	check("report: nuke out of range", _has_line(diag, "NUKE_STOCK OUT OF RANGE"), true)
	check("report: hull unknown", _has_line(diag, "SHIP_HULL IS UNKNOWN"), true)
	check("report: fuel bad entries", _has_line(diag, "FUEL: 1 BAD ENTRIES"), true)
	check("report: run buffs bad entry", _has_line(diag, "RUN_BUFFS: 1 BAD ENTRIES"), true)
	check("report: malformed position", _has_line(diag, "POSITION IS MALFORMED"), true)
	# loading the degraded save succeeds and records the report
	var ok: bool = mt.load_slot(1, main)
	check("degraded save still loads", ok, true)
	check("load report recorded", mt.last_load_report.size(), diag.size())
	# a fresh clean save loads with an empty report
	mt.essence = 5
	mt.save_slot(1, main)
	mt.last_load_report = ["stale"]
	mt.load_slot(1, main)
	check("fresh clean load report empty", mt.last_load_report.size(), 0)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
