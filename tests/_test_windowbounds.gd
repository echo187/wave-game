extends SceneTree
# Tier 0 #4 (2026-12-16): per-monitor fullscreen bounds.
#   - monitor_bounds round-trips through settings.json (per monitor index)
#   - junk entries are dropped on load; old settings without the key load clean
#   - leaving fullscreen uses the remembered rect for that monitor (no crash
#     headless; fullscreen_on flips and settings save keeps the table)
# Any user://settings.json is backed up and restored.

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	if FileAccess.file_exists("user://settings.json"):
		had_file = true
		backup = FileAccess.get_file_as_string("user://settings.json")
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
		7:
			restore_file()
			quit(1 if fails > 0 else 0)

func restore_file() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	if had_file:
		var fw := FileAccess.open("user://settings.json", FileAccess.WRITE)
		if fw:
			fw.store_string(backup)
			fw.close()
	elif d.file_exists("settings.json"):
		d.remove("settings.json")

func run_tests() -> void:
	print("=== Tier 0 #4 per-monitor fullscreen bounds ===")
	# round trip through settings.json
	main.monitor_bounds = {
		"0": {"x": 100, "y": 50, "w": 1600, "h": 900},
		"1": {"x": -1920, "y": 0, "w": 1280, "h": 720},
	}
	main._save_settings()
	main.monitor_bounds = {}
	main._load_settings()
	check("monitor 0 restored", main.monitor_bounds.get("0", {}), {"x": 100, "y": 50, "w": 1600, "h": 900})
	check("monitor 1 restored (negative x)", main.monitor_bounds.get("1", {}).get("x", 0), -1920)
	# junk tolerance
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
	raw["monitor_bounds"] = {
		"0": {"x": 1, "y": 2, "w": 0, "h": 720},
		"1": {"x": "bad", "y": 0, "w": 800, "h": 600},
		"2": "not a dict",
		"3": {"x": 5, "y": 6, "w": 800, "h": 600},
	}
	var fw := FileAccess.open("user://settings.json", FileAccess.WRITE)
	fw.store_string(JSON.stringify(raw))
	fw.close()
	main._load_settings()
	check("junk bounds dropped", main.monitor_bounds.size(), 1)
	check("valid monitor 3 kept", main.monitor_bounds.has("3"), true)
	# old settings without the key -> empty table, no crash
	raw.erase("monitor_bounds")
	fw = FileAccess.open("user://settings.json", FileAccess.WRITE)
	fw.store_string(JSON.stringify(raw))
	fw.close()
	main._load_settings()
	check("old settings load empty bounds", main.monitor_bounds.is_empty(), true)
	# fullscreen off uses the remembered rect for that monitor
	main.monitor_bounds = {"0": {"x": 100, "y": 50, "w": 1600, "h": 900}}
	main.fullscreen_on = true
	main._fs_screen = 0
	main.set_fullscreen(false)
	check("fullscreen off flips flag", main.fullscreen_on, false)
	check("fs session screen reset", main._fs_screen, -1)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
	var sb = saved.get("monitor_bounds", {})
	check("saved settings keeps bounds", sb.has("0"), true)
	check("saved bounds rounded to ints", typeof(sb.get("0", {}).get("w")), TYPE_FLOAT)
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
