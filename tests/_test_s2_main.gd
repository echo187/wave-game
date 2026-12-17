extends SceneTree
# ROADMAP §2 main/hud/meta integration checks (2026-12-17):
#   #25 F4 wireframe toggle + #26 boss FOV kick + #27 particle budget presets
#   #28 plume region tint + #29 damage vignette / boss-phase chromatic kick
#   #30 F10 minimal HUD + #31 ui_hover/ui_click + pan wiring
#   #33 heat_step hook + #34 SFX duck + #35 air/plume hooks + #36 GRAVITON LENS
# No user:// saves are written (start_game/new_game are not called).

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_FLOAT, TYPE_INT] and typeof(want) in [TYPE_FLOAT, TYPE_INT]:
		ok = absf(float(got) - float(want)) <= 0.001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-54s got %-20s want %-20s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-54s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 4:
		run_checks()
		print("S2 MAIN FAILS: %d" % fails)
		print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
		if process_frame.is_connected(_on_frame):
			process_frame.disconnect(_on_frame)
		quit(0 if fails == 0 else 1)

func run_checks() -> void:
	print("=== §2 main/hud/meta integration ===")
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	var ssrc := FileAccess.get_file_as_string("res://bullet_time.gdshader")
	var metasrc := FileAccess.get_file_as_string("res://meta.gd")
	var meta = root.get_node("Meta")

	# --- #31/#36 SFX defs + base stream + positional pan ------------------
	var sfxmap: Dictionary = main.get("sfx")
	check("sfx player count", sfxmap.size(), 24)
	for k in ["ui_hover", "ui_click", "hole_infall"]:
		check("%s mapped" % k, sfxmap.has(k), true)
		check_true("%s base stream meta" % k, sfxmap[k].has_meta("base_stream"))
	var sp: AudioStreamPlayer = sfxmap["ui_hover"]
	var base_stream = sp.get_meta("base_stream")
	main.play_sound("ui_hover", 1.0, -0.5)
	check_true("panned play swaps to stereo stream", sp.stream != base_stream and sp.stream.stereo)
	check_true("panned stream data differs", sp.stream.data != base_stream.data)
	main.play_sound("ui_hover", 1.0, 0.0)
	check_true("unpanned play restores base stream", sp.stream == base_stream)
	main.play_sound_at("ui_hover", 100.0)
	check_true("play_sound_at pans by x", sp.stream != base_stream and sp.stream.stereo)
	main.play_sound("ui_hover", 1.0, 0.0)
	check_true("main uses positional pan", msrc.find("play_sound_at(\"hit\"") >= 0)
	check_true("UI hover wired in menus", msrc.find("play_sound(\"ui_hover\")") >= 0)
	check_true("UI click wired in menus", msrc.find("play_sound(\"ui_click\")") >= 0)

	# --- #34 SFX sidechain duck -------------------------------------------
	var si := AudioBus.bus_index(AudioBus.SFX_BUS)
	check_true("Sfx bus exists", si >= 0)
	if si >= 0:
		var base_db: float = main.sfx_base_db()
		var old_db := AudioServer.get_bus_volume_db(si)
		main.sfx_duck_left = 0.0
		main.sfx_duck_db = 0.0
		main.duck_sfx(-5.0, 1.4)
		check("duck timer full", main.sfx_duck_left, 1.4)
		check("duck bus trimmed -5 dB", AudioServer.get_bus_volume_db(si), base_db - 5.0)
		main._update_sfx_duck(0.7)
		check("duck release midpoint -2.5 dB", AudioServer.get_bus_volume_db(si), base_db - 2.5)
		main._update_sfx_duck(0.8)
		check("duck released to base", AudioServer.get_bus_volume_db(si), base_db)
		check("duck state cleared", main.sfx_duck_db, 0.0)
		AudioServer.set_bus_volume_db(si, old_db)
	check_true("boss stinger ducks SFX", msrc.find("func start_boss_music") >= 0 and msrc.find("duck_sfx()   # #34") >= 0)

	# --- #33 heat_step hook ----------------------------------------------
	check_true("heat uses skill-adaptive heat_step", msrc.find("heat_step_skill(heat_level, want, delta, skill)") >= 0 and msrc.find("heat_volume_db(heat_level, skill)") >= 0)

	# --- #25 wireframe + #26 boss FOV kick --------------------------------
	var w3d = main.world3d
	check_true("world3d exists", w3d != null)
	if w3d != null:
		w3d.set_wireframe(false)
		var wf_on: bool = main.toggle_wireframe()
		check("toggle_wireframe returns on", wf_on, true)
		check("world3d wireframe on", w3d.wireframe, true)
		check("toggle_wireframe returns off", main.toggle_wireframe(), false)
		check("world3d wireframe off", w3d.wireframe, false)
	check_true("F4/F10 key bindings present", msrc.find("KEY_F4") >= 0 and msrc.find("KEY_F10") >= 0)

	# --- #29 damage vignette + boss-phase chromatic kick ------------------
	main.damage_vignette = 1.0
	main.boss_phase_kick = 1.0
	main.decay_presentation(0.1)
	check("vignette decays at 2.6/s", main.damage_vignette, 0.74)
	check("boss kick decays at 2.4/s", main.boss_phase_kick, 0.76)
	check_true("damage triggers vignette (>=3 sites)", msrc.count("damage_vignette = 1.0") >= 3)
	check_true("hud has damage vignette texture", hsrc.find("damage_vignette_tex") >= 0)
	check_true("hud draws damage vignette", hsrc.find("game.damage_vignette > 0.001") >= 0)
	check_true("shader has chroma uniform", ssrc.find("uniform float chroma") >= 0 and ssrc.find("if (chroma > 0.0001") >= 0)
	check_true("_update_bullet_time drives chroma", msrc.find("set_shader_parameter(\"chroma\", ck)") >= 0)
	main.damage_vignette = 0.0
	main.boss_phase_kick = 1.0
	if main.bt_mat != null:
		main.boss_phase_kick = 1.0
		main._update_bullet_time()
		check("chroma pulse = 0.01 at full kick", main.bt_mat.get_shader_parameter("chroma"), 0.01)
		main.boss_phase_kick = 0.0
		main._update_bullet_time()
		check("chroma returns to 0", main.bt_mat.get_shader_parameter("chroma"), 0.0)
	else:
		check_true("bt_mat exists", false)
	# boss phase transition fires FOV kick + chroma + duck
	main.boss_phase_kick = 0.0
	main.sfx_duck_left = 0.0
	main.sfx_duck_db = 0.0
	if w3d != null:
		w3d.boss_fov_t = 0.0
	main.boss_phase_music(2)
	check("boss phase 2 sets chroma kick", main.boss_phase_kick, 1.0)
	if w3d != null:
		check("boss phase 2 sets FOV kick", w3d.boss_fov_t, 1.0)
	check_true("boss phase 2 ducks SFX", main.sfx_duck_left > 0.0)
	if w3d != null:
		w3d.boss_fov_t = 0.0
	main.boss_phase_kick = 0.0
	main.sfx_duck_left = 0.0
	main.sfx_duck_db = 0.0
	if si >= 0:
		main._update_sfx_duck(0.0)
	check_true("boss entrance calls FOV kick", msrc.find("world3d.boss_fov_kick(1.0)") >= 0)
	check_true("boss trigger sets chroma kick", msrc.find("boss_phase_kick = maxf(boss_phase_kick, 0.6)") >= 0)

	# --- #30 minimal HUD --------------------------------------------------
	main.minimal_hud = false
	check("minimal HUD toggles on", main.toggle_minimal_hud(), true)
	check("minimal HUD flag on", main.minimal_hud, true)
	check("minimal HUD toggles off", main.toggle_minimal_hud(), false)
	check("minimal HUD flag off", main.minimal_hud, false)
	check_true("hud skips game HUD when minimal", hsrc.find("if game.minimal_hud:") >= 0)
	check_true("hud hides crosshair when minimal", hsrc.find("not game.minimal_hud") >= 0)

	# --- #30 shop split into shop_ui.gd -----------------------------------
	check_true("shop_ui instance exists", main.shop_ui != null)
	check("shop_ui forge rows matches", main._forge_rows().size(), main.shop_ui.forge_rows().size())
	check_true("main shop acts delegate to shop_ui", msrc.find("shop_ui.handle_acts(acts)") >= 0)

	# --- #27 particle budget presets --------------------------------------
	check("budget at 60 fps", main.particle_budget_for_fps(60.0), 1.0)
	check("budget at 50 fps", main.particle_budget_for_fps(50.0), 0.7)
	check("budget at 30 fps", main.particle_budget_for_fps(30.0), 0.45)
	check("budget count halves at 0.5", main.budget_count(10), 10)
	main.particle_budget = 0.5
	main._particle_budget_i = 0
	check("budget_count(10) at 0.5", main.budget_count(10), 5)
	check("budget_count(1) stays 1", main.budget_count(1), 1)
	var pn0: int = main.particles.size()
	main.spawn_sparks(Vector2(640, 360), Color.WHITE, 10)
	check("spawn_sparks honours 0.5 budget", main.particles.size() - pn0, 5)
	main._particle_budget_i = 0
	var pn1: int = main.particles.size()
	main.spawn_trail(Vector2(640, 360), Color.WHITE)
	main.spawn_trail(Vector2(640, 360), Color.WHITE)
	check("spawn_trail throttles at 0.5", main.particles.size() - pn1, 1)
	main.particle_budget = 1.0
	main._particle_budget_i = 0
	var pn2: int = main.particles.size()
	main.spawn_particle(Vector2(640, 360), Color.WHITE)
	check("spawn_particle at full budget", main.particles.size() - pn2, 1)
	while main.particles.size() > pn0:
		var pp = main.particles.pop_back()
		if is_instance_valid(pp):
			pp.queue_free()

	# --- #35 plume tint hook ----------------------------------------------
	check_true("region sync retints plume", msrc.find("player.sync_plume_tint()") >= 0)
	check_true("hover sparks use plume tint", msrc.find("player.plume_tint.lerp(") >= 0)

	# --- #36 GRAVITON LENS meta row + BlackHole pull radius ----------------
	var grav_row: Dictionary = {}
	for row in meta.UPGRADES:
		if str(row.get("id", "")) == "graviton":
			grav_row = row
	check_true("graviton catalog row exists", not grav_row.is_empty())
	if not grav_row.is_empty():
		check("graviton max", grav_row.get("max", 0), 3)
		check("graviton base", grav_row.get("base", 0), 60)
	check_true("recompute reads graviton rank", metasrc.find("hole_pull_mult = 1.0 + 0.10 * rank_of(\"graviton\")") >= 0)
	var old_mult: float = meta.hole_pull_mult
	meta.hole_pull_mult = 1.2
	var BH = load("res://blackhole.gd")
	var bh = BH.new()
	check("blackhole pull_mult reads Meta", bh.pull_mult(), 1.2)
	check("blackhole pull_r = 300 * 1.2", bh.pull_r(), 360.0)
	bh.free()
	meta.hole_pull_mult = old_mult
