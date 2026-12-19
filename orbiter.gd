class_name Orbiter
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# B3 archetype 8: the violet ring-drone. Flies in, locks onto the player's
# live position and orbits, spiralling inward. Short orbit window, then it
# peels off screen-left. Threads between shots — kill it while it circles.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 2
var drop_type := "speed"
var drop_chance := 0.25
var shard_base := 2
var ang := 0.0        # orbit angle around the locked centre
var radius := 170.0   # current orbit radius (spirals inward)
var state := "enter"  # enter -> orbit -> exit
var ttl := 0          # orbit window remaining
var centre := Vector2.ZERO  # last seen player position (re-locked every frame)

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 2.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(80.0, Game.HEIGHT - 80.0))
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "orbiter", 40.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# fast tumble + slow revolution — reads as a drill bit circling its prey
	return {"basis": Basis(Vector3.UP, t * 3.1) * Basis(Vector3.FORWARD, t * 1.2),
			"col": Color.from_hsv(0.87, 0.85, 1.0)}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	centre = target
	match state:
		"enter":
			position.x -= 2.6 * sp
			position.y = move_toward(position.y, target.y, 1.6 * sp)
			if position.distance_to(target) < 260.0:
				state = "orbit"
				# start the spiral from wherever we are, clamped to a sane band
				radius = clampf(position.distance_to(target), 80.0, 170.0)
				ang = position.angle_to_point(target)
				ttl = 420
		"orbit":
			ttl -= 1
			ang += 0.045 * sp
			radius = maxf(radius - 0.35 * sp, 60.0)
			var want := centre + Vector2(cos(ang), sin(ang)) * radius
			position = position.lerp(want, 0.18)
			position.y = clampf(position.y, 24.0, Game.HEIGHT - 24.0)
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
	var hue := fposmod(0.87 + t * 0.05, 1.0)
	var sat := 0.85 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("octa")
	Fx3d.chroma(self, Vector2.ZERO, 16.0, t * 3.1, 1.2, hue, sat, 1.0, 1.2, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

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
