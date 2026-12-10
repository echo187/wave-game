class_name Player
extends Node2D

var game  # back-ref to main: world entities live in the bullet-time
# SubViewport, so get_parent() is NOT main (that once silently broke boss/enemy fire + SFX)

var facing := 0.0
var vel := Vector2.ZERO
var spin_phase := 0.0
var shield_hp := 3
var shield_max := 3
var shield_recharge := 0
var shield_recharge_max := 300
var weapon_level := 1
var invuln := 0
var invincible := 0
var speed_boost := 0
var stamina := 100.0
var stamina_max := 100.0
var xp := 0
var level := 1
var xp_to_next := 60
var trail_tick := 0
var ghosts: Array = []

# G3.2: 3-D proxy lifecycle (same self-registration pattern as octa_dart)
func _ready() -> void:
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "ship", 60.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)
var charging := false
var charge := 0.0
var mouse_aim := false         # set by main while the cursor is the aiming source
var aim_point := Vector2.ZERO  # world-space point the ship faces while mouse_aim
var damage_mult := 1.0   # set from Meta upgrades at run start
var revives_left := 0    # set from Meta upgrades at run start
var weapon_powerup := 0  # W-pickup count (feeds Meta.recompute so tiers aren't clobbered)
var equipped_weapon := ""  # set from Meta at run start
# --- time dilation (chrono) ---
var chrono := 0.0
var chrono_max := 100.0
var chrono_recharge := 9.0   # per second (real time)
var chrono_drain := 22.0     # per second (real time)
var chrono_boost := 1.0      # movement boost while slow-mo active (set by main)
var is_boosting := false     # SHIFT sprint active + moving (drives atmosphere warp streaks)

# Equipment: 3 loadout slots + the mods you've unlocked by leveling
var loadout: Array = ["", "", ""]
var unlocked: Array = []

# Free movement across the whole screen (40px safety margin on every edge).
const BOUNDS := Rect2(40.0, 40.0, 920.0, 720.0)

func ship_color() -> Color:
	var col := Color(0.0, 1.0, 1.0)
	if weapon_level == 2:
		col = Color(1.0, 0.392, 1.0)
	elif weapon_level >= 3:
		col = Color(1.0, 1.0, 0.0)
	return col

func has_mod(id: String) -> bool:
	return loadout.has(id)

func _process(_delta: float) -> void:
	is_boosting = Input.is_key_pressed(KEY_SHIFT) and stamina > 1.0 and vel.length() > 3.0
	# afterimage ghosts while moving
	if vel.length() > 5.0:
		ghosts.append({"pos": position, "facing": facing, "a": 1.0})
	for g in ghosts:
		g["a"] -= 0.10
	ghosts = ghosts.filter(func(g): return float(g["a"]) > 0.0)
	if ghosts.size() > 10:
		ghosts = ghosts.slice(ghosts.size() - 10)
	if vel.length() > 3.0:
		trail_tick += 1
		if trail_tick % 2 == 0:
			var g = game
			if g and g.has_method("spawn_trail"):
				var dir := Vector2.from_angle(facing)
				var c := ship_color()
				if is_boosting:
					c = c.lerp(Color.WHITE, 0.5)
				g.spawn_trail(position - dir * 26.0, c, 2.4 if is_boosting else 1.6)
	queue_redraw()

