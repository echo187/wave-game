class_name Boss
extends Node2D

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

var hp := 200
var max_hp := 200
var active := true
var angle := 0.0
# G3.7: sigil spin angles are ACCUMULATED per-frame — never t*rate(t), which
# made the rings whip around every time the telegraph rate oscillated.
var ring1_spin := 0.0
var ring2_spin := 0.0
var flower_spin := 0.0
var state := "enter"  # "enter" | "fight" | "telegraph" | "dying"
var radius := 120.0
var boss_name := "SOLSTICE"
var phase := 1
var attack_timer := 0
var telegraph_timer := 0
var current_pattern := ""
var hit_flash := 0.0
var death_timer := 0
var weapon_id := "twin_fang"  # the weapon this boss drops

# Punch the atmosphere spectacle (god-rays + lens flare) for a beat.
func _fx_flash(amt: float) -> void:
	var g = game
	if g and g.has_method("boss_flash"):
		g.boss_flash(amt)

const PATTERNS := {
	1: ["aimed_spread", "radial_burst"],
	2: ["aimed_spread", "radial_burst", "spiral_stream"],
	3: ["aimed_spread", "radial_burst", "spiral_stream", "bullet_curtain"],
}

func _ready() -> void:
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "boss", radius * 1.2)

	position = Vector2(Game.WIDTH + 220.0, Game.HEIGHT * 0.42)

func setup(lvl: int) -> void:
	hp = 80 + lvl * 20
	max_hp = hp

func _process(delta: float) -> void:
	queue_redraw()
	hit_flash = maxf(hit_flash - 0.04, 0.0)
	var tg := 0.0
	if state == "telegraph":
		tg = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * 15.0)
	var rate := 1.0 + tg * 1.5
	ring1_spin += delta * 0.7 * rate
	ring2_spin -= delta * 0.95 * rate
	flower_spin += delta * 0.18

# G3.7: make sure the 3-D proxy + sigil rig are always released with the boss
# (main.gd does not unregister bosses itself; mines/darts do it in theirs).
func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func update(target: Vector2) -> void:
	if state == "enter":
		position.x -= 2.5
		var g = game
		if g and g.has_method("spawn_trail"):
			g.spawn_trail(position + Vector2(46.0, 0.0), Color(1.0, 0.7, 0.3), 2.2, 22)
		if position.x < Game.WIDTH * 0.72:
			state = "fight"
			_enter_phase(1)
	elif state == "fight":
		_update_fight(target)
	elif state == "telegraph":
		telegraph_timer -= 1
		position.y = Game.HEIGHT * 0.42 + sin(Time.get_ticks_msec() * 0.001) * 40.0
		if telegraph_timer == 2:
			_fx_flash(0.25)   # light swells a beat before the shot
		if telegraph_timer <= 0:
			_execute_attack(target)
			state = "fight"
	elif state == "dying":
		death_timer += 1
		if death_timer >= 60:
			active = false

func _enter_phase(p: int) -> void:
	phase = p
	attack_timer = 0
	var g = game
	if g:
		if g.has_method("add_shake"):
			g.add_shake(10.0 + p * 5.0)
		if g.has_method("play_sound"):
			g.play_sound("level_up")
		if g.has_method("boss_flash"):
			g.boss_flash(0.9)
		if g.has_method("show_banner"):
			var names := {1: "PHASE I", 2: "PHASE II", 3: "PHASE III - FURY"}
			var cols := {1: Color(1.0, 0.8, 0.2), 2: Color(1.0, 0.5, 0.2), 3: Color(1.0, 0.2, 0.2)}
			g.show_banner("BOSS %s" % names.get(p, ""), "", cols.get(p, Color.WHITE), 1.8)
	if game != null and game.has_method("boss_phase_music"):
		game.boss_phase_music(p)

func _check_phase() -> void:
	var ratio := float(hp) / float(maxi(1, max_hp))
	if phase == 1 and ratio <= 0.6:
		_enter_phase(2)
	elif phase == 2 and ratio <= 0.3:
		_enter_phase(3)

func _update_fight(target: Vector2) -> void:
	angle += 1.0
	var speed_mult := 1.0 + (phase - 1) * 0.4
	position.y = Game.HEIGHT * 0.42 + sin(Time.get_ticks_msec() * 0.001 * speed_mult) * (100.0 + phase * 30.0)
	position.x -= 0.1 * speed_mult * Game.total_mult("enemy_speed")
	if position.x < Game.WIDTH * 0.3:
		position.x = Game.WIDTH * 0.3
	_check_phase()
	attack_timer += 1
	var cd := maxi(40, 100 - phase * 15)
	if attack_timer >= cd:
		attack_timer = 0
		state = "telegraph"
		telegraph_timer = 25 - phase * 3
		var patterns: Array = PATTERNS.get(phase, PATTERNS[1])
		current_pattern = patterns[randi() % patterns.size()]

