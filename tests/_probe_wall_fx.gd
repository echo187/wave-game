extends SceneTree
# Regression probe for the WaveWall corner-ping bug (fixed 2026-12-13):
# a bullet that shatters a wall cell used to fire register_kill + pierce rings
# at e.position - the NODE origin (0,0), the top-left corner - because the
# wall's face rides `x`, not `position`. Assert: cell shatters, bullet is
# consumed, wall survives, and every particle spawns at the SEAM (wall.x),
# never within a pixel of the corner.

var fails := 0
var f := 0
var done := false
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-42s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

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
	main.level = 2
	main.director_cd = 1000000
	main.next_boss_score = 100000000
	main.setpiece = ""
	main.set_process(false)   # deterministic manual stepping
	run()
	print("ALL PASS" if fails == 0 else "%d FAILURES" % fails)
	quit(1 if fails > 0 else 0)

func run() -> void:
	for e in main.enemies.duplicate():
		e.queue_free()
	main.enemies.clear()
	main.bullets.clear()
	# one wall at x=900, exactly one solid cell: row 10 (y 400..440)
	var w = load("res://wave_wall.gd").new()
	main.add_world(w)
	main.enemies.append(w)
	main.place_at(w, Vector2(900, 0))
	for i in range(w.cells.size()):
		w.cells[i] = i == 10
	# a straight shot into the seam
	var b = load("res://projectile.gd").new()
	b.position = Vector2(880.0, 420.0)
	b.vel = Vector2(16.0, 0.0)
	b.life = 60
	b.game = main
	main.add_world(b)
	main.bullets.append(b)
	var wall_x_before = w.x
	main.step_game()
	check("cell shattered", w.cells[10], false)
	check("bullet consumed", main.bullets.has(b), false)
	check("wall survived", main.enemies.has(w), true)
	check("wall swept left", w.x < wall_x_before, true)
	# fx audit: nothing may sit on the corner; the seam must have taken a hit
	var corner := 0
	var seam := 0
	for p in main.particles:
		if p.position.distance_to(Vector2.ZERO) < 1.0:
			corner += 1
		if absf(p.position.x - w.x) < 30.0 and p.position.y > 350.0:
			seam += 1
	check("particles at corner (want 0)", corner, 0)
	check("fx at the seam (want >=1)", seam >= 1, true)