func update() -> void:
	if invuln > 0:
		invuln -= 1
	if invincible > 0:
		invincible -= 1
	if speed_boost > 0:
		speed_boost -= 1
	# --- shield recharge: regrow one point (Aegis makes it faster) ---
	shield_recharge_max = 140 if has_mod("aegis") else 240
	var recharge_time := shield_recharge_max
	if shield_hp < shield_max:
		shield_recharge += 1
		if shield_recharge >= recharge_time:
			shield_recharge = 0
			shield_hp += 1
	else:
		shield_recharge = 0
	# --- stamina regen ---
	if stamina < stamina_max:
		stamina = minf(stamina_max, stamina + 0.6)

	# --- charge shot (Mega Man style): hold SPACE to charge, release to fire ---
	if charging:
		var was_full := charge >= 1.0
		charge = minf(1.0, charge + 1.0 / 54.0)
		if charge >= 1.0 and not was_full:
			var g = game
			if g and g.has_method("play_sound"):
				g.play_sound("charge_ready")

	# --- direct 2D movement (scroller) ---
	var acc := 0.85
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1.0
	if input_dir != Vector2.ZERO:
		input_dir = input_dir.normalized()
		var boosting := Input.is_key_pressed(KEY_SHIFT) and stamina > 1.0
		var base := 1.0 + 0.5 * (1.0 if speed_boost > 0 else 0.0)
		var power := acc * base * (2.3 if boosting else 1.0) * chrono_boost * Game.total_mult("player_speed")
		if boosting:
			var drain := 0.7 if has_mod("afterburner") else 1.05
			stamina = maxf(0.0, stamina - drain)
		vel += input_dir * power
	if mouse_aim:
		facing = lerp_angle(facing, (aim_point - position).angle(), 0.28)
	elif input_dir != Vector2.ZERO:
		facing = lerp_angle(facing, input_dir.angle(), 0.28)
	position += vel
	vel *= 0.90
	position = position.clamp(BOUNDS.position, BOUNDS.end)
	# pyramid spin: base rate + extra while thrusting / boosting, eases back when coasting
	var boost_now := Input.is_key_pressed(KEY_SHIFT) and stamina > 1.0
	var spin_rate := 1.8 + minf(vel.length() * 0.40, 5.0) + (3.0 if boost_now else 0.0)
	spin_phase += spin_rate * (1.0 / 60.0)  # update() runs on main.gd's fixed STEP (1/60)

func add_xp(n: int) -> void:
	xp += n
	while xp >= xp_to_next:
		xp -= xp_to_next
		level_up()

func level_up() -> void:
	level += 1
	xp_to_next = int(xp_to_next * 1.35)
	# purchased gear + natural growth now scale with level (see Meta.recompute)
	Meta.recompute(self)
	shield_hp = shield_max  # level-up reward: full shield
	# unlock a new mod each level
	var table := {2: "sharpshot", 3: "aegis", 4: "overdrive", 5: "afterburner", 6: "magnet"}
	if table.has(level) and not unlocked.has(table[level]):
		unlocked.append(table[level])

