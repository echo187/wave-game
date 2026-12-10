extends SceneTree
# Combo verification using the SAME proven pattern as _caps.gd:
# _initialize() + process_frame + quit() in the frame callback.
# (quit() from _init() hangs the engine - exit flag set before main loop starts.)

var fails := 0
var f := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-40s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)          # runs the real _ready (sfx defs incl. "combo")
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 3:
		run_tests()
		quit(1 if fails > 0 else 0)
	if f >= 30:
		print("** test never reached frame 3 - _ready blocked **")
		quit(2)

func run_tests() -> void:
	print("=== combo ladder ===")
	main.reset_combo()
	check("0 kills -> mult", main.combo_mult(), 1)
	main.register_kill(10, Vector2(100,100), Color.WHITE)
	check("1 kill -> mult", main.combo_mult(), 1)
	for i in 4: main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("5 kills -> mult", main.combo_mult(), 2)
	for i in 5: main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("10 kills -> mult", main.combo_mult(), 3)
	for i in 10: main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("20 kills -> mult", main.combo_mult(), 4)
	for i in 15: main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("35 kills -> mult", main.combo_mult(), 5)
	for i in 50: main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("85 kills -> capped at 5", main.combo_mult(), 5)
	check("combo count", main.combo, 85)
	check("combo_max", main.combo_max, 85)
	check("timer refreshed", main.combo_timer, 2.5)

	print("=== score math (base x mult) ===")
	main.score = 0; main.reset_combo()
	main.register_kill(10, Vector2.ZERO, Color.WHITE)             # x1 = 10
	for i in 4: main.register_kill(10, Vector2.ZERO, Color.WHITE) # x2 = 20 ea
	# kills 1-4 at x1 (40) + kill 5 at the instant it hits the tier -> x2 (20) = 60
	check("score after 5 kills", main.score, 60)
	main.score = 0; main.reset_combo()
	main.register_kill(1000, Vector2.ZERO, Color.WHITE)
	check("boss kill at x1 = 1000", main.score, 1000)

	print("=== break_combo on damage ===")
	main.reset_combo()
	check("break at 0 kills -> false", main.break_combo(), false)
	for i in 6: main.register_kill(10, Vector2.ZERO, Color.WHITE)
	check("break at 6 kills -> true", main.break_combo(), true)
	check("combo cleared", main.combo, 0)
	check("combo_max survives break", main.combo_max, 6)

	print("=== sfx + pitch ramp ===")
	check("combo sfx registered", main.sfx.has("combo"), true)
	var p = main.sfx["combo"]
	main.reset_combo()
	main.register_kill(10, Vector2.ZERO, Color.WHITE)
	var low: float = p.pitch_scale
	main.combo = 35
	main.register_kill(10, Vector2.ZERO, Color.WHITE)
	var high: float = p.pitch_scale
	check("pitch rises (%.2f -> %.2f)" % [low, high], high > low, true)

	print("=== reset ===")
	main.score = 555
	main.reset_combo()
	check("reset clears combo", main.combo, 0)
	check("reset clears timer", main.combo_timer, 0.0)
	check("reset mult back to 1", main.combo_mult(), 1)
	check("reset keeps score", main.score, 555)

	print("")
	print("=== %d failure(s) ===" % fails)
