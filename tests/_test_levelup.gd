extends SceneTree
# #12 level-up choice card: pause + pick 1 of 3 run buffs.
# Covers: buff table shape, 3-unique roll from the pool, the card opens on
# level-up and freezes the sim, real-input navigation (LEFT/RIGHT + confirm
# through _unhandled_input with the live Controls binds), every buff's effect
# + stacking, recompute survival, invalid-pick guard, multi-level queue, save
# round-trip + junk restore, and the start_game reset.
# user:// save files are backed up and restored on exit.

var fails := 0
var f := 0
var main
var C
var backup := {}
var frozen_tick := -1
var frozen_warp := 0.0
const SAVE_FILES := ["save_1.save", "save_2.save", "save_3.save",
	"autosave_1.save", "autosave_2.save", "autosave_3.save", "autosave_4.save",
	"highscore.save",
	"save_1.save.bak", "save_2.save.bak", "save_3.save.bak",
	"autosave_1.save.bak", "autosave_2.save.bak", "autosave_3.save.bak", "autosave_4.save.bak",
	"highscore.save.bak"]

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-16s want %-16s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_true(label: String, cond: bool) -> void:
	if not cond:
		fails += 1
	print("%-46s %s" % [label, "OK" if cond else "**FAIL**"])

func _initialize() -> void:
	backup_user_files()
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func backup_user_files() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in SAVE_FILES:
		if d.file_exists(n):
			var fr := FileAccess.open("user://" + n, FileAccess.READ)
			if fr:
				backup[n] = fr.get_as_text()
				fr.close()
				d.remove(n)

func restore_user_files() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for n in SAVE_FILES:
		if d.file_exists(n):
			d.remove(n)
	for n in backup:
		var fw := FileAccess.open("user://" + n, FileAccess.WRITE)
		if fw:
			fw.store_string(backup[n])
			fw.close()

