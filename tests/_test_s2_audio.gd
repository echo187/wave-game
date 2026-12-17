extends SceneTree
# ROADMAP §2 audio checks (2026-12-17):
#   #31 SFX: UI sound family (ui_hover / ui_click), #36 hole_infall clip,
#       Sfx.variant mapping, positional stereo pan helper (Sfx.panned,
#       Sfx.pan_for_x) + bounded pan cache, source stream unchanged
#   #34 bus mixing: Sfx sidechain duck math in AudioBus
#   #33 adaptive heat layer: asymmetric attack/release ramp helper
#   #32 music: region-0 movement 0 is the installed N1(b) score (res://music.wav)
# No user:// saves are read or written.

var fails := 0
var f := 0

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-56s got %-20s want %-20s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 1:
		run_checks()
		quit(1 if fails > 0 else 0)

func _peak(data: PackedByteArray) -> int:
	var m := 0
	var n := data.size() / 2
	for i in n:
		m = maxi(m, absi(data.decode_s16(i * 2)))
	return m

func _peak_lr(data: PackedByteArray) -> Vector2i:
	var pl := 0
	var pr := 0
	var n := data.size() / 4
	for i in n:
		pl = maxi(pl, absi(data.decode_s16(i * 4)))
		pr = maxi(pr, absi(data.decode_s16(i * 4 + 2)))
	return Vector2i(pl, pr)

