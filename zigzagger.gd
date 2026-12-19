class_name ZigZagger
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B15 archetype: the wall-bouncer. Hard angular V-trajectory between the arena
# walls (the dart rides a smooth sine, the skitter dodges - this one just
# ricochets). Fast and fragile: punish its predictability.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 2
var drop_type := "xp"
var drop_chance := 0.35
var shard_base := 2
var y_dir := 1.0
var phase := 0.0
const WALL_TOP := 50.0
const WALL_BOT_MARGIN := 50.0
const H_SPEED := 3.2
const V_SPEED := 2.3

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 1.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 50.0, randf_range(WALL_TOP + 40.0, Game.HEIGHT - WALL_BOT_MARGIN - 40.0))
	y_dir = 1.0 if randf() < 0.5 else -1.0
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "zigzagger", 36.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# chartreuse, banked hard into the bounce direction
	var bank := y_dir * 0.6
	return {"basis": Basis(Vector3.UP, t * 2.2) * Basis(Vector3.RIGHT, bank),
			"col": Color.from_hsv(0.25, 0.9, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	position.x -= H_SPEED * sp
	phase += 0.3
	position.y += V_SPEED * sp * y_dir
	var floor_y: float = Game.HEIGHT - WALL_BOT_MARGIN
	if position.y <= WALL_TOP:
		position.y = WALL_TOP
		y_dir = 1.0
	elif position.y >= floor_y:
		position.y = floor_y
		y_dir = -1.0
	if position.x < -60.0:
		active = false

func hit_radius() -> float:
	return 16.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 18.0

func _draw() -> void:
	# 3-D proxy owns the visual; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.25 + t * 0.02, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("octa")
	Fx3d.chroma(self, Vector2.ZERO, 15.0, t * 2.2, y_dir * 0.6, hue, sat, 1.0, 1.3, 0.2, 0.9, d["verts"], d["faces"], d["edges"])
