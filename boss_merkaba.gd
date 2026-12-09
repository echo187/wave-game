class_name BossMerkaba
extends Node2D

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

# Second boss: the Merkaba Warden. Two interlocking tetrahedra (a 3D Star of
# David), violet. Heavier on radial/spiral pressure than Solstice.
# Drops the NOVA BURST blaster (Mega Man style).
var hp := 220
var max_hp := 220
var active := true
var angle := 0.0
var state := "enter"
var radius := 130.0
var boss_name := "MERKABA WARDEN"
var phase := 1
var attack_timer := 90
var telegraph_timer := 0
var current_pattern := ""
var dying_timer := 0
var weapon_id := "nova_burst"  # the weapon this boss drops

# Punch the atmosphere spectacle (god-rays + lens flare) for a beat.
func _fx_flash(amt: float) -> void:
	var g = game
	if g and g.has_method("boss_flash"):
		g.boss_flash(amt)

const PATTERNS := {
	1: ["radial_burst", "spiral_stream"],
	2: ["radial_burst", "spiral_stream", "aimed_spread"],
	3: ["nova_storm", "spiral_stream", "aimed_spread"],
}

func _ready() -> void:
	position = Vector2(Game.WIDTH + 240.0, Game.HEIGHT * 0.5)

func setup(lvl: int) -> void:
	hp = 100 + lvl * 24
	max_hp = hp

func _process(_delta: float) -> void:
	queue_redraw()

func update(target: Vector2) -> void:
	match state:
		"enter":
			position.x -= 2.5
			var g = game
			if g and g.has_method("spawn_trail"):
				g.spawn_trail(position + Vector2(50.0, 0.0), Color(0.7, 0.3, 1.0), 2.2, 22)
			if position.x < Game.WIDTH * 0.70:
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
			g.show_banner("WARDEN  PHASE  %d" % p, "THE MERKABA TURNS", Color(0.7, 0.4, 1.0), 1.6, false)
		if g.has_method("add_shake"):
			g.add_shake(10.0)
		if g.has_method("spawn_ring"):
			g.spawn_ring(position, Color(0.7, 0.4, 1.0), 20.0)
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
	position.y = Game.HEIGHT * 0.5 + sin(Time.get_ticks_msec() * 0.001 * speed_mult) * (110.0 + phase * 25.0)
	position.x -= 0.08 * speed_mult * Game.total_mult("enemy_speed")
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
		"radial_burst":
			_fire_radial_burst(g)
		"spiral_stream":
			_fire_spiral(g)
		"aimed_spread":
			_fire_aimed_spread(g, _target)
		"nova_storm":
			_fire_nova_storm(g)
	attack_timer = maxi(45, 105 - phase * 15)

