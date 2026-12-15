extends SceneTree
# Regression (2026-12-14): splinter speed compounding. The old update() did
#   vel = vel.lerp(want, 0.04) * total_mult("enemy_speed") * elite_speed
# i.e. it multiplied the PERSISTENT velocity by the mode multiplier every
# frame - exponential overflow to inf/NaN within ~2 s on any multiplier != 1.0
# (hyper, overclock, hard, NG+), producing "Vector2 cannot be normalized"
# warnings and !v.is_finite() renderer transform errors.
# This drives Splinter.update() for 600 frames under hyper + overclock and
# asserts position/velocity stay finite and sane, plus the zero-distance
# target edge case (no normalize warning path).
var fails := 0

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-56s got %-22s want %-22s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var g = root.get_node("Game")
	var mode0: String = g.mode
	var oc0: bool = g.overclock
	var ng0: int = g.ng_plus
	var diff0: String = g.difficulty
	# worst realistic stack: hard + hyper + overclock + NG+5
	g.ng_plus = 5
	g.difficulty = "hard"
	g.mode = "hyper"
	g.overclock = true
	var S := load("res://splinter.gd")
	var s = S.new()
	s.position = Vector2(640.0, 360.0)
	s.vel = Vector2(2.0, 0.0)
	s.life = 100000
	var target := Vector2(200.0, 100.0)
	for i in 600:
		s.update(target)
	check("600 frames hard+hyper+OC+NG5: pos finite", s.position.is_finite(), true)
	check("600 frames: vel finite", s.vel.is_finite(), true)
	check("speed sane (< 25 px/frame)", s.vel.length() < 25.0, true)
	check("still inside clamp bounds", s.position.x >= -40.0 and s.position.x <= 1320.0, true)
	# champion splinters get an extra elite multiplier on top
	var c = S.new()
	c.position = Vector2(640.0, 360.0)
	c.vel = Vector2(0.0, 0.0)
	c.life = 100000
	c.elite_speed = 1.25
	for i in 600:
		c.update(target)
	check("champion x600: pos finite", c.position.is_finite(), true)
	check("champion x600: vel finite", c.vel.is_finite(), true)
	# zero-distance target: normalize() would warn; guard must keep it finite
	s.position = target
	s.vel = Vector2.ZERO
	s.update(target)
	check("zero-distance target safe", s.position.is_finite() and s.vel.is_finite(), true)
	# restore global state so nothing leaks into later tests
	g.ng_plus = ng0
	g.difficulty = diff0
	g.mode = mode0
	g.overclock = oc0
	if fails == 0:
		print("ALL PASS")
	else:
		print("%d FAILURES" % fails)
	quit(1 if fails > 0 else 0)
