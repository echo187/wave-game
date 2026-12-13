extends SceneTree
# Probe for the boss-entrance tweaks (2026-12-13):
#  A) duo bosses enter on separate lanes (entry/anchor Y offset + staggered
#     entrance x) so they never overlap on the way in.
#  B) enemies on screen at boss trigger are handed to `dispersing` (glide
#     right + fade, then free) instead of instant queue_free - and while
#     dispersing they are OUT of the enemies list, so they cannot hurt the
#     player mid-transition.

var fails := 0
var f := 0
var done := false
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-14s want %-14s %s" % [label, str(got).left(14), str(want).left(14), "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	if done:
		return
	done = true
	main.start_game()
	main.state = "game"
	main.level = 10          # BOSS_DUO_LEVEL - first duo fight
	main.director_cd = 1000000
	main.setpiece = ""
	main.set_process(false)   # deterministic manual stepping
	run()
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(1 if fails > 0 else 0)

func _spawn_chaser(px: float, py: float) -> Node2D:
	var e = load("res://triangle_chaser.gd").new()
	main.add_world(e)
	main.enemies.append(e)
	e.position = Vector2(px, py)
	return e

func run() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	main.bullets.clear()
	main.dispersing.clear()
	# --- field with one chaser pair + one wall ---------------------------
	var c1 = _spawn_chaser(700.0, 300.0)
	var c2 = _spawn_chaser(850.0, 500.0)
	var w = load("res://wave_wall.gd").new()
	main.add_world(w)
	main.enemies.append(w)
	main.place_at(w, Vector2(950, 0))
	# --- trigger the duo boss --------------------------------------------
	main.next_boss_score = 0
	main.score = 10
	step_game(1)
	check("lead boss spawned", main.boss != null, true)
	check("duo partner spawned", main.boss2 != null, true)
	check("field left combat list", main.enemies.is_empty(), true)
	check("3 enemies dispersing", main.dispersing.size(), 3)
	# A) lane separation
	var dy := absf(main.boss2.entry_y_frac - main.boss.entry_y_frac)
	check("entry lane offset >= 0.20", dy >= 0.20, true)
	check("anchor follows entry", main.boss2.anchor_frac, main.boss2.entry_y_frac)
	check("spawn Y apart >= 150px", absf(main.boss2.position.y - main.boss.position.y) >= 150.0, true)
	check("spawn X staggered >= 60px", absf(main.boss2.position.x - main.boss.position.x) >= 60.0, true)
	# B) transition is moving, not gone
	var cx0: float = c1.position.x
	step_game(1)
	check("chaser glided right", c1.position.x > cx0, true)
	check("chaser fading", c1.modulate.a < 1.0, true)
	for i in range(45):
		step_game(1)
	check("dispersal finished", main.dispersing.is_empty(), true)
	check("wall face retreated", w.x > 950.0, true)

	# --- second trigger: dispersing enemies cannot hurt the player --------
	main.boss.queue_free()
	main.boss2.queue_free()
	main.boss = null
	main.boss2 = null
	step_game(1)
	var hp: int = main.player.shield_hp
	main.player.position = Vector2(150.0, 400.0)
	var ambush = _spawn_chaser(150.0, 400.0)   # literally on top of the player
	main.next_boss_score = 0
	main.score = 20
	step_game(1)
	check("ambusher dispersed", main.dispersing.size(), 1)
	for i in range(10):
		step_game(1)
	check("no contact damage", main.player.shield_hp, hp)
	check("still dispersing or gone", main.dispersing.is_empty() or is_instance_valid(ambush), true)

func step_game(n: int) -> void:
	for i in range(n):
		f += 1
		main.step_game()