func _draw() -> void:
	if invuln > 0 and (int(Time.get_ticks_msec() / 90) % 2 == 0):
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var col := ship_color()
	# invincibility shimmer
	if invincible > 0:
		col = col.lerp(Color.WHITE, 0.35 + 0.3 * sin(t * 12.0))
	# subtle idle bob (render-only, keeps collision honest)
	var off := Vector2(0.0, sin(t * 2.2) * 2.5)
	# slow spin about the ship's own long axis (the apex stays locked to facing)
	var spin := spin_phase
	# chroma: base hue cycles over time; each face is offset from it
	var hue := fposmod(t * 0.12, 1.0)
	var sat := 0.85
	var val := 0.82
	# afterimage ghosts (faint Sierpinski pyramids, drawn behind the ship)
	for g in ghosts:
		var rel: Vector2 = Vector2(g["pos"]) - position
		var ga: float = float(g["a"])
		Fx3d.sierp(self, rel, 16.0, spin, float(g["facing"]), hue, sat, val, 1.2, 0.0, 0.15 * ga, 0.25, 1)
	# translucent 3D bubble shield (brighter the fuller the shield is)
	var shield_pulse := float(shield_hp) / float(maxi(1, shield_max)) * 0.6
	Fx3d.bubble(self, off, 46.0, hue, sat, val, t * 0.4, shield_pulse)
	# G3.2: the ship body is a real 3-D proxy now; the 2-D Sierpinski draw is
	# retired (ghosts/bubble/shield/cockpit stay 2-D until G3.3).
	var has3d: bool = game != null and game.world3d != null and game.world3d.has_entity(self)
	# --- Sierpinski pyramid ship (apex points along facing, slow spin) ---
	var ship_size := 30.0
	if not has3d:
		Fx3d.sierp(self, off, ship_size, spin, facing, hue, sat, val, 1.2, 0.06, 1.0, 0.25, 2)
	# nose = the apex (points along facing); cockpit dot at the tip
	var ndir := Vector2.from_angle(facing)
	var nose := off + ndir * (ship_size * 0.92)
	var cockpit := Color(1.0, 1.0, 1.0)
	cockpit.a = 0.9
	draw_circle(nose, 3.0, cockpit)
	# engine glow at the tail (behind the base)
	var tail_c := off - ndir * (ship_size * 0.35)
	var boosting := (Input.is_key_pressed(KEY_SHIFT) and stamina > 1.0) or speed_boost > 0
	var eng_r := 4.0 + 2.0 * sin(t * 20.0)
	if boosting:
		eng_r = 9.0 + 4.0 * sin(t * 34.0)
	var eng := col
	eng.a = 0.5 + 0.25 * sin(t * 20.0)
	var engw := col
	engw.a = 0.2
	draw_circle(tail_c, eng_r * 1.8, engw)
	draw_circle(tail_c, eng_r, eng)
	# shield ring
	if shield_hp > 0:
		var scol := Color(0.0, (100.0 + shield_hp * 40.0) / 255.0, 1.0)
		scol.a = 0.5 + 0.2 * sin(t * 3.0)
		draw_arc(off, 40.0, 0.0, TAU, 48, scol, 2.0)
	# --- charge orb at the nose (Mega Man style) ---
	if charging and charge > 0.02:
		var c := col.lerp(Color.WHITE, 0.3 + 0.5 * charge)
		var r := 3.0 + charge * 10.0
		if charge >= 1.0:
			r += 1.5 * sin(t * 14.0)
		var halo := c
		halo.a = 0.35 + 0.25 * charge
		draw_circle(nose, r * 2.2, halo)
		draw_circle(nose, r, c)
		var core := Color(1.0, 1.0, 1.0)
		core.a = 0.5 + 0.5 * charge
		draw_circle(nose, r * 0.45, core)
		if charge >= 1.0:
			var ring := Color(1.0, 1.0, 1.0)
			ring.a = 0.6 + 0.3 * sin(t * 16.0)
			draw_arc(nose, r + 7.0, 0.0, TAU, 40, ring, 1.5)
	# charge progress arc around the ship
	if charging and charge < 1.0:
		var ac := col
		ac.a = 0.8
		draw_arc(off, 48.0, -PI / 2.0, -PI / 2.0 + TAU * charge, 48, ac, 2.5)

# G3.2b/G3.6: 3-D visual handed to the proxy each frame. The Sierpinski apex
# is local +Y, so in-plane aim is a rotation about the plane normal (+Z).
# GOTCHA (G3.6): Vector3.FORWARD is (0,0,-1) in Godot, so the old
# Basis(Vector3.FORWARD, ...) rotated about -Z and MIRRORED the aim (mouse
# right -> nose left). Vector3.BACK (+Z) gives right-handed screen-space
# rotations. Verified: facing 0 (mouse right) -> apex +X; facing PI/2 (mouse
# down, canvas +y) -> apex -Y (world down). Roll about the nose axis (+Y)
# fixes (0,1,0), so the nose direction is untouched by spin + bank.
func entity_visual() -> Dictionary:
	var aim := Basis(Vector3.BACK, -facing - PI / 2.0)
	# lateral speed along the facing line -> bank (G3.2 ask: ship banks from speed)
	var lat := Vector2.RIGHT.rotated(facing).dot(vel) / 420.0
	var roll := spin_phase * 0.35 + clampf(lat, -1.0, 1.0) * 0.4
	var basis := aim * Basis(Vector3.UP, roll)
	return {"basis": basis, "col": ship_color(), "scale": 1.0}

func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, col, w)
	draw_line(b, c, col, w)
	draw_line(c, a, col, w)

func _sierpinski(a: Vector2, b: Vector2, c: Vector2, col: Color, depth: int) -> void:
	if depth == 0:
		var cc := col
		cc.a = 0.75
		_tri(a, b, c, cc, 1.4)
	else:
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		_sierpinski(a, ab, ca, col, depth - 1)
		_sierpinski(ab, b, bc, col, depth - 1)
		_sierpinski(ca, bc, c, col, depth - 1)