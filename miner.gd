class_name MineMiner
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B15 archetype: the rust mine-layer. Cruises in, holds station forward and
# seeds Merkaba mines behind it (cap 3 live), then peels off screen-left.
# Kill it early or fight through the field it lays.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 3
var drop_type := "shield"
var drop_chance := 0.3
var shard_base := 3
var state := "enter"   # enter -> work -> exit
var ttl := 0           # frames left on station
var drop_cd := 0       # frames until the next mine
var mines_laid := 0
const MAX_MINES := 3
const WORK_FRAMES := 420   # ~7 s on station
const DROP_EVERY := 150    # one mine every 2.5 s
const HOLD_X_RATIO := 0.68 # station-keeping line, fraction of arena width

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 3.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(90.0, Game.HEIGHT - 90.0))
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "miner", 44.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# slow surveying tumble with a seeding-yaw wobble — reads as working, not flying
	return {"basis": Basis(Vector3.UP, t * 1.4) * Basis(Vector3.RIGHT, sin(t * 2.0) * 0.3),
			"col": Color.from_hsv(0.055, 0.95, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	match state:
		"enter":
			position.x -= 3.0 * sp
			position.y = move_toward(position.y, target.y, 1.2 * sp)
			if position.x <= Game.WIDTH * HOLD_X_RATIO:
				state = "work"
				ttl = WORK_FRAMES
				drop_cd = 40   # first mine shortly after settling
		"work":
			ttl -= 1
			# hover with a slow survey sweep across the player's lane
			position.y = move_toward(position.y, target.y + sin(ttl * 0.05) * 30.0, 0.7 * sp)
			drop_cd -= 1
			if drop_cd <= 0 and mines_laid < MAX_MINES:
				drop_cd = DROP_EVERY
				mines_laid += 1
				if game != null:
					var m = load("res://merkaba_mine.gd").new()
					m.game = game
					m.configure(0, game.player.level)
					game.add_world(m)
					# AFTER add_world: MerkabaMine._ready resets position to the right edge
					m.position = position + Vector2(-40.0, 26.0)
					game.enemies.append(m)
					game.spawn_sparks(m.position, Color(1.0, 0.6, 0.2), 3)
			if ttl <= 0:
				state = "exit"
		"exit":
			position.x -= 4.2 * sp
			if position.x < -60.0:
				active = false
	if position.x < -80.0:
		active = false

func _draw() -> void:
	# 3-D proxy owns the visual; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.055 + t * 0.02, 1.0)
	var sat := 0.95 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("hexa")
	Fx3d.chroma(self, Vector2.ZERO, 18.0, t * 1.4, 0.3, hue, sat, 1.0, 1.3, 0.2, 0.9, d["verts"], d["faces"], d["edges"])

func hit_radius() -> float:
	return 20.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 22.0
