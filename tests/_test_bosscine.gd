extends SceneTree
# Tier 2 #16 (2026-12-16) — boss death cinematic beat + entrance name-card:
#   - Game.BOSS_DEATH_SLOW_DUR 0.30 / BOSS_DEATH_SLOW_SCALE 0.35,
#     BOSS_DEATH_SHARDS 14 / BOSS_DEATH_SHARD_VALUE 5 / SPREAD 95, BOSS_CARD_DUR 2.4
#   - boss_cine_active / _boss_death_beat / _decay_boss_cine: free slow-mo beat
#     (play only, chrono meter untouched), radial shard burst at the kill site,
#     slowmo_target priority (chrono > break/boss beat > adrenaline), re-trigger
#     takes max not sum, decays in play only
#   - _show_boss_card / boss_card_active / boss_card_alpha / boss_card_slide /
#     _decay_boss_card: play only, fade-in/hold/fade-out curve, slide-in curve
#   - _boss_weapon_name helper (known weapon -> BOSS_WEAPONS name, unknown upper)
#   - live step_game: boss trigger shows the card (solo "SOLSTICE" /
#     "DROPS TWIN FANG"; duo "MERKABA WARDEN & LATTICE TITAN" /
#     "DROPS NOVA BURST + LATTICE BEAM"); solo, duo-partner and primary boss
#     deaths all fire the beat + shard burst
#   - source wiring: main death/trigger lines, hud _draw_boss_card
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = absf(float(got) - float(want)) <= 0.0001
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
		1:
			main.set_tutorial = false
			main.start_game()
			main.tut_show = ""
			main.tut_queue.clear()
			main.warp_t = 0.0
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func _play_ready() -> void:
	main.state = "game"
	main.tut_show = ""
	main.tut_queue.clear()
	main.music_on = false
	main.set_process(false)
	main.director_cd = 100000000
	main.boss = null
	main.boss2 = null
	main.warp_t = 0.0
	main.player.invuln = 100000
	# fresh presentation counters per scenario
	main.boss_card_t = 0.0
	main.boss_card_name = ""
	main.boss_card_sub = ""
	main.boss_card_count = 0
	main.boss_cine_t = 0.0
	main.boss_cine_count = 0