func run_checks() -> void:
	print("=== §2 audio (#31, #32, #33, #34) ===")
	var ssrc := FileAccess.get_file_as_string("res://sfx.gd")
	var bsrc := FileAccess.get_file_as_string("res://audio_bus.gd")
	var msrc := FileAccess.get_file_as_string("res://music_director.gd")
	var MDS = load("res://music_director.gd")
	var md = MDS.new()

	# --- #31 new clips + variant mapping --------------------------------
	var clips := {
		"ui_hover": Sfx.ui_hover(),
		"ui_click": Sfx.ui_click(),
		"hole_infall": Sfx.hole_infall(),
	}
	for k in clips:
		var w: AudioStreamWAV = clips[k]
		check("%s stream exists" % k, w != null, true)
		check("%s 16-bit" % k, w.format, AudioStreamWAV.FORMAT_16_BITS)
		check("%s rate 44100" % k, w.mix_rate, Sfx.RATE)
		check("%s mono" % k, w.stereo, false)
		check("%s data non-empty" % k, w.data.size() > 100, true)
		check("%s data even" % k, w.data.size() % 2, 0)
		var dur := float(w.data.size() / 2) / float(Sfx.RATE)
		check("%s duration sane" % k, dur > 0.02 and dur < 1.0, true)
		check("%s audible peak" % k, _peak(w.data) > 100, true)
		check("%s peak below clip" % k, _peak(w.data) <= 31700, true)
		var v: AudioStreamWAV = Sfx.variant(k)
		check("%s variant non-null" % k, v != null, true)
		check("%s variant same length" % k, v.data.size(), w.data.size())
	check("ui_click longer than ui_hover",
			clips["ui_click"].data.size() > clips["ui_hover"].data.size(), true)
	check("source: ui_hover synth", ssrc.find("static func ui_hover") >= 0, true)
	check("source: ui_click synth", ssrc.find("static func ui_click") >= 0, true)
	check("source: hole_infall synth", ssrc.find("static func hole_infall") >= 0, true)
	check("source: variant maps ui_hover", ssrc.find("\"ui_hover\": return ui_hover(p)") >= 0, true)
	check("source: variant maps ui_click", ssrc.find("\"ui_click\": return ui_click(p)") >= 0, true)
	check("source: variant maps hole_infall", ssrc.find("\"hole_infall\": return hole_infall(p)") >= 0, true)

	# --- #31 positional pan helpers -------------------------------------
	check("pan_for_x left edge", Sfx.pan_for_x(0.0), -0.75)
	check("pan_for_x right edge", Sfx.pan_for_x(1280.0), 0.75)
	check("pan_for_x centre", Sfx.pan_for_x(640.0), 0.0)
	check("pan_for_x clamps low", Sfx.pan_for_x(-500.0), -0.75)
	check("pan_for_x clamps high", Sfx.pan_for_x(9000.0), 0.75)
	check("pan_for_x strength", Sfx.pan_for_x(1280.0, 1280.0, 0.5), 0.5)
	check("pan_for_x zero width", Sfx.pan_for_x(640.0, 0.0), 0.0)
	var base: AudioStreamWAV = Sfx.ui_click()
	var base_before: PackedByteArray = base.data.duplicate()
	var pl := Sfx.panned(base, -1.0, "t_left")
	var pr := Sfx.panned(base, 1.0, "t_right")
	var pc := Sfx.panned(base, 0.0, "t_center")
	check("panned mono -> stereo", pl.stereo, true)
	check("panned keeps format", pl.format, AudioStreamWAV.FORMAT_16_BITS)
	check("panned keeps rate", pl.mix_rate, base.mix_rate)
	check("panned doubles data", pl.data.size(), base.data.size() * 2)
	check("panned does not mutate source", base.data == base_before, true)
	check("panned source stays mono", base.stereo, false)
	var lk := _peak_lr(pl.data)
	var rk := _peak_lr(pr.data)
	var ck := _peak_lr(pc.data)
	check("pan left: left loud", lk.x > 100, true)
	check("pan left: right silent", lk.y, 0)
	check("pan right: right loud", rk.y > 100, true)
	check("pan right: left silent", rk.x, 0)
	check("pan centre: L == R", ck.x, ck.y)
	check("pan centre: audible", ck.x > 100, true)
	var left_peak := _peak_lr(Sfx.panned(base, -7.0, "t_clamp_lo").data)
	var right_peak := _peak_lr(Sfx.panned(base, 7.0, "t_clamp_hi").data)
	check("pan clamps left (-7 -> -1)", left_peak.x > 100 and left_peak.y == 0, true)
	check("pan clamps right (7 -> +1)", right_peak.y > 100 and right_peak.x == 0, true)
	check("panned null guard", Sfx.panned(null, 0.5), null)
	check("panned cached stream reused", Sfx.panned(base, -1.0, "t_left") == pl, true)
	var cache_full_ok := true
	for i in Sfx.PAN_CACHE_MAX + 20:
		Sfx.panned(base, 0.1, "t_cache_%d" % i)
	if Sfx._pan_cache.size() > Sfx.PAN_CACHE_MAX:
		cache_full_ok = false
	check("pan cache stays bounded", cache_full_ok, true)
	check("source: panned helper", ssrc.find("static func panned(stream: AudioStreamWAV, pan: float, cache_key: String = \"\") -> AudioStreamWAV:") >= 0, true)
	check("source: pan_for_x helper", ssrc.find("static func pan_for_x(x: float, width: float = 1280.0, strength: float = 0.75) -> float:") >= 0, true)

	# --- #34 Sfx sidechain duck math ------------------------------------
	check("duck: no window -> 0", AudioBus.sfx_duck_curve(0.0, 1.4, -5.0), 0.0)
	check("duck: full window -> depth", AudioBus.sfx_duck_curve(1.4, 1.4, -5.0), -5.0)
	check("duck: half window -> half", AudioBus.sfx_duck_curve(0.7, 1.4, -5.0), -2.5)
	check("duck: clamps over-window", AudioBus.sfx_duck_curve(9.0, 1.4, -5.0), -5.0)
	check("duck: depth floor -18", AudioBus.sfx_duck_curve(1.4, 1.4, -99.0), AudioBus.SFX_DUCK_MIN_DB)
	check("duck: positive depth ignored", AudioBus.sfx_duck_curve(1.4, 1.4, 3.0), 0.0)
	check("duck: zero dur ignored", AudioBus.sfx_duck_curve(1.0, 0.0, -5.0), 0.0)
	check("sfx_bus_db: base at rest", AudioBus.sfx_bus_db(-1.5, 0.0, 1.4, -5.0), -1.5)
	check("sfx_bus_db: base + depth", AudioBus.sfx_bus_db(-1.5, 1.4, 1.4, -5.0), -6.5)
	check("sfx_bus_db: slider base honoured", AudioBus.sfx_bus_db(-7.5, 0.7, 1.4, -5.0), -10.0)
	check("SFX_DUCK_DB constant", AudioBus.SFX_DUCK_DB, -5.0)
	check("SFX_DUCK_TIME constant", AudioBus.SFX_DUCK_TIME, 1.4)
	check("source: AudioBus duck helpers", bsrc.find("static func sfx_bus_db") >= 0 and bsrc.find("static func sfx_duck_curve") >= 0, true)

	# --- #33 heat ramp tuning -------------------------------------------
	check("heat: attack constant", MDS.HEAT_ATTACK, 1.1)
	check("heat: release constant", MDS.HEAT_RELEASE, 2.4)
	check("heat: attack faster than release", MDS.HEAT_ATTACK < MDS.HEAT_RELEASE, true)
	check("heat: legacy ramp kept", MDS.HEAT_RAMP, 1.6)
	check("heat: enter/exit pinned values", MDS.HEAT_ENTER == 0.55 and MDS.HEAT_EXIT == 0.30, true)
	var atk_half: float = MDS.heat_step(0.0, true, 0.55)
	var rel_half: float = MDS.heat_step(1.0, false, 0.55)
	check("heat: rises in attack window", atk_half, 0.5)
	check("heat: attack outpaces release", atk_half > 1.0 - rel_half, true)
	check("heat: full attack reaches 1", MDS.heat_step(0.0, true, 999.0), 1.0)
	check("heat: full release reaches 0", MDS.heat_step(1.0, false, 999.0), 0.0)
	check("heat: release midpoint", MDS.heat_step(1.0, false, 1.2), 0.5)
	check("heat: clamps high input", MDS.heat_step(5.0, false, 0.0), 1.0)
	check("heat: clamps low input", MDS.heat_step(-2.0, true, 0.0), 0.0)
	check("heat: zero delta holds", MDS.heat_step(0.4, true, 0.0), 0.4)
	check("danger formula unchanged", md.danger(7, 0.5), 0.5)
	check("source: heat_step helper", msrc.find("static func heat_step(level: float, want: bool, delta: float) -> float:") >= 0, true)

	# --- #32 region-0 score installed -----------------------------------
	var mf := FileAccess.open("res://music.wav", FileAccess.READ)
	check("music.wav exists", mf != null, true)
	if mf != null:
		check("music.wav is full region-0 score (>5 MB)", mf.get_length() > 5000000, true)
		mf.close()
	var af := FileAccess.open("res://archive/music_v0_handmade_19s.wav", FileAccess.READ)
	check("old handmade archived", af != null, true)
	if af != null:
		check("archive is old short clip (<2 MB)", af.get_length() < 2000000, true)
		af.close()
	var main_src := FileAccess.get_file_as_string("res://main.gd")
	check("main loads music.wav as movement 0", main_src.find("music_tracks.append(Music.load_wav(\"res://music.wav\"))") >= 0, true)

	print("§2 AUDIO FAILS: %d" % fails)
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
