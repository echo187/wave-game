class_name HaloWarden
extends Node2D

# B14 - TORUS family: the ring warden. A fat faceted torus drifts down the
# arena and its hole is GENUINE empty space: the player can slip through the
# middle unharmed, and shots fly straight through it too. Only the ring band
# hurts and only the ring band takes damage - aim through the hole or orbit
# it. Drops shield (a ring for a ring).

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main (world entities live in the bullet-time SubViewport)

var active := true
var hit_flash := 0.0
var hp := 4
var drop_type := "shield"
var drop_chance := 0.25
var shard_base := 3
var phase := 0.0
var base_y := 0.0

func _ready() -> void:
	position = Vector2(Game.WIDTH + 90.0, randf_range(150.0, Game.HEIGHT - 150.0))
	# B14: 3-D torus proxy - the hole must read at a glance, so this is the
	# biggest ordinary-enemy proxy in the game (>=24px rule, long since past).
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "halo", 96.0)
	base_y = position.y
	phase = randf() * TAU

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	# Slow tumble around two axes so the hole visibly opens and closes -
	# edge-on the ring reads as a wall, face-on as a doorway.
	var t := float(Time.get_ticks_msec()) / 1000.0
	return {"basis": Basis(Vector3.UP, t * 0.45) * Basis(Vector3.RIGHT, 0.8 + sin(t * 0.7) * 0.45),
			"col": Palette.hsv("halo", 0.11, 0.9, 1.0)}

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 6.0))   # BALANCE2: hits-to-kill model

func update(_target: Vector2) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	position.x -= 1.15 * Game.total_mult("enemy_speed") * elite_speed
	phase += 0.03
	position.y = base_y + sin(phase) * 34.0
	if position.x < -110.0:
		active = false

func _draw() -> void:
	# 2-D fallback only (no 3-D proxy): the family silhouette as two arcs.
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var col := Palette.hsv("halo", 0.11, 0.9 * (1.0 - hit_flash), 1.0)
	draw_arc(Vector2.ZERO, Game.HALO_HOLE_R + Game.HALO_TUBE * 0.5, 0, TAU, 48, col, Game.HALO_TUBE)

# P2 swept-collision sphere: the OUTER rim. check_hit() stays the authority
# and punches the hole back out of it, so fast shots still can't tunnel.
func hit_radius() -> float:
	return Game.HALO_HOLE_R + Game.HALO_TUBE

# Authority for both damage paths: bullets and the player only touch the ring
# BAND - through the hole is safe, outside is a miss.
func check_hit(b: Vector2, dmg := 1) -> bool:
	if Game.halo_zone(b.distance_to(position)) == "hit":
		hit_flash = 1.0
		hp -= maxi(1, dmg)   # BALANCE2: was never decremented - unkillable
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return Game.halo_zone(p.distance_to(position)) == "hit"
