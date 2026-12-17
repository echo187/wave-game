extends SceneTree
# ROADMAP §3b deferred v2 — N1(c)+(d) music checks (2026-12-17):
#   N1(c) skill-adaptive intensity helpers on top of the #33 heat layer:
#         skill_factor / danger_skill / heat_step_skill / heat_volume_db /
#         current_skill + heat_target using skill (base danger/heat pins kept)
#   N1(d) boss themes v2: final-phase "c" tracks for bosses 1..8, loop-exact
#         same frame count as each boss b track, audible, distinct; helper
#         mapping a/b/c + fallback path
# No user:// saves are read or written.

var fails := 0
var f := 0

class StubBg:
	func region_for_wave(_w: int) -> int:
		return 1

class StubPlayer:
	var phase_charges := 0
	var graze_meter := 0.0
	var shield_max := 10
	var shield_hp := 10

class StubGame:
	var state := "game"
	var combo := 0
	var lives := 0
	var player = null
	var boss_music_idx := -1
	var music_on := true
	var level := 1
	var heat_on := false
	var enemies: Array = []
	var heat_tracks: Array = [null, 1]
	var bg = null

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-56s got %-20s want %-20s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-56s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 1:
		run_checks()
		print("S3B MUSIC FAILS: %d" % fails)
		print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
		quit(0 if fails == 0 else 1)

func _wav_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return PackedByteArray()
	var out := fa.get_buffer(fa.get_length())
	fa.close()
	return out

func _wav_frames(bytes: PackedByteArray) -> int:
	# gen_music.py writes a standard 44-byte RIFF/WAVE header, 16-bit stereo.
	if bytes.size() < 44:
		return -1
	return (bytes.size() - 44) / 4

func _wav_peak(bytes: PackedByteArray) -> int:
	if bytes.size() < 48:
		return 0
	var peak := 0
	var i := 44
	var n := bytes.size()
	while i + 1 < n:
		var v := absi(bytes.decode_s16(i))
		if v > peak:
			peak = v
		i += 4   # left channel sample (interleaved L/R 16-bit)
	return peak

