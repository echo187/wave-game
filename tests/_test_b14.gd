extends SceneTree
# B14: new enemy families - torus (halo) + stellated (stella).
#   pure zone/spike helpers, hole-passage collision semantics, thorn-cycle
#   invulnerability, radial volleys (stub game), mesh building (real torus
#   hole, outward stellated winding, cache), spawn-pool gating and _spawn_of.

var fails := 0
var f := 0
var main

# stub for the enemy back-ref: counts hostile shots, swallows sfx
class StubGame extends Node2D:
	var shots := 0
	var vels: Array = []
	func spawn_enemy_bullet(_p: Vector2, v: Vector2) -> void:
		shots += 1
		vels.append(v)
	func play_sound(_s: String) -> void:
		pass

func check(label: String, got, want) -> void:
	var ok := str(got) == str(want)
	if not ok:
		fails += 1
	print("%-46s got %-9s want %-9s %s" % [label, got, want, "OK" if ok else "**FAIL**"])

func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		print("could not load main.tscn"); quit(1); return
	main = scene.instantiate()
	root.add_child(main)
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	f += 1
	if f == 3:
		run()
		quit(1 if fails > 0 else 0)

func kinds(pool: Array) -> Array:
	var out := []
	for e in pool:
		out.append(str(e[0]))
	return out

