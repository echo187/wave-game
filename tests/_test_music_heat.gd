extends SceneTree
# B2 + M1 audio verification (ROADMAP): master/music/sfx sliders, bus dB math,
# persistence round-trip, danger math, Schmitt trigger, heat stem mapping.
# Pure logic - no captures needed, runs headless. settings.json is backed up
# and restored on exit like _test_settings.gd.

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	# bus dB values are float32 in the engine; compare numerically when both
	# sides are floats so -2.4000000953 == -2.4 instead of failing on repr.
	var ok: bool = got == want
	if not ok and typeof(got) == TYPE_FLOAT and typeof(want) == TYPE_FLOAT:
		ok = is_equal_approx(got, want)
	if not ok and typeof(got) == TYPE_ARRAY and got.size() == 2 and got[0] is float and want[0] is float:
		ok = is_equal_approx(got[0], want[0]) and got[1] == want[1]
	if not ok:
		fails += 1
	print("%-44s got %-12s want %-12s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var path := "user://settings.json"
	if FileAccess.file_exists(path):
		had_file = true
		var fr := FileAccess.open(path, FileAccess.READ)
		if fr:
			backup = fr.get_as_text()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 2:
		run_tests()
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
	elif d.file_exists("settings.json"):
		d.remove("settings.json")

func run_tests() -> void:
	print("=== B2 volume sliders + M1 heat ===")
	# --- vol_db math -------------------------------------------------------
	check("vol_db(100) = 0 dB", main._vol_db(100), 0.0)
	check("vol_db(0) = floor", main._vol_db(0), main.VOL_DB_FLOOR)
	check("vol_db(50) = floor/4", main._vol_db(50), main.VOL_DB_FLOOR * 0.25)
	check("vol_db clamps >100", main._vol_db(150), 0.0)
	check("vol_db clamps <0", main._vol_db(-20), main.VOL_DB_FLOOR)
	var mi := AudioServer.get_bus_index("Master")
	var si := AudioBus.bus_index(AudioBus.SFX_BUS)
	var ui := AudioServer.get_bus_index(AudioBus.MUSIC_BUS)
	check("bus indices exist", [mi >= 0, si >= 0, ui >= 0], [true, true, true])
	# --- slider cycle: +10 per press, wraps 100 -> 0 -------------------------
	var i_music: int = main.SETTINGS_OPTS.find("music_vol")
	var i_sfx: int = main.SETTINGS_OPTS.find("sfx_vol")
	var i_master: int = main.SETTINGS_OPTS.find("master_vol")
	check("volume rows registered", [i_music >= 0, i_sfx >= 0, i_master >= 0], [true, true, true])
	check("defaults 100", [main.vol_master, main.vol_music, main.vol_sfx], [100, 100, 100])
	main._settings_cycle(i_music)
	check("100 wraps to 0", main.vol_music, 0)
	check("value string 0%", main.settings_value(i_music), "0%")
	main.vol_music = 90
	main._settings_cycle(i_music)
	check("90 -> 100", main.vol_music, 100)
	main.vol_music = 50
	check("value string 50%", main.settings_value(i_music), "50%")
	# --- _apply_volumes writes bus dB ---------------------------------------
	main.vol_music = 50
	main.vol_sfx = 70
	main.vol_master = 80
	main._apply_volumes()
	check("master bus dB", AudioServer.get_bus_volume_db(mi), main._vol_db(80))
	check("sfx bus dB", AudioServer.get_bus_volume_db(si), AudioBus.SFX_TRIM_DB + main._vol_db(70))
	check("music bus dB (trim+slider)", AudioServer.get_bus_volume_db(ui), AudioBus.MUSIC_TRIM_DB + main._vol_db(50))
	check("music_bus_db() matches", main.music_bus_db(), AudioBus.MUSIC_TRIM_DB + main._vol_db(50))
	# --- duck respects the slider -------------------------------------------
	main.duck_music(-6.0, 0.5)
	check("duck lands on slid floor", AudioServer.get_bus_volume_db(ui), main.music_bus_db() - 6.0)
	main._update_duck(1.0)  # drain the window
	check("duck release -> slider floor", AudioServer.get_bus_volume_db(ui), main.music_bus_db())
	# --- persistence round-trip ---------------------------------------------
	main._save_settings()
	main.vol_music = 100; main.vol_sfx = 100; main.vol_master = 100
	main._load_settings()
	check("reloaded music vol", main.vol_music, 50)
	check("reloaded sfx vol", main.vol_sfx, 70)
	check("reloaded master vol", main.vol_master, 80)
	check("bus follows reloaded values", AudioServer.get_bus_volume_db(mi), main._vol_db(80))
	main.vol_music = 100; main.vol_sfx = 100; main.vol_master = 100
	main._apply_volumes()
	# --- danger math ----------------------------------------------------------
	check("danger calm", main.music_danger(0, 1.0), 0.0)
	check("danger max", main.music_danger(14, 0.0), 1.0)
	check("danger mid mix", main.music_danger(7, 0.5), 0.5)
	check("danger clamps foes", main.music_danger(99, 1.0), 0.55)
	check("danger clamps shield", main.music_danger(0, -1.0), 0.45)  # frac clamps to 0 -> 0.45
	# --- Schmitt trigger (hysteresis band [0.30, 0.55]) ----------------------
	main.heat_on = false
	check("off: below enter stays off", main._heat_wanted(0.54), false)
	check("off: at enter fires", main._heat_wanted(0.55), true)
	main.heat_on = true
	check("on: mid band holds on", main._heat_wanted(0.45), true)
	check("on: mid band holds on (low)", main._heat_wanted(0.31), true)
	check("on: at exit drops", main._heat_wanted(0.30), false)
	main.heat_on = false
	check("off: exit band stays off", main._heat_wanted(0.40), false)
	# --- heat stem mapping ---------------------------------------------------
	check("heat tracks parallel", heat_ok(), true)
	check("slot 0 (region 0) stemless", main.heat_tracks[0] == null, true)
	# --- heat player starts silent -------------------------------------------
	check("heat player silent at rest", main.heat_player.volume_db, -60.0)
	print("=== music heat: %s ===" % ("ALL PASS" if fails == 0 else "%d FAILURES" % fails))

func heat_ok() -> bool:
	if main.heat_tracks.size() < main.music_tracks.size():
		return false
	for i in range(1, main.music_tracks.size()):
		if main.heat_tracks[i] == null:
			return false
	return true
