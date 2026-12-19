extends SceneTree
# BULLET VISUALS (2026-12-14 part 3):
#  - airborne fire: every player-shot spawn point stamps player.air_h onto
#    the bolt; the bolt's entity_visual carries it as "off" so the 3-D head
#    leaves the lifted hull instead of streaking out from under it
#  - charge bolt proxy grown 52 -> 64 (user: "a bit bigger")

var fails := 0
var main

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func check_near(label: String, got: float, want: float, eps: float = 0.001) -> void:
	var ok := absf(got - want) <= eps
	if not ok:
		fails += 1
	print("%-46s got %-9.4f want %-9.4f %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	run_checks()
	main.queue_free()
	quit(1 if fails > 0 else 0)

func run_checks() -> void:
	var Proj: GDScript = load("res://projectile.gd")
	# charge bolt is bigger now
	var c = Proj.new()
	c.type = "charge"
	check_near("charge proxy grown to 64", c.proxy_px(), 64.0)
	# grounded bolts carry no offset
	var b = Proj.new()
	b.type = "normal"
	check_near("grounded lift default", b.lift_px, 0.0)
	check("grounded visual has no off", b.entity_visual().has("off"), false)
	# airborne bolts ride the hull altitude
	b.lift_px = 75.0
	var off: Vector3 = b.entity_visual().get("off", Vector3.ZERO)
	check_near("airborne off.y rides lift", off.y, 75.0)
	check_near("airborne off is vertical", off.x, 0.0)
	# every player-shot spawn point stamps the lift (3 weapon spawns + the #8
	# parry-reflected bolt in _parry_reflect + the pilot-skill FOCUS LANCE)
	var src := FileAccess.get_file_as_string("res://main.gd")
	var n := 0
	var idx := src.find("b.lift_px = player.air_h")
	while idx >= 0:
		n += 1
		idx = src.find("b.lift_px = player.air_h", idx + 1)
	check("all 5 spawn points stamp lift", n, 5)
	print("bullet visuals OK" if fails == 0 else "FAILURES: %d" % fails)
