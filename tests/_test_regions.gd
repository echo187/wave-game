extends SceneTree
# L1 Regional Identity: ambient-pool bias, region sync helper, region formula.
# Pure-data checks only - no combat stepping needed.

var fails := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-44s got %-10s want %-10s %s" % [label, got, want, "OK" if ok else "FAIL"])

func f2(x: float) -> String:
	return "%.2f" % x

func w_of(pool: Array, kind: String) -> float:
	for e in pool:
		if e[0] == kind:
			return float(e[1])
	return -1.0

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("no main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_run, CONNECT_ONE_SHOT)   # _ready lands on the first frame

func _run() -> void:
	var bg = main.bg
	if bg == null:
		print("main.bg is null after first frame"); quit(1); return

	# baseline region: no bias, no tag
	check("CARINA bias empty", bg.bias_for(0).size(), 0)
	check("CARINA tag empty", bg.bias_tag(0) == "", true)

	# EAGLE DEPTHS at L2: dart damped, spinner untouched, bulwark still locked
	main.level = 2
	bg.set_region(1, true)
	var pool = main.ambient_pool()
	check("EAGLE dart 16*0.70", f2(w_of(pool, "dart")), f2(16.0 * 0.7))
	check("EAGLE spinner untouched", f2(w_of(pool, "spinner")), f2(12.0))
	check("EAGLE bulwark absent at L2", w_of(pool, "bulwark") < 0.0, true)
	check("EAGLE tag", bg.bias_tag(1), "HEAVIES PROWL")

	# at L4 the heavy bias actually bites
	main.level = 4
	pool = main.ambient_pool()
	check("EAGLE bulwark 7*1.45", f2(w_of(pool, "bulwark")), f2(7.0 * 1.45))

	# WHIRLPOOL SPIRAL: fast kinds up, mines down
	bg.set_region(5, true)
	pool = main.ambient_pool()
	check("WHIRL dart 16*1.45", f2(w_of(pool, "dart")), f2(16.0 * 1.45))
	check("WHIRL mine 14*0.75", f2(w_of(pool, "mine")), f2(14.0 * 0.75))

	# _sync_region: level 6 -> region 2 (ORION GATE); bg parked on region 5
	main.level = 6
	bg.set_region(5, true)
	check("sync reports change", main._sync_region(), true)
	check("bg now region 2", bg.region_idx, 2)
	check("second sync is no-op", main._sync_region(), false)

	# region formula unchanged: 2 waves per region, wraps at 10
	check("rfw(1)", bg.region_for_wave(1), 0)
	check("rfw(3)", bg.region_for_wave(3), 1)
	check("rfw(21) wraps", bg.region_for_wave(21), 0)

	if fails == 0:
		print("ALL PASS")
	quit(1 if fails > 0 else 0)
