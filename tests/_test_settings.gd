extends SceneTree
# Settings overlay verification (ROADMAP item 4):
#   logic toggles + engine hooks + JSON persistence round-trip, then
#   on-screen captures of the hangar menu (new SETTINGS row) and the
#   overlay itself at 1600x900. Any pre-existing user://settings.json is
#   backed up and restored on exit.

var fails := 0
var f := 0
var main
var had_file := false
var backup := ""

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-42s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	match f:
		3:
			run_tests()
		6:
			# captures need a real renderer; under --headless get_image()
			# errors AND can hang the dummy renderer - never call it there.
			# NOTE: OS.has_feature("headless") is NOT true under --headless;
			# DisplayServer.get_name() is the reliable discriminator.
			if DisplayServer.get_name() != "headless":
				root.get_viewport().get_texture().get_image().save_png("res://_set_menu.png")
			main.open_settings("menu")
		10:
			if DisplayServer.get_name() != "headless":
				root.get_viewport().get_texture().get_image().save_png("res://_set_settings.png")
			restore_file()
		14:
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
	print("=== settings overlay ===")
	# SETTINGS lives on the TITLE menu (hangar is ship-side management only)
	check("SETTINGS in title options", "settings" in main.title_options(), true)
	check("default bloom", main.set_bloom, true)
	check("default fps cap", main.set_fps_cap, 0)
	# resolve option indices from SETTINGS_OPTS - the list has grown before
	# (nebulae was inserted at 3, shifting fps) and hardcoded indices went
	# stale; find() keeps this test order-independent forever.
	var i_bloom: int = main.SETTINGS_OPTS.find("bloom")
	var i_shake: int = main.SETTINGS_OPTS.find("shake")
	var i_particles: int = main.SETTINGS_OPTS.find("particles")
	var i_fps: int = main.SETTINGS_OPTS.find("fps")
	# open/close round trip
	main.open_settings("menu")
	check("state -> settings", main.state, "settings")
	check("back = menu", main.settings_back, "menu")
	main._handle_settings_input(KEY_ESCAPE)
	check("esc returns to menu", main.state, "menu")
	# bloom toggle drives the world Environment
	main.open_settings("menu")
	main._settings_cycle(i_bloom)
	check("bloom toggled off", main.set_bloom, false)
	check("glow disabled in env", main.bloom_env.glow_enabled, false)
	main._settings_cycle(i_bloom)
	check("glow re-enabled", main.bloom_env.glow_enabled, true)
	# fps cycle + engine cap
	main._settings_cycle(i_fps)
	check("fps -> 60", main.set_fps_cap, 60)
	check("Engine.max_fps 60", Engine.max_fps, 60)
	for i in 3: main._settings_cycle(i_fps)  # 120, 144, wrap to 0
	check("fps wraps to unlimited", main.set_fps_cap, 0)
	check("Engine.max_fps 0", Engine.max_fps, 0)
	# particles gate the spawners
	main._settings_cycle(i_particles)
	var n0: int = main.particles.size()
	main.spawn_sparks(Vector2(300, 300), Color.WHITE, 6)
	main.spawn_trail(Vector2(200, 200), Color.WHITE)
	check("sparks blocked while off", main.particles.size(), n0)
	main._settings_cycle(i_particles)
	main.spawn_sparks(Vector2(300, 300), Color.WHITE, 6)
	check("sparks flow while on", main.particles.size(), n0 + 6)
	# shake off kills in-flight shake immediately
	main.add_shake(12.0)
	main._settings_cycle(i_shake)
	check("shake cleared when off", main.shake, 0.0)
	check("shake value string", main.settings_value(i_shake), "OFF")
	# persistence round trip through settings.json: pin known values first
	check("fps value string", main.settings_value(i_fps), "UNLIMITED")
	main.set_bloom = false
	main.set_shake = false
	main.set_particles = false
	main.set_fps_cap = 120
	main._save_settings()
	main.set_bloom = true; main.set_shake = true
	main.set_particles = true; main.set_fps_cap = 0
	main._load_settings()
	check("reloaded bloom", main.set_bloom, false)
	check("reloaded shake", main.set_shake, false)
	check("reloaded particles", main.set_particles, false)
	check("reloaded fps cap", main.set_fps_cap, 120)
	# pause -> O -> settings -> esc -> paused
	main.state = "paused"
	main._handle_pause_input(KEY_O)
	check("pause O opens settings", main.state, "settings")
	check("back = paused", main.settings_back, "paused")
	main._handle_settings_input(KEY_ESCAPE)
	check("esc returns to pause", main.state, "paused")
	# sane in-memory state for the capture frames
	main.set_bloom = true; main.set_shake = true; main.set_particles = true
	main.set_fps_cap = 0
	Engine.max_fps = 0
	main.particles.clear()
	main.state = "menu"
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
