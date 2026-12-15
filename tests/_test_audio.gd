extends SceneTree
# ROADMAP item 6 verification: bus layout + master chain (EQ10 > Compressor >
# Limiter), Music/Sfx bus effects + trims, player routing, max_polyphony,
# the duck envelope through the real play_sound("crash") hook, and setup
# idempotency across repeated calls + a scene reload (_ready runs setup again).

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-48s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	AudioBus.setup()
	AudioBus.setup()   # idempotent: no stacked buses/effects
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
		5:
			duck_test()
		8:
			quit(1 if fails > 0 else 0)

func run_tests() -> void:
	# --- layout ---
	check("bus count (2x setup + reload)", AudioServer.bus_count, 3)
	check("Music sends to Master", AudioServer.get_bus_send(AudioBus.bus_index("Music")), "Master")
	check("Sfx sends to Master", AudioServer.get_bus_send(AudioBus.bus_index("Sfx")), "Master")
	# --- master chain: EQ10 > Compressor > Limiter, in order ---
	check("master effect count", AudioServer.get_bus_effect_count(0), 3)
	var e0 = AudioServer.get_bus_effect(0, 0)
	var e1 = AudioServer.get_bus_effect(0, 1)
	var e2 = AudioServer.get_bus_effect(0, 2)
	check("master fx[0] is EQ10", e0.get_class(), "AudioEffectEQ10")
	check("master fx[1] is Compressor", e1.get_class(), "AudioEffectCompressor")
	check("master fx[2] is Limiter", e2.get_class(), "AudioEffectLimiter")
	check("master EQ 31Hz", e0.get("band_db/31_hz"), AudioBus.MASTER_EQ["band_db/31_hz"])
	check("master EQ 16kHz", e0.get("band_db/16000_hz"), AudioBus.MASTER_EQ["band_db/16000_hz"])
	check("comp threshold", e1.threshold, AudioBus.COMP_THRESHOLD_DB)
	check("comp ratio", e1.ratio, AudioBus.COMP_RATIO)
	check("limiter ceiling", e2.ceiling_db, AudioBus.LIMITER_CEILING_DB)
	check("limiter threshold", e2.threshold_db, AudioBus.LIMITER_THRESHOLD_DB)
	# --- music bus: EQ10 carve + trim ---
	var mi := AudioBus.bus_index("Music")
	check("music bus volume", AudioServer.get_bus_volume_db(mi), AudioBus.MUSIC_TRIM_DB)
	check("music fx count", AudioServer.get_bus_effect_count(mi), 1)
	var meq = AudioServer.get_bus_effect(mi, 0)
	check("music fx is EQ10", meq.get_class(), "AudioEffectEQ10")
	check("music EQ 125Hz carve", meq.get("band_db/125_hz"), AudioBus.MUSIC_EQ["band_db/125_hz"])
	check("music EQ 8kHz lift", meq.get("band_db/8000_hz"), AudioBus.MUSIC_EQ["band_db/8000_hz"])
	# --- sfx bus: high-pass + trim ---
	var si := AudioBus.bus_index("Sfx")
	check("sfx bus volume", AudioServer.get_bus_volume_db(si), AudioBus.SFX_TRIM_DB)
	check("sfx fx count", AudioServer.get_bus_effect_count(si), 1)
	var hp = AudioServer.get_bus_effect(si, 0)
	check("sfx fx is HighPass", hp.get_class(), "AudioEffectHighPassFilter")
	check("sfx highpass cutoff", hp.cutoff_hz, AudioBus.SFX_HIGHPASS_HZ)
	# --- player routing (main._ready created these) ---
	var mp = main.get("music_player")
	check("music_player bus", mp.bus, "Music")
	check("music_player playing", mp.is_playing(), true)
	var sfxmap: Dictionary = main.get("sfx")
	check("sfx player count", sfxmap.size(), 21)  # 15 + "hit" + #36 "hole"/"hole_collapse" + #8 "parry" + N5 "ship_death" + "powshot" (2026-12-14)
	var all_sfx := true
	for k in sfxmap:
		if (sfxmap[k] as AudioStreamPlayer).bus != "Sfx":
			all_sfx = false
	check("all sfx on Sfx bus", all_sfx, true)
	check("shoot polyphony", (sfxmap["shoot"] as AudioStreamPlayer).max_polyphony, 4)
	check("enemy_shot polyphony", (sfxmap["enemy_shot"] as AudioStreamPlayer).max_polyphony, 3)
	check("essence polyphony", (sfxmap["essence"] as AudioStreamPlayer).max_polyphony, 3)
	check("boom polyphony", (sfxmap["boom"] as AudioStreamPlayer).max_polyphony, 2)
	check("buy polyphony (default)", (sfxmap["buy"] as AudioStreamPlayer).max_polyphony, 1)

func duck_test() -> void:
	var mi := AudioBus.bus_index("Music")
	main.play_sound("crash")   # real hook: -6 dB for 1.2 s
	var v0 := AudioServer.get_bus_volume_db(mi)
	check("crash dips music bus", v0 < AudioBus.MUSIC_TRIM_DB - 4.0, true)
	# deterministic release: simulate the 1.2 s window elapsing in one step
	main._update_duck(5.0)
	var v1 := AudioServer.get_bus_volume_db(mi)
	check("duck recovers to trim", is_equal_approx(v1, AudioBus.MUSIC_TRIM_DB), true)
	check("duck state cleared", main.duck_db, 0.0)