func _fire_radial_burst(g) -> void:
	var n := 12 + phase * 4
	var speed := (2.6 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in n:
		var a := TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

func _fire_spiral(g) -> void:
	var n := 10 + phase * 4
	var speed := (2.2 + phase * 0.4) * Game.total_mult("bullet_speed")
	var base_a := randf() * TAU
	for i in n:
		var a := base_a + TAU * float(i) / float(n)
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

func _fire_aimed_spread(g, target: Vector2) -> void:
	var base_a := (target - position).angle()
	var n := 5 + phase * 2
	var spread := 0.5
	var speed := (3.6 + phase * 0.5) * Game.total_mult("bullet_speed")
	for i in n:
		var a := base_a + (float(i) - float(n - 1) / 2.0) * (spread / float(n))
		var v := Vector2.from_angle(a) * speed
		g.spawn_enemy_bullet(position, v)

func _fire_nova_storm(g) -> void:
	# three quick concentric rings with staggered rotation
	for burst in 3:
		var n := 8 + phase * 2
		var speed := (2.4 + phase * 0.4) * Game.total_mult("bullet_speed")
		var base_a := float(burst) * 0.35
		for i in n:
			var a := base_a + TAU * float(i) / float(n)
			var v := Vector2.from_angle(a) * speed
			g.spawn_enemy_bullet(position, v)

func check_hit(b: Vector2, dmg: int, weapon_id: String = "") -> bool:
	if b.distance_to(position) < radius:
		var mult := 2.0 if weapon_id == self.weapon_id else 1.0
		hp -= int(ceil(float(dmg) * mult))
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

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var hp_ratio := float(hp) / float(maxi(1, max_hp))
	# HP color: violet -> magenta -> red
	var base_col: Color
	if hp_ratio > 0.6:
		base_col = Color(0.62, 0.35, 1.0)
	elif hp_ratio > 0.3:
		base_col = Color(0.85, 0.2, 0.9)
	else:
		base_col = Color(1.0, 0.15, 0.3)
	var pulse := 1.0 + 0.04 * sin(t * 3.0)
	var R := radius * pulse
	# dying: shrink + white flash
	if state == "dying":
		var prog := 1.0 - float(dying_timer) / 60.0
		R *= (1.0 - prog * 0.5)
		base_col = base_col.lerp(Color.WHITE, prog * 0.8)
	# telegraph: bright white pulse
	if state == "telegraph":
		base_col = base_col.lerp(Color.WHITE, 0.4 + 0.3 * sin(t * 20.0))
	var hue := Fx3d.color_hue(base_col)
	var sat := minf(0.9, Fx3d.color_sat(base_col) * 1.3)
	var spin := deg_to_rad(angle) * 0.1 + t * 0.24
	var du := Fx3d.solid_data("tetra")
	var dd := Fx3d.solid_data("tetra_down")
	# 3D Merkaba: two interpenetrating chroma tetrahedra
	Fx3d.chroma(self, Vector2.ZERO, R * 0.62, spin, -0.5, hue, sat, 1.0, 2.0, 0.2, 0.8, du["verts"], du["faces"], du["edges"])
	Fx3d.chroma(self, Vector2.ZERO, R * 0.62, spin, -0.5, fposmod(hue + 0.5, 1.0), sat, 1.0, 2.0, 0.2, 0.8, dd["verts"], dd["faces"], dd["edges"])
	# Sacred-geometry sigil rings (G1.6): twin counter-rotating hexagrams
	# frame the merkaba; a slow flower rosette turns inside them.
	var mpr := 0.0
	if state == "dying":
		mpr = 1.0 - float(dying_timer) / 60.0
	var mtg := 0.0
	if state == "telegraph":
		mtg = 0.5 + 0.5 * sin(t * 20.0)
	var ma := (1.0 - mpr) * (0.5 + 0.45 * mtg)
	var mx := 1.0 + mpr * 0.9 + mtg * 0.12
	# Orbit rings (6d): twin chroma hexagram-modulated orbital rings, spin flares
	# while telegraphing; slow flower rosette keeps turning inside.
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.2 * mx, t * 0.85 * (1.0 + mtg * 1.5), 1.25, hue, minf(0.9, sat * 1.3), 1.0, 1.6, ma, 56, 6)
	Fx3d.orbit_ring(self, Vector2.ZERO, R * 1.2 * mx, -t * 0.7 * (1.0 + mtg * 1.5) + 2.0, -1.15, fposmod(hue + 0.5, 1.0), minf(0.9, sat * 1.2), 1.0, 1.3, ma * 0.75, 56, 6)
	Fx3d.sacred_ring(self, Vector2.ZERO, R * 0.78 * mx, -t * 0.2, base_col, Fx3d.Sacred.FLOWER, 1.0, ma * 0.6)
	# Center core
	var glow := base_col
	glow.a = 0.3 + 0.2 * sin(t * 4.0)
	draw_circle(Vector2.ZERO, 16.0, glow)
	var core := Color(1.0, 1.0, 1.0)
	core.a = 0.9
	draw_circle(Vector2.ZERO, 6.0, core)

func _hexagram(r: float, rot_deg: float, col: Color, width: float) -> void:
	for offset in [0.0, 180.0]:
		var pts := PackedVector2Array()
		for i in 3:
			var ang := deg_to_rad(float(i) * 120.0 + rot_deg + offset)
			pts.append(Vector2.from_angle(ang) * r)
		pts.append(pts[0])
		var glow := col
		glow.a = 0.16
		draw_polyline(pts, glow, width + 5.0)
		var main := col
		main.a = 0.85
		draw_polyline(pts, main, width)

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