func run() -> void:
	print("=== B14 new enemy families ===")
	var gc = preload("res://game_constants.gd").new()
	# --- pure: halo_zone ---------------------------------------------------
	check("zone: dead centre = safe", gc.halo_zone(0.0), "safe")
	check("zone: just inside hole = safe", gc.halo_zone(33.9), "safe")
	check("zone: rim edge = hit", gc.halo_zone(34.1), "hit")
	check("zone: mid-band = hit", gc.halo_zone(40.0), "hit")
	check("zone: past outer = outside", gc.halo_zone(47.5), "outside")
	check("zone: custom hole/band", gc.halo_zone(10.0, 8.0, 4.0), "hit")
	# --- pure: stella_spiked duty cycle ------------------------------------
	var spiked_frames := 0
	for i in int(gc.STELLA_PERIOD):
		if gc.stella_spiked(float(i)):
			spiked_frames += 1
	check("stella: spiked share of cycle", spiked_frames, int(gc.STELLA_PERIOD * gc.STELLA_SPIKE_FRAC))
	check("stella: cycle repeats", gc.stella_spiked(gc.STELLA_PERIOD + 5.0), gc.stella_spiked(5.0))
	check("stella: frame 0 spiked", gc.stella_spiked(0.0), true)
	gc.free()

	# --- halo semantics -----------------------------------------------------
	var h = load("res://halo.gd").new()
	h.setup(5)
	check("halo: hp scales with level", h.hp, 132)  # BALANCE2: (12+2*lvl)*6
	h.position = Vector2.ZERO
	check("halo: player safe in the hole", h.check_col(Vector2(10.0, 0.0)), false)
	check("halo: band contact hits", h.check_col(Vector2(40.0, 0.0)), true)
	check("halo: far away misses", h.check_col(Vector2(200.0, 0.0)), false)
	check("halo: shot through hole passes", h.check_hit(Vector2(5.0, 5.0)), false)
	h.hit_flash = 0.0
	check("halo: band shot damages", h.check_hit(Vector2(0.0, 40.0)), true)
	check("halo: band shot flashes", h.hit_flash, 1.0)
	check("halo: hit sphere = outer rim", h.hit_radius(), 47.0)
	check("halo: drops shield", h.drop_type, "shield")

	# --- stella semantics ----------------------------------------------------
	var s = load("res://stella.gd").new()
	s.setup(3)
	check("stella: hp scales with level", s.hp, 108)  # BALANCE2: (12+2*lvl)*6
	s.position = Vector2.ZERO
	s.spike_clock = 200.0   # late cycle = soft
	check("stella: soft shot damages", s.check_hit(Vector2(20.0, 0.0)), true)
	check("stella: soft hull small", s.hit_radius(), 28.0)
	check("stella: soft contact at 33px", s.check_col(Vector2(33.0, 0.0)), false)
	s.spike_clock = 10.0    # early cycle = spiked
	check("stella: spiked shot shatters", s.check_hit(Vector2(20.0, 0.0)), false)
	check("stella: shatter still flashes", s.hit_flash, 1.0)
	check("stella: thorns reach", s.hit_radius(), 40.0)
	check("stella: spiked contact at 33px", s.check_col(Vector2(33.0, 0.0)), true)
	# radial volley against the stub
	var stub = StubGame.new()
	root.add_child(stub)
	s.game = stub
	s.spike_clock = 0.0
	s.radial_burst()
	check("stella: burst fires 6 thorns", stub.shots, 6)
	# every thorn leaves at the same fixed speed (dodge-puzzle rule) and the
	# six directions form an even hexagram (60 deg apart)
	var speed_ok := true
	var angs: Array = []
	for v in stub.vels:
		if not is_equal_approx(v.length(), 4.4):
			speed_ok = false
		angs.append(fposmod(rad_to_deg(atan2(v.y, v.x)), 360.0))
	angs.sort()
	var spacing_ok := true
	for i in 6:
		var gap := fposmod(angs[(i + 1) % 6] - angs[i], 360.0)
		if not is_equal_approx(gap, 60.0):
			spacing_ok = false
	check("stella: burst speed fixed", speed_ok, true)
	check("stella: burst is a hexagram", spacing_ok, true)
	s.game = null
	stub.queue_free()

	# --- world3d meshes ------------------------------------------------------
	var w3 = main.world3d
	var mh: ArrayMesh = w3._solid_mesh_build("halo")
	check("halo mesh: built", mh is ArrayMesh, true)
	var st_h: ArrayMesh = w3._solid_mesh("halo")
	check("halo mesh: cached by kind", w3._solid_mesh("halo") == st_h, true)
	# the hole must be REAL geometry: no vertex within the inner radius
	var min_r := 99.0
	var surf := mh.surface_get_arrays(0)
	var verts: PackedVector3Array = surf[ArrayMesh.ARRAY_VERTEX]
	for v in verts:
		min_r = minf(min_r, Vector2(v.x, v.y).length())
	check("halo mesh: hole is empty space", min_r > 0.4, true)
	var ms_build: ArrayMesh = w3._solid_mesh_build("stella")
	check("stella mesh: built", ms_build is ArrayMesh, true)
	var ms: ArrayMesh = w3._solid_mesh("stella")
	check("stella mesh: cached by kind", w3._solid_mesh("stella") == ms, true)
	# every facet normal must point AWAY from the origin (winding fix)
	var ssurf := ms.surface_get_arrays(0)
	var sverts: PackedVector3Array = ssurf[ArrayMesh.ARRAY_VERTEX]
	var snorms: PackedVector3Array = ssurf[ArrayMesh.ARRAY_NORMAL]
	var worst := 99.0
	for i in sverts.size():
		worst = minf(worst, snorms[i].dot(sverts[i].normalized()))
	check("stella mesh: winding outward", worst > 0.0, true)
	# exact tri count: one thorn tri per dodeca face EDGE (pentagons: 5 x 12)
	# runtime load, NOT a static Fx3d. ref: a global-class ref makes the -s
	# analyzer compile fx3d.gd -> background.gd -> player.gd before autoloads
	# register, spamming "Identifier not found: Controls" at startup.
	var Fx3dScr: GDScript = load("res://fx3d.gd")
	var sd: Dictionary = Fx3dScr._stellated_data()
	check("stella mesh: tri count = spike faces", sverts.size(), int(sd["spike_faces"].size()) * 3)

	# --- spawn pool gating ---------------------------------------------------
	main.level = 2
	check("pool L2: no halo", "halo" in kinds(main.ambient_pool()), false)
	main.level = 3
	check("pool L3: halo in", "halo" in kinds(main.ambient_pool()), true)
	check("pool L3: no stella", "stella" in kinds(main.ambient_pool()), false)
	main.level = 4
	check("pool L4: stella in", "stella" in kinds(main.ambient_pool()), true)

	# --- _spawn_of integration ----------------------------------------------
	var n0: int = main.enemies.size()
	main._spawn_of("halo")
	check("spawn halo: enemy appended", main.enemies.size(), n0 + 1)
	var eh = main.enemies[main.enemies.size() - 1]
	check("spawn halo: is HaloWarden", eh.get_script() == load("res://halo.gd"), true)
	check("spawn halo: proxy registered", main.world3d.has_entity(eh), true)
	main._spawn_of("stella")
	check("spawn stella: enemy appended", main.enemies.size(), n0 + 2)
	var es = main.enemies[main.enemies.size() - 1]
	check("spawn stella: is StellaWarden", es.get_script() == load("res://stella.gd"), true)
	check("spawn stella: proxy registered", main.world3d.has_entity(es), true)
	# cleanup so nothing lingers into frame 4
	for e2 in [eh, es]:
		e2.queue_free()
		main.enemies.erase(e2)

	print("FAILS: %d" % fails)
