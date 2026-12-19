class_name Decoy
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B3 archetype 10c: the false-light moth. Looks like a fat essence drop and
# trails fake shards that shimmer and pop for nothing when collected. Shoot it
# before your magnet economy learns to trust it.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 2
var drop_type := "xp"
var drop_chance := 0.08
var shard_base := 2
var phase := 0.0
var base_y := 0.0
var emit_cd := 60      # frames until the next lure
var lures := []        # live fake shards this decoy is responsible for

func setup(lvl: int) -> void:
	hp = 2 + (lvl - 1) / 4

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(100.0, Game.HEIGHT - 100.0))
	base_y = position.y
	# registers as a shard so the 3-D layer draws the same bipyramid the lures use
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "shard", 44.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# pale shimmer — deliberately close to essence cyan, slightly too warm
	var flick := 0.5 + 0.5 * sin(t * 6.0)
	return {"basis": Basis(Vector3.UP, t * 2.2),
			"col": Color(0.55, 0.95, 1.0).lerp(Color(0.9, 1.0, 0.8), flick * 0.35)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update() -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	position.x -= 1.4 * sp
	phase += 0.04
	position.y = clampf(base_y + sin(phase) * 26.0, 30.0, Game.HEIGHT - 30.0)
	# retire lures that expired or were collected
	lures = lures.filter(func(s): return is_instance_valid(s) and s.active)
	emit_cd -= 1
	if emit_cd <= 0 and lures.size() < 3 and game != null:
		emit_cd = 90
		var s = load("res://essence_shard.gd").new()
		s.game = game
		s.fake = true
		s.value = 3          # tempting, but worthless
		s.life = 360.0
		s.max_life = 360.0
		s.position = position + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		s.vel = Vector2.from_angle(randf() * TAU) * 0.8
		game.add_world(s)
		game.shards.append(s)
		lures.append(s)
	if position.x < -80.0:
		active = false

func _draw() -> void:
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var d := Fx3d.solid_data("octa")
	Fx3d.chroma(self, Vector2.ZERO, 15.0, t * 2.2, 0.0, 0.5, 0.4 * (1.0 - hit_flash), 1.0, 1.2, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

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
