extends SceneTree
# M1 heat probe: prints danger/heat state while under simulated load and
# verifies the stem actually plays. Also grabs a windowed capture of the
# settings overlay (run WITHOUT --headless for the png).

var main
var done := false
var shot := false

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	if done:
		if not shot and DisplayServer.get_name() != "headless":
			shot = true
			main.open_settings("menu")
			return
		quit(0)
		return
	done = true
	main.start_game()
	main.state = "game"
	main.level = 13          # movement 3 territory: that stem exists (region 0 has none)
	main.set_process(false)
	# calm baseline
	_update(30)
	_p("calm")
	# under load: 14 foes + shield gone
	for i in 14:
		main.enemies.append(null)
	main.player.shield_hp = 0
	_update(120)
	_p("load 2s")
	check_play()
	# danger gone
	main.enemies.clear()
	main.player.shield_hp = main.player.shield_max
	_update(240)
	_p("cleared 4s")
	print("probe done")

func _update(steps: int) -> void:
	for i in steps:
		main._update_music_heat(1.0 / 60.0)

func _p(tag: String) -> void:
	print("%-12s danger=%.2f on=%s level=%.2f vol_db=%.1f playing=%s" % [tag,
		main.music_danger(main.enemies.size(), main.player.shield_hp / maxf(main.player.shield_max, 1.0)),
		main.heat_on, main.heat_level, main.heat_player.volume_db, main.heat_player.playing])

func check_play() -> void:
	var mov: int = main.bg.region_for_wave(main.level) % main.MUSIC_MOVEMENTS
	var stem = main.heat_tracks[mov] if mov < main.heat_tracks.size() else null
	print("stem for movement %d: %s" % [mov, "yes" if stem != null else "none"])
	if stem != null:
		print("heat stream locked: %s  playing: %s" % [main.heat_player.stream == stem, main.heat_player.playing])
