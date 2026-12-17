extends SceneTree
# Tier 1 #14 (2026-12-16) — last-life adrenaline aura:
#   - Game constants: ADRENALINE_SLOW 0.85, ADRENALINE_DMG_MULT 1.20,
#     ADRENALINE_COLOR red-orange
#   - main.adrenaline_active(): only in state "game" with lives <= 1
#   - slowmo_target(): 1.0 normally, ADRENALINE_SLOW on the last life,
#     chrono 0.35 and break beat 0.35 still win priority
#   - damage: player.adrenaline_mult / dmg_mult x1.20 on the last life;
#     live shoot() bullet dmg 2 -> 3; stacks with OVERCHARGE (1.10 x 1.20)
#   - _lose_life() dropping to 1 life activates the aura; start_game resets it
#   - player aura helpers (game null / method-less stub -> off)
#   - HUD LIVES label + ADRENALINE tag wiring; source wiring
# Any pre-existing user:// .save / .bak / .tmp files are backed up and restored.

var fails := 0
var f := 0
var main
var mt
var backups := []

func check(label: String, got, want) -> void:
	var ok := false
	if typeof(got) in [TYPE_INT, TYPE_FLOAT] and typeof(want) in [TYPE_INT, TYPE_FLOAT]:
		ok = float(got) == float(want)
	else:
		ok = str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-24s want %-24s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.0001) -> void:
	var ok := absf(got - want) <= eps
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
	mt = root.get_node("Meta")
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
			main.spawn_timer = -99999
		2:
			run_checks()
			main.state = "title"
			restore_all()
			quit(1 if fails > 0 else 0)

func clear_bullets() -> void:
	for b in main.bullets.duplicate():
		if is_instance_valid(b):
			b.queue_free()
	main.bullets.clear()

