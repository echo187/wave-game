class_name BossAegis
extends Node2D

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

# Third boss: Aegis Prime. Icosahedron projection — pentagonal symmetry
# (10-pointed star, nested pentagons, counter-rotating pentagram), emerald.
# Signature: homing pressure. Drops the HOMING LANCE blaster (Mega Man style).
var hp := 260
var max_hp := 260
var active := true
var angle := 0.0
var state := "enter"
var radius := 140.0
var boss_name := "AEGIS PRIME"
var phase := 1
var attack_timer := 90
var telegraph_timer := 0
var current_pattern := ""
var dying_timer := 0
var hit_flash := 0.0
var weapon_id := "homing_lance"  # the weapon this boss drops

# Punch the atmosphere spectacle (god-rays + lens flare) for a beat.
func _fx_flash(amt: float) -> void:
	var g = game
	if g and g.has_method("boss_flash"):
		g.boss_flash(amt)

const PATTERNS := {
	1: ["pent_wave", "aimed_lance"],
	2: ["pent_wave", "aimed_lance", "homing_swarm"],
	3: ["aegis_vortex", "homing_swarm", "aimed_lance"],
}

func _ready() -> void:
	position = Vector2(Game.WIDTH + 260.0, Game.HEIGHT * 0.5)

func setup(lvl: int) -> void:
	hp = 120 + lvl * 28
	max_hp = hp

func _process(_delta: float) -> void:
	queue_redraw()
	hit_flash = maxf(hit_flash - 0.05, 0.0)

func update(target: Vector2) -> void:
	match state:
		"enter":
			position.x -= 2.5
			var g = game
			if g and g.has_method("spawn_trail"):
				g.spawn_trail(position + Vector2(54.0, 0.0), Color(0.2, 0.95, 0.6), 2.4, 24)
			if position.x < Game.WIDTH * 0.68:
				_enter_phase(1)
		"fight":
			_update_fight(target)
		"telegraph":
			telegraph_timer -= 1
			if telegraph_timer == 2:
				_fx_flash(0.25)   # light swells a beat before the shot
			if telegraph_timer <= 0:
				state = "fight"
				_execute_pattern(target)
		"dying":
			dying_timer -= 1
			if dying_timer <= 0:
				active = false

func _enter_phase(p: int) -> void:
	phase = p
	state = "fight"
	attack_timer = 60
	var g = game
	if g:
		if g.has_method("show_banner"):
			g.show_banner("AEGIS  PHASE  %d" % p, "THE ICOSAHEDRON TURNS", Color(0.2, 0.95, 0.6), 1.6, false)
		if g.has_method("add_shake"):
			g.add_shake(10.0)
		if g.has_method("spawn_ring"):
			g.spawn_ring(position, Color(0.2, 0.95, 0.6), 20.0)
		if g.has_method("boss_flash"):
			g.boss_flash(0.9)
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
	# figure-eight drift: crosses the vertical centerline, harder to predict
	var t := float(Time.get_ticks_msec()) * 0.001 * speed_mult
	position.y = Game.HEIGHT * 0.5 + sin(t) * 120.0 + sin(t * 2.0) * 40.0 * (1.0 + (phase - 1) * 0.3)
	position.x -= 0.09 * speed_mult * Game.total_mult("enemy_speed")
	_check_phase()
	attack_timer -= 1
	if attack_timer <= 0:
		state = "telegraph"
		telegraph_timer = 25 - phase * 3
		var patterns: Array = PATTERNS.get(phase, PATTERNS[1])
		current_pattern = patterns[randi() % patterns.size()]

func _execute_pattern(_target: Vector2) -> void:
	var g = game
	if not g:
		return
	match current_pattern:
		"pent_wave":
			_fire_pent_wave(g)
		"aimed_lance":
			_fire_aimed_lance(g, _target)
		"homing_swarm":
			_fire_homing_swarm(g)
		"aegis_vortex":
			_fire_aegis_vortex(g)
	attack_timer = maxi(42, 100 - phase * 14)

# Ring of 10 with a wide gap — the icosahedron's 10 vertices, one missing.
func _fire_pent_wave(g) -> void:
	var n := 10
	var speed := (2.6 + phase * 0.45) * Game.total_mult("bullet_speed")
	var gap_a := randf() * TAU
	var gap_w := 0.55 - phase * 0.05
	for i in n:
		var a := TAU * float(i) / float(n)
		var d := absf(wrapf(a - gap_a, -PI, PI))
		if d < gap_w:
			continue
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

# Three piercing lances aimed at the player, slight fan.
func _fire_aimed_lance(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var speed := (4.2 + phase * 0.6) * Game.total_mult("bullet_speed")
	for i in 3:
		var a := base_a + (float(i) - 1.0) * 0.16
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

# Homing orbs that curve toward the player.
func _fire_homing_swarm(g) -> void:
	var n := 3 + phase
	var speed := (2.2 + phase * 0.3) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v, 0.05 + phase * 0.012, 360)

# Phase 3: staggered counter-rotating rings — a vortex.
func _fire_aegis_vortex(g) -> void:
	for burst in 3:
		var n := 8 + phase * 2
		var speed := (2.3 + phase * 0.4) * Game.total_mult("bullet_speed")
		var base_a := float(burst) * 0.618
		for i in n:
			var a := base_a + TAU * float(i) / float(n)
			var v := Vector2.from_angle(a) * speed
			g.spawn_enemy_bullet(position, v)