func run_checks() -> void:
	print("=== Tier 2 #16 boss death cinematic beat + name-card ===")
	var G = root.get_node("Game")
	main.set_process(false)
	main.music_on = false
	main.director_cd = 100000000
	main.player.invuln = 100000

	# --- constants ------------------------------------------------------------
	check("BOSS_DEATH_SLOW_DUR", G.BOSS_DEATH_SLOW_DUR, 0.30)
	check("BOSS_DEATH_SLOW_SCALE", G.BOSS_DEATH_SLOW_SCALE, 0.35)
	check("BOSS_DEATH_SHARDS", G.BOSS_DEATH_SHARDS, 14)
	check("BOSS_DEATH_SHARD_VALUE", G.BOSS_DEATH_SHARD_VALUE, 5)
	check("BOSS_DEATH_SHARD_SPREAD", G.BOSS_DEATH_SHARD_SPREAD, 95.0)
	check("BOSS_CARD_DUR", G.BOSS_CARD_DUR, 2.4)

	# --- weapon-name helper ---------------------------------------------------
	check("weapon name twin_fang", main._boss_weapon_name("twin_fang"), "TWIN FANG")
	check("weapon name lattice_beam", main._boss_weapon_name("lattice_beam"), "LATTICE BEAM")
	check("unknown weapon upper", main._boss_weapon_name("foo"), "FOO")

	# --- name-card guards + curves -------------------------------------------
	main.state = "title"
	main.boss_card_t = 0.0
	main.boss_card_count = 0
	check("card refused outside play", main._show_boss_card("X", "Y", Color.WHITE, 2.0), false)
	check("card count unchanged", main.boss_card_count, 0)
	check("card timer 0 outside play", main.boss_card_t, 0.0)
	check("card inactive outside play", main.boss_card_active(), false)
	main.state = "game"
	check("card shown in play", main._show_boss_card("TEST BOSS", "DROPS THING", Color(1.0, 0.82, 0.35), 2.0), true)
	check("card count 1", main.boss_card_count, 1)
	check("card name set", main.boss_card_name, "TEST BOSS")
	check("card sub set", main.boss_card_sub, "DROPS THING")
	check("card dur set", main.boss_card_dur, 2.0)
	check("card timer = dur", main.boss_card_t, 2.0)
	check("card active", main.boss_card_active(), true)
	# alpha: p = t / dur -> at start p=1 a=0, hold a=1, last 20% fades, t=0 a=0
	check("alpha at start 0", main.boss_card_alpha(), 0.0)
	main.boss_card_t = 1.8   # p = 0.9 -> fade-in done
	check("alpha after fade-in 1", main.boss_card_alpha(), 1.0)
	main.boss_card_t = 1.0   # p = 0.5 hold
	check("alpha hold 1", main.boss_card_alpha(), 1.0)
	main.boss_card_t = 0.2   # p = 0.1 -> half fade-out
	check("alpha fade-out half", main.boss_card_alpha(), 0.5)
	main.boss_card_t = 0.0
	check("alpha at end 0", main.boss_card_alpha(), 0.0)
	# slide: 0 at start -> 1 after first 10%
	main.boss_card_t = 2.0
	check("slide at start 0", main.boss_card_slide(), 0.0)
	main.boss_card_t = 1.9   # p = 0.95 -> half way in
	check("slide half way", main.boss_card_slide(), 0.5)
	main.boss_card_t = 1.7   # p = 0.85 -> fully in
	check("slide fully in 1", main.boss_card_slide(), 1.0)
	main.boss_card_t = 0.0
	check("slide idle 1", main.boss_card_slide(), 1.0)
	# decay: play only
	main.boss_card_t = 1.0
	main.state = "title"
	main._decay_boss_card(0.5)
	check("card no decay outside play", main.boss_card_t, 1.0)
	main.state = "game"
	main._decay_boss_card(0.4)
	check("card decays in play", main.boss_card_t, 0.6)
	main._decay_boss_card(5.0)
	check("card clamps at 0", main.boss_card_t, 0.0)
	check("card inactive at 0", main.boss_card_active(), false)
	main.boss_card_name = ""
	main.boss_card_sub = ""

	# --- death beat guards + helper math -------------------------------------
	main.state = "title"
	main.boss_cine_t = 0.0
	main.boss_cine_count = 0
	var sh_start: int = main.shards.size()
	check("beat refused outside play", main._boss_death_beat(Vector2(100.0, 100.0), "twin_fang"), false)
	check("beat count 0 outside play", main.boss_cine_count, 0)
	check("no shards outside play", main.shards.size(), sh_start)
	main.state = "game"
	main.chrono_active = false
	main.chrono_on = false
	main.break_slowmo_t = 0.0
	main.boss_cine_t = 0.0
	main.lives = 3
	check("beat fires in play", main._boss_death_beat(Vector2(100.0, 100.0), "twin_fang"), true)
	check("beat count 1", main.boss_cine_count, 1)
	check("beat timer = dur", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR)
	check("beat active", main.boss_cine_active(), true)
	check("beat shard burst count", main.shards.size() - sh_start, G.BOSS_DEATH_SHARDS)
	check("slowmo target = beat scale", main.slowmo_target(), G.BOSS_DEATH_SLOW_SCALE)
	check("chrono meter untouched (off)", main.chrono_active, false)
	# re-trigger takes max (refill) not sum
	main._decay_boss_cine(0.1)
	check("beat decays 0.1", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR - 0.1)
	main._boss_death_beat(Vector2(100.0, 100.0), "nope")
	check("beat re-trigger refills dur", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR)
	check("beat count 2 (guard refused + 2)", main.boss_cine_count, 2)
	# decay: play only
	main.state = "title"
	main._decay_boss_cine(0.15)
	check("beat no decay outside play", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR)
	main.state = "game"
	main._decay_boss_cine(0.1)
	check("beat decays in play", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR - 0.1)
	main._decay_boss_cine(5.0)
	check("beat clamps at 0", main.boss_cine_t, 0.0)
	check("beat inactive at 0", main.boss_cine_active(), false)
	check("slowmo target back to 1.0", main.slowmo_target(), 1.0)
	# priority: chrono keeps its 0.35; adrenaline loses to the boss beat
	main.chrono_active = true
	main._boss_death_beat(Vector2(100.0, 100.0), "twin_fang")
	check("chrono wins over beat", main.slowmo_target(), 0.35)
	main.chrono_active = false
	check("beat wins over nothing", main.slowmo_target(), G.BOSS_DEATH_SLOW_SCALE)
	main.boss_cine_t = 0.0
	main.lives = 1
	check("adrenaline slow on last life", main.slowmo_target(), G.ADRENALINE_SLOW)
	main._boss_death_beat(Vector2(100.0, 100.0), "twin_fang")
	check("beat wins over adrenaline", main.slowmo_target(), G.BOSS_DEATH_SLOW_SCALE)
	main.boss_cine_t = 0.0
	main.lives = 3
	main.chrono_active = false
	main.boss_cine_count = 0
	main.boss_card_count = 0
	main.boss_card_t = 0.0
	main.boss_card_name = ""
	main.boss_card_sub = ""

	# --- live trigger: solo boss + solo death --------------------------------
	_play_ready()
	main.level = 1
	main.boss_count = 0
	main.duo_count = 0
	main.score = main.next_boss_score + 1.0
	main.step_game()
	check("solo boss spawned", main.boss != null, true)
	check("solo boss2 null", main.boss2, null)
	check("solo card count 1", main.boss_card_count, 1)
	check("solo card name", main.boss_card_name, "SOLSTICE")
	check("solo card sub", main.boss_card_sub, "DROPS TWIN FANG")
	check("solo card timer = dur", main.boss_card_t, G.BOSS_CARD_DUR)
	check("solo card active", main.boss_card_active(), true)
	check("solo warning banner", main.banner_text, "WARNING")
	check("solo: no beat before death", main.boss_cine_count, 0)
	if main.boss != null:
		var sh_solo: int = main.shards.size()
		var beat_solo: int = main.boss_cine_count
		main.boss.active = false
		main.step_game()
		check("solo death: boss cleared", main.boss, null)
		check("solo death: beat fired", main.boss_cine_count, beat_solo + 1)
		check("solo death: beat timer = dur", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR)
		check("solo death: beat active", main.boss_cine_active(), true)
		check("solo death: shard burst", main.shards.size() >= sh_solo + G.BOSS_DEATH_SHARDS, true)
		check("solo death: ceremony warp", main.warp_t > 0.0, true)

	# --- live trigger: duo boss + duo-partner death + primary death ----------
	main.start_game()
	_play_ready()
	main.level = G.BOSS_DUO_LEVEL
	main.boss_count = 1   # next trigger is boss_count 2 -> lead_idx 1 (Merkaba)
	main.duo_count = 0
	main.score = main.next_boss_score + 1.0
	main.step_game()
	check("duo bosses spawned", main.boss != null and main.boss2 != null, true)
	check("duo card count 1", main.boss_card_count, 1)
	check("duo card name", main.boss_card_name, "MERKABA WARDEN & LATTICE TITAN")
	check("duo card sub", main.boss_card_sub, "DROPS NOVA BURST + LATTICE BEAM")
	check("duo card active", main.boss_card_active(), true)
	if main.boss2 != null:
		var sh_duo: int = main.shards.size()
		var beat_duo: int = main.boss_cine_count
		main.boss2.active = false
		main.step_game()
		check("duo partner dead", main.boss2, null)
		check("duo primary alive", main.boss != null, true)
		check("duo death: beat fired", main.boss_cine_count, beat_duo + 1)
		check("duo death: beat timer = dur", main.boss_cine_t, G.BOSS_DEATH_SLOW_DUR)
		check("duo death: shard burst", main.shards.size() >= sh_duo + G.BOSS_DEATH_SHARDS, true)
		check("duo partner kill: no warp yet", main.warp_t <= 0.0, true)
	if main.boss != null:
		var beat_duo2: int = main.boss_cine_count
		main.boss.active = false
		main.step_game()
		check("duo primary dead", main.boss, null)
		check("duo primary death: beat fired", main.boss_cine_count, beat_duo2 + 1)
		check("duo primary death: ceremony warp", main.warp_t > 0.0, true)

	# --- source wiring --------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("main wires primary death beat", msrc.contains("_boss_death_beat(boss_pos, boss_weapon)"), true)
	check("main wires duo death beat", msrc.contains("_boss_death_beat(b2_pos, b2_weapon)"), true)
	check("main wires trigger name-card", msrc.contains("_show_boss_card(card_name, card_sub, Color(1.0, 0.82, 0.35), Game.BOSS_CARD_DUR)"), true)
	check("main beat feeds slowmo_target", msrc.contains("if boss_cine_active() and not chrono_active:"), true)
	check("main beat feeds bullet-time blend", msrc.contains("if boss_cine_active():   # #16: boss death beat also drives the bullet-time look"), true)
	check("hud draws the name-card", hsrc.contains("_draw_boss_card()"), true)
	check("hud reads the card alpha", hsrc.contains("game.boss_card_alpha()"), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
