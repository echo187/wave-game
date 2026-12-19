class_name ShieldBearer
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B15 archetype: the frontal-arc shield-bearer. Cruises onto the player's lane
# behind a 3-hit shield that eats shots inside a +/-70 deg cone facing the
# player. Flank it, or break the shield first, to land real damage.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 4
var drop_type := "shield"
var drop_chance := 0.3
var shard_base := 3
var shield := 3
const SHIELD_MAX := 3
const CONE_COS := 0.34202014  # cos(70 deg): frontal absorb cone half-angle

func setup(lvl: int) -> void:
	shield = SHIELD_MAX
	hp = int(ceil((12.0 + 2.0 * lvl) * 5.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 70.0, randf_range(100.0, Game.HEIGHT - 100.0))
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "bearer", 52.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# shielded: pulsing bright steel-cyan, pulse rate rises with shield left;
	# broken: dull dark steel. The shield state IS the tell.
	var pulse := 0.0
	if shield > 0:
		pulse = 0.5 + 0.5 * sin(t * (3.0 + float(shield) * 2.0))
	var col := Color.from_hsv(0.52, 0.2, 0.5)
	if shield > 0:
		col = Color.from_hsv(0.52, 0.4 + 0.35 * pulse, 0.65 + 0.35 * pulse)
	return {"basis": Basis(Vector3.UP, t * 0.6) * Basis(Vector3.FORWARD, 0.25),
			"col": col,
			"scale": 1.0 + 0.05 * (float(shield) / float(SHIELD_MAX))}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	position.x -= 1.1 * sp
	position.y = move_toward(position.y, target.y, 0.8 * sp)
	if position.x < -80.0:
		active = false

func facing_dir() -> Vector2:
	if game != null and game.player != null:
		var d: Vector2 = game.player.position - position
		if d.length_squared() > 1.0:
			return d.normalized()
	return Vector2.LEFT

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) >= hit_radius():
		return false
	hit_flash = 1.0
	var to_b: Vector2 = b - position
	if to_b.length_squared() > 1.0 and shield > 0:
		if to_b.normalized().dot(facing_dir()) >= CONE_COS:
			shield -= 1   # absorbed by the frontal arc: bullet eaten, no HP loss
			return true
	hp -= 1
	if hp <= 0:
		active = false
	return true

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 24.0

func hit_radius() -> float:
	return 24.0

func _draw() -> void:
	# 3-D proxy owns the visual; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.52 + t * 0.02, 1.0)
	var sat := (0.5 + 0.3 * (float(shield) / float(SHIELD_MAX))) * (1.0 - hit_flash)
	var d := Fx3d.solid_data("ico")
	Fx3d.chroma(self, Vector2.ZERO, 24.0, t * 0.6, 0.25, hue, sat, 1.0, 1.4, 0.2, 0.9, d["verts"], d["faces"], d["edges"])
