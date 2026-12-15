extends SceneTree
# B10 (T13) verification: timbre-variant pools are baked at setup, play_sound
# jitters pitch within bounds for listed sounds, passes explicit pitches
# through untouched, and the base sfx dict contract (21 players) is intact.

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_range(label: String, v: float, lo: float, hi: float) -> void:
	var ok := v >= lo and v <= hi
	if not ok:
		fails += 1
	print("%-52s got %-16s want [%s, %s]%s %s" % [label, v, lo, hi, " " if ok else "", "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	AudioBus.setup()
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
			quit(1 if fails > 0 else 0)

func run_tests() -> void:
	var sfx: Dictionary = main.get("sfx")
	var pool: Dictionary = main.get("sfx_pool")
	var variants: Dictionary = main.SFX_VARIANTS
	var jitter: Dictionary = main.SFX_JITTER

	# --- pool shape ---
	check("pool keys == SFX_VARIANTS keys", pool.size(), variants.size())
	for n in variants:
		var arr: Array = pool.get(n, [])
		check("pool[%s] size" % n, arr.size(), int(variants[n]))
		if arr.size() > 0:
			check("pool[%s][0] is base player" % n, arr[0] == sfx[n], true)
		var all_bus := true
		for p in arr:
			if (p as AudioStreamPlayer).bus != "Sfx":
				all_bus = false
		check("pool[%s] all on Sfx bus" % n, all_bus, true)

	# --- base dict contract (test_audio pins size 20: 15 + "hit" + "hole"/"hole_collapse" + #8 "parry" + N5 "ship_death") ---
	check("base sfx dict now 21", sfx.size(), 21)  # + "powshot" (2026-12-14: shooting a powerup drop)

	# --- variant streams are genuine alternates (noise re-seed) ---
	var booms: Array = pool["boom"]
	var d0: PackedByteArray = (booms[0] as AudioStreamPlayer).stream.data
	var d1: PackedByteArray = (booms[1] as AudioStreamPlayer).stream.data
	check("boom variants differ (re-seeded)", d0 != d1, true)
	check("boom variant same length", d0.size(), d1.size())

	# --- sfx.gd pitch parameter ---
	var s_base = Sfx.shoot(1.0)
	var s_low = Sfx.shoot(0.5)
	check("shoot pitch param changes data", s_base.data != s_low.data, true)
	check("shoot pitch param keeps length", s_base.data.size(), s_low.data.size())
	var v1 = Sfx.variant("boom", 1.0)
	var v2 = Sfx.variant("boom", 1.0)
	check("variant(boom) re-renders", v1.data != v2.data, true)

	# --- jitter bounds over many plays ---
	for n in jitter:
		var j := float(jitter[n])
		var in_bounds := true
		for i in range(240):
			main.play_sound(String(n))
			# whichever pool member got the play, every member must stay in bounds
			for q in pool.get(n, [sfx[n]]):
				var ps := float((q as AudioStreamPlayer).pitch_scale)
				if ps < 1.0 - j - 1e-6 or ps > 1.0 + j + 1e-6:
					in_bounds = false
		check("jitter[%s] in bounds" % n, in_bounds, true)
		# jitter actually varies (not a constant)
		var seen := {}
		for i in range(60):
			main.play_sound(String(n))
			for q in pool.get(n, [sfx[n]]):
				seen[roundf(float((q as AudioStreamPlayer).pitch_scale) * 1000.0)] = true
		check("jitter[%s] varies" % n, seen.size() > 3, true)

	# --- unlisted sounds stay at 1.0 (denied = consistent UI feedback) ---
	main.play_sound("denied")
	check("denied pitch stays 1.0", float((sfx["denied"] as AudioStreamPlayer).pitch_scale), 1.0)

	# --- explicit pitch passes through untouched (combo chain pitch) ---
	# NOTE: pitch_scale round-trips as float32 — is_equal_approx, never str().
	main.play_sound("combo", 1.234)
	var got_pitch := float((sfx["combo"] as AudioStreamPlayer).pitch_scale)
	var ok := is_equal_approx(got_pitch, 1.234)
	if not ok:
		fails += 1
	print("%-52s got %-16s want %-16s %s" % ["explicit pitch passes through", got_pitch, 1.234, "OK" if ok else "**FAIL**"])

	print("FAILS: %d" % fails)
