class_name FuelPickup
extends Node2D

# R5b: a boss-weapon fuel cell dropped by the boss that fires it. Same drift /
# magnet / collect language as EssenceShard, but collecting banks a cell into
# Meta.fuel — it never touches essence. One entity per cell (count is always 1
# at the node level; spawn_fuel_drop scatters the burst).
var wid := ""      # weapon this cell feeds (a Game.FUEL_ROWS id)
var count := 1     # cells granted on collect
var active := true
var life := 900.0  # ~15s at 60Hz — longer than a shard so a boss burst is catchable
var max_life := 900.0
var vel := Vector2.ZERO
var seed := 0.0
var game  # G3.3b: back-ref to main, set at spawn; used to register the 3-D proxy

func _ready() -> void:
	seed = randf() * TAU
	if game != null and game.world3d != null:
		# P5: >=24 SCREEN px rule (measured by _cap_p5_drops AABB projection);
		# the 0.8 stage scale rides in entity_visual. 38 reg * ~0.61 * 0.8
		# ~ 18.5 + stage -> ~24 screen px, still visually smaller than powerups.
		game.world3d.register_entity_as(self, "fuel", 38.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	# a small spinning hexagonal cell in the weapon's own colour
	var t := float(Time.get_ticks_msec()) / 1000.0
	var st := Fx3d.stage(position.y)
	return {"basis": Basis(Vector3.UP, t * 1.8 + seed) * Basis(Vector3.FORWARD, 0.5),
			"col": fuel_color(),
			"scale": st.x * 0.8,
			# P5: cells hover a hair above the floor and breathe - items,
			# not floor decals (shards stay floor-hugging by contrast).
			"lift": 0.05 + 0.03 * sin(t * 2.1 + seed),
			"off": Vector3(0.0, sin(t * 2.4 + seed) * 3.0, 0.0)}

func fuel_color() -> Color:
	var bw = Game.BOSS_WEAPONS.get(wid, {})
	if bw is Dictionary and bw.has("color"):
		return bw["color"]
	return Color(0.3, 0.8, 1.0)

func update() -> void:
	life -= 1.0
	if life <= 0.0:
		active = false
		position += vel
		vel *= 0.94
	var st := Fx3d.stage(position.y)
	scale = Vector2(st.x, st.x)
	modulate = Color(1.0, 1.0, 1.0, st.y)

func check_collect(p: Vector2) -> bool:
	if p.distance_to(position) < 34.0:
		active = false
		return true
	return false

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	if life <= 0.0:
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var a := 1.0
	if life < max_life * 0.25:
		a = life / (max_life * 0.25)
	var bob := sin(t * 2.4 + seed) * 3.0
	var c := fuel_color()
	# soft halo
	var g := c
	g.a = 0.22 * a
	draw_circle(Vector2(0, bob), 13.0, g)
	# hexagonal cell body
	var s := 8.0
	var cc := Vector2(0, bob)
	var pts := PackedVector2Array()
	for i in 6:
		var ang := TAU * float(i) / 6.0 - PI / 2.0
		pts.append(cc + Vector2.from_angle(ang) * s)
	draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.85 * a))
	draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.9 * a), 1.5, true)
	# inner core pip
	draw_circle(cc, 2.5, Color(1.0, 1.0, 1.0, a))