func run_checks() -> void:
	print("=== Tier 1 #14 last-life adrenaline aura ===")
	var G = root.get_node("Game")
	var P: GDScript = load("res://player.gd")
	# --- constants ------------------------------------------------------------
	check("ADRENALINE_SLOW", G.ADRENALINE_SLOW, 0.85)
	check("ADRENALINE_DMG_MULT", G.ADRENALINE_DMG_MULT, 1.20)
	check("slow is a slight slow (< 1, > break/chrono)",
		G.ADRENALINE_SLOW < 1.0 and G.ADRENALINE_SLOW > 0.35, true)
	var ac: Color = G.ADRENALINE_COLOR
	check("aura color red-orange", ac.r > ac.g and ac.r > ac.b, true)

	# --- active rule ----------------------------------------------------------
	main.state = "game"
	main.chrono_active = false
	main.chrono_on = false
	main.break_slowmo_t = 0.0
	main.lives = 3
	check("3 lives: inactive", main.adrenaline_active(), false)
	main.lives = 2
	check("2 lives: inactive", main.adrenaline_active(), false)
	main.lives = 1
	check("1 life: active", main.adrenaline_active(), true)
	main.state = "paused"
	check("paused: inactive", main.adrenaline_active(), false)
	main.state = "game"
	main.lives = 3
	check("back to 3 lives: inactive", main.adrenaline_active(), false)

	# --- slowmo_target priority ------------------------------------------------
	main.lives = 3
	check("3 lives: target 1.0", main.slowmo_target(), 1.0)
	main.lives = 1
	check("last life: target ADRENALINE_SLOW", main.slowmo_target(), G.ADRENALINE_SLOW)
	main.chrono_active = true
	check("chrono wins: target 0.35", main.slowmo_target(), 0.35)
	main.chrono_active = false
	main._shield_break_beat()
	check("break beat wins: target 0.35", main.slowmo_target(), G.BREAK_SLOWMO_SCALE)
	main.break_slowmo_t = 0.0
	main.chrono_active = true
	main._shield_break_beat()
	check("chrono + break: target 0.35", main.slowmo_target(), 0.35)
	main.chrono_active = false
	main.break_slowmo_t = 0.0
	check("solo last life again: 0.85", main.slowmo_target(), G.ADRENALINE_SLOW)
	main.state = "paused"
	check("paused: target 1.0", main.slowmo_target(), 1.0)
	main.state = "game"

	# --- damage multiplier -----------------------------------------------------
	var p = main.player
	p.loadout = ["", "", ""]
	p.run_buffs = {}
	p.shield_hp = 3
	main.lives = 3
	check_near("3 lives: dmg_mult 1.0", p.dmg_mult(), 1.0)
	main.lives = 1
	check_near("last life: dmg_mult 1.20", p.dmg_mult(), 1.20)
	check_near("last life: adrenaline_mult 1.20", p.adrenaline_mult(), 1.20)
	main.lives = 2
	check_near("2 lives: dmg_mult 1.0", p.dmg_mult(), 1.0)
	main.lives = 1
	main.state = "paused"
	check_near("paused: dmg_mult 1.0", p.dmg_mult(), 1.0)
	main.state = "game"
	# stacks with the OVERCHARGE synergy (1.10 x 1.20)
	p.loadout = ["sharpshot", "magnet", ""]
	check_near("overcharge + adrenaline: 1.10 x 1.20", p.dmg_mult(), 1.10 * 1.20)
	p.loadout = ["", "", ""]

	# --- live shoot() damage ---------------------------------------------------
	p.damage_mult = 1.0
	p.equipped_weapon = ""
	p.weapon_level = 1
	p.facing = 0.0
	clear_bullets()
	main.lives = 3
	main.shoot()
	check("3 lives: bolt dmg 2", main.bullets[0].dmg, 2)
	clear_bullets()
	main.lives = 1
	main.shoot()
	check("last life: bolt dmg 3 (ceil 2 x 1.2)", main.bullets[0].dmg, 3)
	clear_bullets()
	main.lives = 2
	main.shoot()
	check("2 lives: bolt dmg 2", main.bullets[0].dmg, 2)
	clear_bullets()

	# --- _lose_life + run reset ------------------------------------------------
	main.lives = 2
	main._lose_life()
	check("_lose_life -> 1 life", main.lives, 1)
	check("_lose_life: aura activates", main.adrenaline_active(), true)
	check_near("_lose_life: dmg x1.20", main.player.dmg_mult(), 1.20)
	main.start_game()
	main.tut_show = ""
	main.tut_queue.clear()
	main.warp_t = 0.0
	check("fresh run: aura inactive", main.adrenaline_active(), false)
	check_near("fresh run: dmg_mult 1.0", main.player.dmg_mult(), 1.0)

	# --- player helpers -------------------------------------------------------
	var pl = P.new()
	check("bare player: aura off", pl.adrenaline_aura_on(), false)
	check_near("bare player: mult 1.0", pl.adrenaline_mult(), 1.0)
	var stub := Node.new()
	pl.game = stub
	check("stub game: aura off", pl.adrenaline_aura_on(), false)
	stub.free()
	pl.game = main
	main.state = "game"
	main.lives = 1
	check("live main last life: player aura on", pl.adrenaline_aura_on(), true)
	check_near("live main last life: player mult 1.20", pl.adrenaline_mult(), 1.20)
	main.lives = 3
	check("live main 3 lives: player aura off", pl.adrenaline_aura_on(), false)
	pl.game = null
	pl.queue_free()

	# --- source wiring ---------------------------------------------------------
	var msrc := FileAccess.get_file_as_string("res://main.gd")
	var psrc := FileAccess.get_file_as_string("res://player.gd")
	var hsrc := FileAccess.get_file_as_string("res://hud.gd")
	check("main: adrenaline_active rule", msrc.contains("return state == \"game\" and player != null and lives <= 1"), true)
	check("main: slowmo_target uses ADRENALINE_SLOW", msrc.contains("if adrenaline_active():\n\t\treturn Game.ADRENALINE_SLOW"), true)
	check("player: dmg_mult uses adrenaline_mult", psrc.contains("m *= adrenaline_mult()"), true)
	check("player: draw aura", psrc.contains("if adrenaline_aura_on():\n\t\tvar ac: Color = Game.ADRENALINE_COLOR"), true)
	check("hud: adrenaline readout", hsrc.contains("game.adrenaline_active()"), true)
	check("hud: ADRENALINE label", hsrc.contains("\"ADRENALINE\""), true)

	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