func run_checks() -> void:
	print("=== §3b deferred v2: N1(c) skill heat + N1(d) boss themes v2 ===")
	var MDS = load("res://music_director.gd")
	var md = MDS.new()
	var src := FileAccess.get_file_as_string("res://music_director.gd")

	# --- N1(c) skill-adaptive intensity helpers ---------------------------
	check("SKILL_DANGER_BONUS constant", MDS.SKILL_DANGER_BONUS, 0.18)
	check("SKILL_HEAT_FLOOR constant", MDS.SKILL_HEAT_FLOOR, 0.35)
	check("SKILL_DB_BONUS constant", MDS.SKILL_DB_BONUS, 1.5)
	check("skill_factor zero", MDS.skill_factor(0, 0, 0), 0.0)
	check("skill_factor max", MDS.skill_factor(12, 3, 6), 1.0)
	check("skill_factor over-max clamps", MDS.skill_factor(999, 99, 999), 1.0)
	check("skill_factor combo only", MDS.skill_factor(6, 0, 0), 0.225)
	check("skill_factor lives only", MDS.skill_factor(0, 3, 0), 0.20)
	check("skill_factor grazes only", MDS.skill_factor(0, 0, 3), 0.175)
	check_true("skill_factor monotonic combo", MDS.skill_factor(8, 1, 1) > MDS.skill_factor(2, 1, 1))
	check_true("skill_factor in 0..1 for odd input", MDS.skill_factor(-5, -2, -9) == 0.0)
	# danger() untouched; danger_skill layers the bonus on top
	check("danger(7,0.5) pinned", md.danger(7, 0.5), 0.5)
	check("danger_skill skill 0 = danger", MDS.danger_skill(7, 0.5, 0.0), 0.5)
	check("danger_skill skill 1 adds 0.18", MDS.danger_skill(7, 0.5, 1.0), 0.68)
	check("danger_skill clamps to 1", MDS.danger_skill(14, 0.0, 1.0), 1.0)
	check("danger_skill clamps skill high", MDS.danger_skill(7, 0.5, 9.0), 0.68)
	# heat_step_skill: same as heat_step at skill 0, floor at high skill
	check("heat_step_skill skill0 matches heat_step", MDS.heat_step_skill(0.2, true, 0.3, 0.0), MDS.heat_step(0.2, true, 0.3))
	check("heat_step_skill holds floor at full skill", MDS.heat_step_skill(0.0, false, 0.1, 1.0), 0.35)
	check("heat_step_skill half skill floor", MDS.heat_step_skill(0.0, false, 0.1, 0.5), 0.175)
	check("heat_step_skill attack above floor", MDS.heat_step_skill(0.0, true, 0.55, 0.5), 0.5)
	check("heat_step_skill full attack", MDS.heat_step_skill(0.0, true, 999.0, 1.0), 1.0)
	check("heat_step_skill zero delta holds", MDS.heat_step_skill(0.4, false, 0.0, 0.0), 0.4)
	# heat volume helper
	check("heat_volume_db silent", MDS.heat_volume_db(0.0, 0.0), -60.0)
	check("heat_volume_db full no skill", MDS.heat_volume_db(1.0, 0.0), -11.0)
	check("heat_volume_db full skill +1.5", MDS.heat_volume_db(1.0, 1.0), -9.5)
	check("heat_volume_db clamps over-range input", MDS.heat_volume_db(1.5, 5.0), -9.5)
	check_true("heat_volume_db never exceeds MUSIC_VOL", MDS.heat_volume_db(1.0, 1.0) <= MDS.MUSIC_VOL)
	check("legacy heat pins kept", MDS.HEAT_ENTER == 0.55 and MDS.HEAT_EXIT == 0.30 and MDS.HEAT_RAMP == 1.6, true)
	check("heat ramp pins kept", MDS.HEAT_ATTACK == 1.1 and MDS.HEAT_RELEASE == 2.4, true)
	check("heat_step release midpoint kept", MDS.heat_step(1.0, false, 1.2), 0.5)
	# current_skill + heat_target with a stub game
	var sg = StubGame.new()
	sg.bg = StubBg.new()
	sg.player = StubPlayer.new()
	md.game = sg
	check("current_skill zero baseline", md.current_skill(), 0.0)
	sg.combo = 12
	sg.lives = 3
	sg.player.phase_charges = 6
	sg.player.graze_meter = 36.0
	check("current_skill reads combo/lives/graze", md.current_skill(), 1.0)
	# base danger at 10 foes, 0.7 shield = 0.5279 (< 0.55); skill pushes over
	sg.combo = 0
	sg.lives = 0
	sg.player.phase_charges = 0
	sg.player.graze_meter = 0.0
	sg.player.shield_max = 10
	sg.player.shield_hp = 7
	sg.heat_on = false
	sg.enemies = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	check("heat_target false at low skill", md.heat_target(), false)
	sg.combo = 12
	sg.lives = 3
	sg.player.phase_charges = 6
	sg.player.graze_meter = 36.0
	check("heat_target true when skill pushes danger", md.heat_target(), true)
	sg.enemies = []
	check("heat_target stays false with empty field", md.heat_target(), false)
	md.game = null

	# --- N1(d) boss themes v2 helpers + files ------------------------------
	check("BOSS_PHASE3_SUFFIX", MDS.BOSS_PHASE3_SUFFIX, "c")
	check("phase 1 variant a", MDS.boss_variant_for_phase(1), "a")
	check("phase 2 variant b", MDS.boss_variant_for_phase(2), "b")
	check("phase 3 variant c", MDS.boss_variant_for_phase(3), "c")
	check("phase 9 variant c", MDS.boss_variant_for_phase(9), "c")
	check("phase 0 variant a", MDS.boss_variant_for_phase(0), "a")
	check("boss_track_path 3 phase 3", MDS.boss_track_path(3, 3), "res://assets/music/boss_3_c.wav")
	check("boss_track_path 5 phase 1", MDS.boss_track_path(5, 1), "res://assets/music/boss_5_a.wav")
	check("boss_track_path 2 phase 2", MDS.boss_track_path(2, 2), "res://assets/music/boss_2_b.wav")
	check("fallback phase 3 -> b", MDS.boss_track_path_fallback(4, 3), "res://assets/music/boss_4_b.wav")
	check("fallback phase 2 -> b", MDS.boss_track_path_fallback(4, 2), "res://assets/music/boss_4_b.wav")
	check("fallback phase 1 -> a", MDS.boss_track_path_fallback(4, 1), "res://assets/music/boss_4_a.wav")
	for idx in range(1, 9):
		var bp := "res://assets/music/boss_%d_b.wav" % idx
		var cp := "res://assets/music/boss_%d_c.wav" % idx
		var b_bytes := _wav_bytes(bp)
		var c_bytes := _wav_bytes(cp)
		check("boss %d c.wav exists" % idx, c_bytes.size() > 44, true)
		if c_bytes.size() <= 44 or b_bytes.size() <= 44:
			continue
		check("boss %d c frames = b frames" % idx, _wav_frames(c_bytes), _wav_frames(b_bytes))
		check("boss %d c channels 2" % idx, c_bytes.decode_u16(22), 2)
		check("boss %d c rate 44100" % idx, c_bytes.decode_u32(24), 44100)
		check("boss %d c bits 16" % idx, c_bytes.decode_u16(34), 16)
		var c_peak := _wav_peak(c_bytes)
		check_true("boss %d c audible (>100)" % idx, c_peak > 100)
		check_true("boss %d c below clip (<=32000)" % idx, c_peak <= 32000)
		check_true("boss %d c differs from b" % idx, c_bytes != b_bytes)
	# source checks
	check_true("source: skill_factor", src.find("static func skill_factor(") >= 0)
	check_true("source: danger_skill", src.find("static func danger_skill(") >= 0)
	check_true("source: heat_step_skill", src.find("static func heat_step_skill(") >= 0)
	check_true("source: heat_volume_db", src.find("static func heat_volume_db(") >= 0)
	check_true("source: current_skill", src.find("func current_skill()") >= 0)
	check_true("source: boss_variant_for_phase", src.find("static func boss_variant_for_phase(") >= 0)
	check_true("source: boss_track_path_fallback", src.find("static func boss_track_path_fallback(") >= 0)
	check_true("heat_target calls danger_skill", src.find("danger_skill(game.enemies.size(), frac, current_skill())") >= 0)
	# all 8 c tracks load via wave path helper
	check("gen tool exists", FileAccess.file_exists("res://tools/gen_boss_v2.py"), true)