func check_hit(b: Vector2, dmg: int, wid: String = "") -> bool:
	if b.distance_to(position) < radius:
		var mult := 2.0 if wid == weapon_id else 1.0
		hp -= int(ceil(float(dmg) * mult))
		hit_flash = 1.0
		_check_phase()
		if hp <= 0:
			hp = 0
			active = false
			state = "dying"
			dying_timer = 60
			var g = game
			if g:
				if g.has_method("add_shake"):
					g.add_shake(25.0)
				if g.has_method("add_hit_stop"):
					g.add_hit_stop(10)
				if g.has_method("play_sound"):
					g.play_sound("break")
			_fx_flash(1.0)   # death-throes flash
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < radius

# --- Drawing: icosahedron projection, pentagonal symmetry ---

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var hp_ratio := float(hp) / float(maxi(1, max_hp))
	# HP color: emerald -> teal -> red
	var base_col: Color
	if hp_ratio > 0.6:
		base_col = Color(0.15, 0.9, 0.55)
	elif hp_ratio > 0.3:
		base_col = Color(0.1, 0.65, 0.75)
	else:
		base_col = Color(1.0, 0.15, 0.3)
	var pulse := 1.0 + 0.04 * sin(t * 3.0)
	var R := radius * pulse
	if state == "dying":
		var prog := 1.0 - float(dying_timer) / 60.0
		R *= (1.0 - prog * 0.5)
		base_col = base_col.lerp(Color.WHITE, prog * 0.8)
	if state == "telegraph":
		base_col = base_col.lerp(Color.WHITE, 0.4 + 0.3 * sin(t * 20.0))
	base_col = base_col.lerp(Color.WHITE, hit_flash * 0.35)
	var hue := Fx3d.color_hue(base_col)
	var sat := minf(0.9, Fx3d.color_sat(base_col) * 1.3)
	var spin := deg_to_rad(angle) * 0.1 + t * 0.28
	var d := Fx3d.solid_data("ico")
	# 3D Aegis: chroma icosahedron shield dome
	Fx3d.chroma(self, Vector2.ZERO, R * 0.6, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, d["verts"], d["faces"], d["edges"])
	# Sacred-geometry sigil rings (G1.6): 10-point star ring (the icosahedron's
	# vertex count) + pentagram + flower rosette — the shield's sigil layers.
	var apr := 0.0
	if state == "dying":
		apr = 1.0 - float(dying_timer) / 60.0
	var atg := 0.0
	if state == "telegraph":
		atg = 0.5 + 0.5 * sin(t * 20.0)
	var aa := (1.0 - apr) * (0.5 + 0.45 * atg)
	var ax := 1.0 + apr * 0.9 + atg * 0.12
	# Orbit rings (6d): chroma orbital rings keyed to the icosahedron's vertex
	# counts (10 + 5 star teeth); spin flares while telegraphing.
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.22 * ax, -t * 0.6 * (1.0 + atg * 1.5), 1.15, hue, minf(0.85, sat * 1.2), 1.0, 1.6, aa, 60, 10)
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.0 * ax, t * 0.8 * (1.0 + atg * 1.5), -1.0, fposmod(hue + 0.4, 1.0), minf(0.8, sat * 1.1), 1.0, 1.3, aa * 0.85, 52, 5)
	Fx3d.sacred_ring(self, Vector2.ZERO, R * 0.72 * ax, -t * 0.2, base_col, Fx3d.Sacred.FLOWER, 1.0, aa * 0.6)
	# Center core
	var glow := base_col
	glow.a = 0.3 + 0.2 * sin(t * 4.0)
	draw_circle(Vector2.ZERO, 16.0, glow)
	var core := Color(1.0, 1.0, 1.0)
	core.a = 0.9
	draw_circle(Vector2.ZERO, 6.0, core)

func _draw_star_ring(r: float, points: int, rot_deg: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var ang := deg_to_rad(float(i) * (360.0 / float(points * 2)) + rot_deg)
		var rad := r if i % 2 == 0 else r * 0.8
		pts.append(Vector2.from_angle(ang) * rad)
	pts.append(pts[0])
	var glow := col
	glow.a = 0.18
	draw_polyline(pts, glow, width + 5.0)
	var main := col
	main.a = 0.85
	draw_polyline(pts, main, width)

func _pentagon(r: float, rot_deg: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 5:
		var ang := deg_to_rad(float(i) * 72.0 + rot_deg)
		pts.append(Vector2.from_angle(ang) * r)
	pts.append(pts[0])
	var glow := col
	glow.a = 0.16
	draw_polyline(pts, glow, width + 5.0)
	var main := col
	main.a = 0.85
	draw_polyline(pts, main, width)

func _pentagram(r: float, rot_deg: float, col: Color, width: float) -> void:
	# five-pointed star: connect every second vertex of the pentagon
	var pts := PackedVector2Array()
	var order := [0, 2, 4, 1, 3, 0]
	for i in order:
		var ang := deg_to_rad(float(i) * 72.0 + rot_deg)
		pts.append(Vector2.from_angle(ang) * r)
	var glow := col
	glow.a = 0.18
	draw_polyline(pts, glow, width + 4.0)
	var main := col
	main.a = 0.8
	draw_polyline(pts, main, width)