func _execute_attack(target: Vector2) -> void:
	var g = game
	match current_pattern:
		"aimed_spread":
			_fire_aimed_spread(g, target)
		"radial_burst":
			_fire_radial_burst(g)
		"spiral_stream":
			_fire_spiral(g)
		"bullet_curtain":
			_fire_curtain(g)
	if g and g.has_method("play_sound"):
		g.play_sound("shoot")

func _fire_aimed_spread(g, target: Vector2) -> void:
	var dir := (target - position).normalized()
	var n := 5 + phase * 2
	var spread := 0.25 + phase * 0.08
	for i in n:
		var t := float(i) / float(maxi(1, n - 1)) - 0.5
		var a := dir.angle() + t * spread * 2.0
		var v := Vector2.from_angle(a) * (3.5 + phase * 0.5) * Game.total_mult("bullet_speed")
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, v)

func _fire_radial_burst(g) -> void:
	var n := 10 + phase * 4
	var speed := (2.5 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in n:
		var a := TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, v)

func _fire_spiral(g) -> void:
	var n := 8 + phase * 4
	var speed := (2.0 + phase * 0.4) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(position, v)

func _fire_curtain(g) -> void:
	var gap_y := randf_range(120.0, Game.HEIGHT - 120.0)
	var gap_size := 100.0
	var speed := 3.0 * Game.total_mult("bullet_speed")
	for y in range(0, int(Game.HEIGHT), 45):
		if absf(float(y) - gap_y) < gap_size:
			continue
		var v := Vector2(-speed, 0)
		if g and g.has_method("spawn_enemy_bullet"):
			g.spawn_enemy_bullet(Vector2(position.x - 80.0, float(y)), v)

func check_hit(b: Vector2, dmg: int, wid: String = "") -> bool:
	if b.distance_to(position) < radius:
		if wid == weapon_id:
			dmg *= 2
		hp -= dmg
		hit_flash = 1.0
		_check_phase()
		if hp <= 0:
			state = "dying"
			death_timer = 0
			active = false
			_fx_flash(1.0)   # death-throes flash
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < radius

# G3.7: the world3d sigil rig reads this every frame — ACCUMULATED spin angles
# (no t*rate jumps), the boss colour language, telegraph glow + death progress.
func boss_visual() -> Dictionary:
	var glow := 0.0
	if state == "telegraph":
		glow = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * 15.0)
	var die := 0.0
	if state == "dying":
		die = clampf(float(death_timer) / 60.0, 0.0, 1.0)
	return {"col": boss_col(), "glow": glow, "die": die,
			"s1": ring1_spin, "s2": ring2_spin, "sf": flower_spin}

# --- Drawing ---

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var hp_ratio := float(hp) / float(maxi(1, max_hp))

	# Death: shrink + white flash
	var scale := 1.0
	var white_mix := 0.0
	if state == "dying":
		var dt := float(death_timer) / 60.0
		scale = 1.0 - dt * 0.5
		white_mix = dt * 0.8

	# Telegraph: white pulse
	var telegraph_glow := 0.0
	if state == "telegraph":
		telegraph_glow = 0.5 + 0.5 * sin(t * 15.0)

	# HP-based color: gold -> orange -> red
	var base_col: Color
	if hp_ratio > 0.6:
		base_col = Color(1.0, 0.82, 0.1)
	elif hp_ratio > 0.3:
		base_col = Color(1.0, 0.48, 0.08)
	else:
		base_col = Color(1.0, 0.15, 0.1)

	# Phase 3: red tint
	if phase >= 3:
		base_col = base_col.lerp(Color(1.0, 0.1, 0.1), 0.3)

	# Telegraph: lerp toward white
	if telegraph_glow > 0.0:
		base_col = base_col.lerp(Color.WHITE, telegraph_glow * 0.5)

	# Hit flash
	base_col = base_col.lerp(Color.WHITE, hit_flash * 0.35)

	# Death: lerp toward white
	base_col = base_col.lerp(Color.WHITE, white_mix)

	var pulse := 1.0 + 0.04 * sin(t * 3.0)
	var R := radius * pulse * scale
	var hue := Fx3d.color_hue(base_col)
	var sat := minf(0.9, Fx3d.color_sat(base_col) * 1.3)
	var spin := deg_to_rad(angle) * 0.1 + t * 0.24
	# G3.2: the core solid is a real 3-D proxy; 2-D chroma draw retired.
	if not (game != null and game.world3d != null and game.world3d.has_entity(self)):
		# 3D Solstice: chroma dodecahedron core (the sacred solid)
		var d := Fx3d.solid_data("dodeca")
		Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
	# G3.7: the 2-D sigil rings (orbit_ring / sacred_ring lines) are RETIRED —
	# the world3d sigil rig (two solid torus rings + flower-of-life rosette)
	# rides the 3-D proxy instead, with accumulated spin and boss-colour drive.
	# Center glow core
	var glow := base_col
	glow.a = 0.25 + 0.15 * sin(t * 4.0)
	draw_circle(Vector2.ZERO, 14.0 * scale, glow)
	var core := Color(1.0, 1.0, 1.0)
	core.a = 0.85
	draw_circle(Vector2.ZERO, 5.0 * scale, core)

