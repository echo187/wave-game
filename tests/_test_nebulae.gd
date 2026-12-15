extends SceneTree
# Nebula-region backdrop verification (ROADMAP item 5):
#   photo loading, region mapping, crossfade state machine, the real boss-death
#   hook (level 3 -> EAGLE DEPTHS fade), NEBULA PHOTOS setting + JSON round-trip,
#   and 1600x900 captures. Any pre-existing user://settings.json is backed up
#   and restored on exit.

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""
var killed_at := -1
var verified := false

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var path := "user://settings.json"
	if FileAccess.file_exists(path):
		had_file = true
		var fr := FileAccess.open(path, FileAccess.READ)
		if fr:
			backup = fr.get_as_text()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn")
		quit(1)
		return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _snap(name: String) -> void:
	# Headless runs on the dummy rendering driver: the viewport texture is
	# null there ("Parameter t is null" + save_png-on-null spam). Snapshots
	# are human-facing artifacts for windowed runs; the logic checks in this
	# suite run either way.
	if DisplayServer.get_name() == "headless":
		return
	var tex: Texture2D = root.get_viewport().get_texture()
	if tex == null:
		return
	tex.get_image().save_png("res://" + name)

func _on_frame() -> void:
	f += 1
	if main == null:
		return
	if f == 3:
		unit_checks()
		_snap("_nb_menu.png")
		main.start_game()
	if f == 8:
		main.level = 2       # pretend wave 2 already cleared
		main.score = 600     # >= next_boss_score -> boss spawns next update
	if main.bg == null:
		return
	if killed_at < 0 and f > 12 and main.boss != null and main.boss.hp > 0:
		killed_at = f
		main.boss.hp = 1
		main.boss.check_hit(main.boss.position, 99.0)
	if killed_at >= 0 and not verified and f >= killed_at + 12:
		verified = true
		check("boss death -> new region", main.bg.region_idx, 1)
		check("...previous kept for fade", main.bg.prev_idx >= 0, true)
		check("...crossfade under way", main.bg.fade < 0.9, true)
		_snap("_nb_banner.png")
	if f == 60:
		main.bg.set_region(4, true)   # DEEP FIELD, instant
	if f == 64:
		check("instant switch: prev -1", main.bg.prev_idx, -1)
		check("instant switch: fade 1", main.bg.fade, 1.0)
		_snap("_nb_deepfield.png")
	if f == 70:
		main.bg.set_region(8, false)  # BUTTERFLY STRAIT, crossfade
		main.bg.fade = 0.5            # pin the blend for a deterministic capture
	if f == 74:
		check("mid-crossfade held", main.bg.fade > 0.4 and main.bg.fade < 0.65, true)
		_snap("_nb_fade.png")
		main.bg._process(3.0)         # run the fade out deterministically
		check("crossfade completes", main.bg.fade, 1.0)
		check("prev cleared after fade", main.bg.prev_idx, -1)
	if f == 80:
		check("SETTINGS_OPTS[3] is nebulae", main.SETTINGS_OPTS[3], "nebulae")
		main._settings_cycle(3)
		check("cycle -> set_nebulae off", main.set_nebulae, false)
		check("cycle -> bg gate off", main.bg.photos_on, false)
		check("json key written", _json_nebulae(), false)
		main._settings_cycle(3)
		check("cycle -> back on", main.set_nebulae, true)
		check("json key restored", _json_nebulae(), true)
	if f >= 86:
		restore_file()
		quit(1 if fails > 0 else 0)

func unit_checks() -> void:
	check("background node exists", main.bg != null, true)
	check("photos loaded", main.bg.photos.size(), 10)
	var nulls := 0
	for t in main.bg.photos:
		if t == null:
			nulls += 1
	check("no missing textures", nulls, 0)
	check("wave 1 -> region 0", main.bg.region_for_wave(1), 0)
	check("wave 2 -> region 0", main.bg.region_for_wave(2), 0)
	check("wave 3 -> region 1", main.bg.region_for_wave(3), 1)
	check("wave 5 -> region 2", main.bg.region_for_wave(5), 2)
	check("wave 21 wraps to 0", main.bg.region_for_wave(21), 0)
	check("wave 40 -> region 9", main.bg.region_for_wave(40), 9)
	check("region name", main.bg.region_name(4), "DEEP FIELD")
	main.bg.set_region(4)
	check("fade switch: idx", main.bg.region_idx, 4)
	check("fade switch: prev", main.bg.prev_idx, 0)
	check("fade switch: fade 0", main.bg.fade, 0.0)
	main.bg.set_region(7, true)
	check("instant switch: prev -1", main.bg.prev_idx, -1)
	check("instant switch: fade 1", main.bg.fade, 1.0)
	main.bg.set_region(0, true)

func _json_nebulae():
	var fr := FileAccess.open("user://settings.json", FileAccess.READ)
	if fr == null:
		return "no-file"
	var parsed = JSON.parse_string(fr.get_as_text())
	if parsed is Dictionary:
		return parsed.get("nebulae", "missing")
	return "bad-json"

func restore_file() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	if had_file:
		var fw := FileAccess.open("user://settings.json", FileAccess.WRITE)
		if fw:
			fw.store_string(backup)
	elif d.file_exists("settings.json"):
		d.remove("settings.json")