func press(kc: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.pressed = true
	main._unhandled_input(ev)

func open_card(ids: Array, picks: int = 1) -> void:
	main.state = "game"
	main.levelup_pending = picks
	main.levelup_force = ids
	main._open_levelup()
	# skip the input grace so the direct handlers can be tested right away
	main.levelup_at = Time.get_ticks_msec() - main.LEVELUP_GRACE_MS - 1

func click(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	main._unhandled_input(ev)

func clear_cards() -> void:
	main.set_tutorial = false
	main.tut_show = ""
	main.tut_queue.clear()

func _on_frame() -> void:
	f += 1
	if f == 3:
		run()
	elif f == 6:
		mouse_tests()
	elif f == 8:
		check("frozen sim: state stays levelup", main.state, "levelup")
		check("frozen sim: play_tick unchanged", main.play_tick, frozen_tick)
		check("frozen sim: warp clock unchanged", main.warp_t, frozen_warp)
		restore_user_files()
		if fails == 0:
			print("ALL PASS")
		else:
			print("%d FAILURES" % fails)
		quit(1 if fails > 0 else 0)

func run() -> void:
	var G = root.get_node("Game")
	var mt = root.get_node("Meta")
	C = root.get_node("Controls")
	# 1. buff table + roll
	# #7 alt-fire added burst + charge_mod (6 -> 8); #11 added phantom_aim
	# (8 -> 9); the row-shape loop below covers every entry including new ones
	check("buff pool has 9 rows", G.LEVEL_BUFFS.size(), 9)
	var rows_ok := true
	for id in G.LEVEL_BUFFS:
		var r: Dictionary = G.LEVEL_BUFFS[id]
		if not (r.has("name") and r.has("desc") and r.has("color")):
			rows_ok = false
	check("every buff row has name/desc/color", rows_ok, true)
	var rolls_ok := true
	for i in 30:
		var offer: Array = main.roll_levelup_choices()
		if offer.size() != 3 or offer[0] == offer[1] or offer[1] == offer[2] or offer[0] == offer[2]:
			rolls_ok = false
		for id in offer:
			if not G.LEVEL_BUFFS.has(str(id)):
				rolls_ok = false
	check("roll: 3 unique known buffs (30 rolls)", rolls_ok, true)

	# 2. fresh run state
	main.start_game()
	clear_cards()
	main.director_cd = 100000000
	main._clear_field()
	var p = main.player
	check("start: pending 0", main.levelup_pending, 0)
	check_true("start: run_buffs empty", p.run_buffs.is_empty())
	check_true("start: dmg_mult baseline 1.0", absf(p.dmg_mult() - 1.0) < 0.001)

	# 3. level-up opens the card and pauses
	main.levelup_force = ["power", "swift", "aegis"]
	p.add_xp(p.xp_to_next)
	check("level-up: pending 1", main.levelup_pending, 1)
	check("level-up: opens card", main.state, "levelup")
	check("level-up: forced offer", str(main.levelup_choices), str(["power", "swift", "aegis"]))
	check("level-up: index starts 0", main.levelup_index, 0)
	var kc_l := int(C.primary("move_left").get("code", KEY_A))
	var kc_r := int(C.primary("move_right").get("code", KEY_D))
	var kc_c := int(C.primary("confirm").get("code", KEY_SPACE))
	var kc_p := int(C.primary("pause").get("code", KEY_ESCAPE))
	# 3b. input grace: presses right after the card opens are ignored
	press(kc_r)
	check("grace: nav key ignored", main.levelup_index, 0)
	press(kc_c)
	check("grace: confirm ignored", main.state, "levelup")
	check_true("grace: no buff taken", p.run_buffs.is_empty())
	main.levelup_at = Time.get_ticks_msec() - main.LEVELUP_GRACE_MS - 1

	# 4. navigation through real _unhandled_input + live binds
	press(kc_r)
	check("right -> 1", main.levelup_index, 1)
	press(kc_r)
	check("right -> 2", main.levelup_index, 2)
	press(kc_r)
	check("right wraps -> 0", main.levelup_index, 0)
	press(kc_l)
	check("left wraps -> 2", main.levelup_index, 2)
	press(kc_l)
	press(kc_l)
	check("left -> 0", main.levelup_index, 0)
	press(kc_p)
	check("pause key ignored on card", main.state, "levelup")

	# 5. pick power (index 0)
	var dm0: float = p.dmg_mult()
	press(kc_c)
	check("confirm: back to game", main.state, "game")
	check("confirm: pending cleared", main.levelup_pending, 0)
	check("confirm: choices cleared", main.levelup_choices.size(), 0)
	check("power: 1 stack", p.run_buffs.get("power", 0), 1)
	check_true("power: dmg x1.15", absf(p.dmg_mult() - dm0 * 1.15) < 0.001)

	# 6. every buff applies; stacking + recompute behaviour
	open_card(["swift", "power", "vital"])
	var sp0: float = p.speed_mult()
	main.choose_levelup(0)
	check("swift: 1 stack", p.run_buffs.get("swift", 0), 1)
	check_true("swift: speed x1.10", absf(p.speed_mult() - sp0 * 1.10) < 0.001)

	open_card(["aegis", "power", "vital"])
	var sm0: int = p.shield_max
	main.choose_levelup(0)
	check("aegis: max +1", p.shield_max, sm0 + 1)
	check("aegis: refilled to new max", p.shield_hp, p.shield_max)
	mt.recompute(p)
	check("aegis: survives recompute", p.shield_max, sm0 + 1)

	open_card(["chrono", "power", "vital"])
	var cm0: float = p.chrono_max
	p.chrono = 10.0
	main.choose_levelup(0)
	check("chrono: max +25", p.chrono_max, cm0 + 25.0)
	check("chrono: grants +25 now", p.chrono, 35.0)

	open_card(["stamina", "power", "vital"])
	var tm0: float = p.stamina_max
	p.stamina = 10.0
	main.choose_levelup(0)
	check("stamina: max +20", p.stamina_max, tm0 + 20.0)
	check("stamina: grants +20 now", p.stamina, 30.0)

	open_card(["vital", "power", "swift"])
	var lv0: int = main.lives
	main.choose_levelup(0)
	check("vital: +1 life", main.lives, lv0 + 1)

	open_card(["power", "swift", "aegis"])
	var dm1: float = p.dmg_mult()
	main.choose_levelup(0)
	check("power: 2 stacks", p.run_buffs.get("power", 0), 2)
	check_true("power stacks x1.15 again", absf(p.dmg_mult() - dm1 * 1.15) < 0.001)

	# 7. invalid picks are ignored
	open_card(["power", "swift", "aegis"])
	main.choose_levelup(7)
	check("out-of-range pick ignored", main.state, "levelup")
	main.choose_levelup(-1)
	check("negative pick ignored", main.state, "levelup")
	main.choose_levelup(1)   # swift
	check("valid pick closes card", main.state, "game")
	check("swift: 2 stacks", p.run_buffs.get("swift", 0), 2)

	# 8. multi-level queue: one card per owed pick
	open_card(["swift", "power", "vital"], 2)
	check("multi: card open, 2 owed", main.levelup_pending, 2)
	main.choose_levelup(0)   # swift
	check("multi: 1 pick left", main.levelup_pending, 1)
	check("multi: card reopens", main.state, "levelup")
	check("multi: fresh 3-card offer", main.levelup_choices.size(), 3)
	main.choose_levelup(2)   # vital
	check("multi: done -> game", main.state, "game")
	check("multi: pending 0", main.levelup_pending, 0)
	check("multi: swift 3 stacks", p.run_buffs.get("swift", 0), 3)
	check("multi: vital 2 stacks", p.run_buffs.get("vital", 0), 2)

	# 9. save round-trip + junk-tolerant restore
	check_true("autosave written", mt.save_autosave(main, 0, true))
	main.player.run_buffs = {}
	check_true("autosave load ok", mt.load_autosave(main))
	var p2 = main.player
	check("load: power stacks kept", p2.run_buffs.get("power", 0), 2)
	check("load: swift stacks kept", p2.run_buffs.get("swift", 0), 3)
	check_true("load: buffs live again (dmg)", absf(p2.dmg_mult() - pow(1.15, 2.0)) < 0.001)
	mt._apply({"run_buffs": {"nope": 5, "power": -2, "swift": 3, "vital": "x"}}, main)
	check("junk restore keeps known only", str(main.player.run_buffs), str({"swift": 3}))

	# 10. start_game reset
	main.start_game()
	clear_cards()
	check("reset: pending 0", main.levelup_pending, 0)
	check_true("reset: buffs cleared", main.player.run_buffs.is_empty())
	check("reset: state game", main.state, "game")
	check_true("reset: dmg baseline 1.0", absf(main.player.dmg_mult() - 1.0) < 0.001)

	# 11. leave a real level-up card open so the next frames prove the sim freeze
	main.levelup_force = ["power", "swift", "aegis"]
	main.player.add_xp(main.player.xp_to_next)
	check("freeze setup: card open", main.state, "levelup")
	frozen_tick = main.play_tick
	frozen_warp = main.warp_t

# 12. mouse: runs on a later frame so the HUD has drawn the card's hot regions
func mouse_tests() -> void:
	check("mouse: card still open", main.state, "levelup")
	# click far outside every card: must not pick or close anything
	click(Vector2(10.0, 700.0), true)
	click(Vector2(10.0, 700.0), false)
	check("mouse: corner click ignored", main.state, "levelup")
	check("mouse: corner click keeps card", main.levelup_pending, 1)
	# inside the grace: a click on the SELECTED card is ignored
	main.levelup_at = Time.get_ticks_msec()
	click(Vector2(310.0, 350.0), true)
	click(Vector2(310.0, 350.0), false)
	check("mouse: click inside grace ignored", main.state, "levelup")
	check_true("mouse: no buff taken in grace", main.player.run_buffs.is_empty())
	# after the grace: one click on card 0 (the selected one) picks it
	main.levelup_at = Time.get_ticks_msec() - main.LEVELUP_GRACE_MS - 1
	click(Vector2(310.0, 350.0), true)
	check("mouse: card click picks", main.state, "game")
	check("mouse: picked power", main.player.run_buffs.get("power", 0), 1)
	click(Vector2(310.0, 350.0), false)   # release after pick must not fire
	check("mouse: release after pick keeps game", main.state, "game")
	# reopen a card for the multi-frame freeze check
	open_card(["power", "swift", "aegis"])
	check("freeze reopen: card open", main.state, "levelup")
	frozen_tick = main.play_tick
	frozen_warp = main.warp_t
