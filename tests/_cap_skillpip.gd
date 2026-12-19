extends SceneTree
# PS live-view capture (2026-12-19): the owed "not live-viewed" items -
#   1. SKILL HUD pip mid-cooldown (violet half bar, no READY tag)
#   2. ACE FOCUS LANCE cast (bolt in flight + pip knocked back to cooling)
#   3. SKILL pip at READY (gold pulse tag + live [R] key)
#   4. settings CONTROLS page - PILOT SKILL row visible
# Windowed run: C:\tools\Godot_v4.7.2-stable_win64.exe --path . -s tests/_cap_skillpip.gd
# Outputs land in res://tests/out/cap_skill_*.png

var main
var f := 0

func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _save(nm: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % nm)
	print("SNAP ", nm)

func _on_frame():
	f += 1
	if f == 30:
		var meta = root.get_node_or_null("Meta")
		if meta != null:
			meta.ship_pilot = "ace"   # FOCUS LANCE for the cast shot
		main.start_game()
		main.state = "game"
		main.director_cd = 1000000
		main.player.invincible = 100000
		main.player.skill_cd = 540   # half-cooled: violet bar, no READY tag
		# clear the TUT_ASK card in memory only (_tut_ask would write settings)
		main.tut_show = ""
		main.tut_queue.clear()
		# aim right so the FOCUS LANCE crosses open floor on camera
		main.mouse_seen = true
		main.mouse_screen = Vector2(1040.0, 330.0)
	if f == 36:
		_save("cap_skill_cooling")
	if f == 40:
		main.player.skill_cd = 0     # gate: skill_ready() must pass or the cast is refused
		main._use_pilot_skill()      # cast -> bolt spawns, skill_cd resets to 1080
	if f == 42:
		_save("cap_skill_cast")
	if f == 45:
		_save("cap_skill_cast2")
	if f == 47:
		main.player.skill_cd = 0
	if f == 49:
		_save("cap_skill_ready")
	if f == 53:
		main.state = "settings"
		main.ctrl_page = true
	if f == 57:
		_save("cap_settings_skillrow")
		for mp in [main.music_player, main.music_player_b,
				main.music_boss_a, main.music_boss_b]:
			if mp != null:
				mp.stop()
	if f == 59:
		quit()
	await process_frame
