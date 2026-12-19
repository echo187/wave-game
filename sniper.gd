class_name SniperWisp
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B3 archetype 9: the ember lance-wisp. Holds the right edge, paints a red
# sight-line for ~1.5 s, then fires a fast aimed shot. Three shots, then it
# slips away. The charge line is the tell — move before it snaps.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 3
var drop_type := "energy"
var drop_chance := 0.20
var shard_base := 3
var state := "enter"   # enter -> aim -> hold -> exit
var charge := 0        # aim frames remaining
var shots := 3
var hold := 0          # reposition frames between shots
var hold_y := 0.0      # where it drifts to between shots
var target := Vector2.ZERO  # last seen player position (sight-line + aim)
var shots_fired := 0   # test seam

const CHARGE_FRAMES := 90
const HOLD_X := 1180.0

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 3.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(120.0, Game.HEIGHT - 120.0))
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "sniper", 40.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# down-pointing lance, slow menacing roll; charges brighter while aiming
	var b := Basis(Vector3.UP, t * 0.7) * Basis(Vector3.RIGHT, 0.2)
	var c := Color.from_hsv(0.99, 0.9, 1.0)
	if state == "aim":
		c = c.lerp(Color(1.0, 0.2, 0.2), 0.5 + 0.5 * sin(t * 18.0))
	return {"basis": b, "col": c}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(p: Vector2) -> void:
	target = p
	match state:
		"enter":
			position.x = move_toward(position.x, HOLD_X, 2.6 * Game.total_mult("enemy_speed") * elite_speed)
			if position.x <= HOLD_X + 1.0:
				state = "aim"
				charge = CHARGE_FRAMES
		"aim":
			charge -= 1
			if charge <= 0:
				_fire()
		"hold":
			hold -= 1
			position.y = move_toward(position.y, hold_y, 2.2 * Game.total_mult("enemy_speed") * elite_speed)
			if hold <= 0:
				state = "aim"
				charge = CHARGE_FRAMES
		"exit":
			position.x += 3.4 * Game.total_mult("enemy_speed") * elite_speed
			if position.x > Game.WIDTH + 80.0:
				active = false
	position.y = clampf(position.y, 40.0, Game.HEIGHT - 40.0)

func _fire() -> void:
	if game == null:
		state = "exit"
		return
	var dir: Vector2 = (target - position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(-1.0, 0.0)
	game.spawn_enemy_bullet(position, dir * 8.0, 0.0, 300)
	play_sound_local("enemy_shot")
	shots -= 1
	shots_fired += 1
	spawn_sparks_local(position, Color(1.0, 0.4, 0.3), 3)
	if game.tactics != null:
		game.tactics.on_shot(self)   # N7: volley sync - squad-mate charges snap to this beat
	if shots > 0:
		state = "hold"
		hold = 60
		hold_y = randf_range(80.0, Game.HEIGHT - 80.0)
	else:
		state = "exit"

func play_sound_local(s: String) -> void:
	if game != null and game.has_method("play_sound"):
		game.play_sound(s)

func spawn_sparks_local(pos: Vector2, c: Color, n: int) -> void:
	if game != null and game.has_method("spawn_sparks"):
		game.spawn_sparks(pos, c, n)

func _draw() -> void:
	# the sight-line draws even when the 3-D proxy owns the body
	if state == "aim" and game != null and game.world3d != null and game.world3d.has_entity(self):
		var prog := 1.0 - float(charge) / float(CHARGE_FRAMES)
		var dir: Vector2 = (target - position).normalized()
		var lc := Color(1.0, 0.25, 0.25, 0.10 + 0.30 * prog)
		draw_line(Vector2.ZERO, dir * 1600.0, lc, 1.0 + prog)
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("tetra_down")
	Fx3d.chroma(self, Vector2.ZERO, 16.0, t * 0.7, 0.2, 0.99, sat, 1.0, 1.2, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

func hit_radius() -> float:
	return 18.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 20.0
