extends SceneTree
# SIGIL (2026-12-19): boss relics drop as physical pickups at the kill site.
# Pure-data checks only - no user:// writes. House rule (see _test_pilots):
# the work lives in _initialize(), NOT _init() - powerup.gd's dependency
# chain reaches player.gd, which references the Controls autoload identifier
# that is not registered yet during _init() (compile-error spam).

var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-52s got %-14s want %-14s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var PowerUp = load("res://powerup.gd")
	if PowerUp == null:
		print("powerup load failed"); quit(1); return

	# --- sigil behavior ------------------------------------------------------
	var pu = PowerUp.new()
	pu.type = "sigil"
	pu.wid = "twin_fang"
	check("sigil carries weapon id", pu.wid, "twin_fang")
	check("sigil label = weapon initial", pu._label(), "T")
	pu.position = Vector2(500.0, 300.0)
	for i in 240:
		pu.update()
	check("sigil never drifts", pu.position.x, 500.0)
	check("sigil never expires", pu.active, true)

	# junk wid discipline: empty id must not crash label
	pu.wid = ""
	check("junk wid label falls to empty", pu._label(), "")

	# --- normal drops unchanged ----------------------------------------------
	var pu2 = PowerUp.new()
	pu2.type = "shield"
	pu2.position = Vector2(500.0, 300.0)
	for i in 10:
		pu2.update()
	check("normal drop still drifts left", abs(pu2.position.x - 474.0) < 0.01, true)
	pu2.position = Vector2(-50.0, 300.0)
	pu2.update()
	check("normal drop still expires off-screen", pu2.active, false)
	pu.free()
	pu2.free()

	print("---")
	print("SIGIL suite: %s" % ("ALL GREEN" if fails == 0 else "%d FAIL(S)" % fails))
	quit(1 if fails > 0 else 0)