# G3.2: HP color language shared by the 3-D proxy material (boss_col).
func boss_col() -> Color:
	# exact mirror of _draw's colour language (G3.2): gold -> orange -> red,
	# phase-3 red tint, telegraph white pulse, hit flash, death white mix
	var t := float(Time.get_ticks_msec()) * 0.001
	var hp_ratio := float(hp) / float(maxi(1, max_hp))
	var base_col: Color
	if hp_ratio > 0.6:
		base_col = Color(1.0, 0.82, 0.1)
	elif hp_ratio > 0.3:
		base_col = Color(1.0, 0.48, 0.08)
	else:
		base_col = Color(1.0, 0.15, 0.1)
	if phase >= 3:
		base_col = base_col.lerp(Color(1.0, 0.1, 0.1), 0.3)
	if state == "telegraph":
		base_col = base_col.lerp(Color.WHITE, (0.5 + 0.5 * sin(t * 15.0)) * 0.5)
	base_col = base_col.lerp(Color.WHITE, hit_flash * 0.35)
	if state == "dying":
		var dt := float(death_timer) / 60.0
		base_col = base_col.lerp(Color.WHITE, dt * 0.8)
	return base_col

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var spin := deg_to_rad(angle) * 0.1 + t * 0.25
	var scl := 1.0
	if state == "dying":
		scl = 1.0 - float(death_timer) / 60.0 * 0.5
	# G3.2b: scale is the death-shrink factor ONLY. The old code returned
	# radius*1.2*scl/100, which multiplied with the registered px=radius*1.2 to
	# give a ~207px boss over a ~173px 2-D solid - the "severe glitch" was this
	# double-count plus the 2-D spectacle overdraw on top.
	return {"basis": Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, -0.5), "col": boss_col(), "scale": scl}

func _draw_star_ring(r: float, points: int, rot_deg: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var ang := deg_to_rad(float(i) * (360.0 / float(points * 2)) + rot_deg)
		var rad := r if i % 2 == 0 else r * 0.82
		pts.append(Vector2.from_angle(ang) * rad)
	pts.append(pts[0])
	var glow := col
	glow.a = 0.18
	draw_polyline(pts, glow, width + 5.0)
	var main := col
	main.a = 0.9
	draw_polyline(pts, main, width)

func _draw_hexagram(r: float, rot_deg: float, col: Color, width: float) -> void:
	for offset in [0.0, 180.0]:
		var pts := PackedVector2Array()
		for i in 3:
			var ang := deg_to_rad(float(i) * 120.0 + rot_deg + offset)
			pts.append(Vector2.from_angle(ang) * r)
		pts.append(pts[0])
		var glow := col
		glow.a = 0.14
		draw_polyline(pts, glow, width + 4.0)
		var main := col
		main.a = 0.75
		draw_polyline(pts, main, width)

func draw_sierpinski(c: Vector2, size: float, ang: float, col: Color, depth: int) -> void:
	var a1 := deg_to_rad(ang)
	var p1 := c + Vector2.from_angle(a1) * size
	var p2 := c + Vector2.from_angle(a1 + 2.094) * size
	var p3 := c + Vector2.from_angle(a1 + 4.188) * size
	if depth == 0:
		draw_polyline(PackedVector2Array([p1, p2, p3, p1]), col, 2.0)
	else:
		var ns := size / 2.0
		draw_sierpinski(c + Vector2.from_angle(a1) * ns, ns, ang, col, depth - 1)
		draw_sierpinski(c + Vector2.from_angle(a1 + 2.094) * ns, ns, ang, col, depth - 1)
		draw_sierpinski(c + Vector2.from_angle(a1 + 4.188) * ns, ns, ang, col, depth - 1)
