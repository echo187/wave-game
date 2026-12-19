class_name PrismStriker
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

# G4.1 strafe-burst archetype: the cyan down-tetra flies in, holds station at
# the right edge, strafes vertically and fires 3-round aimed bursts. Pressure
# without contact — the player must chase it down or eat the volley.
var game  # back-ref to main (world entities live in the bullet-time SubViewport)
var active := true
var hit_flash := 0.0
var hp := 4
var drop_type := "energy"
var drop_chance := 0.22
var shard_base := 3  # R4 trim (-25%): essence economy rebalance
var phase := 0.0
var base_y := 0.0
var hold_x := 1110.0
var state := "enter"      # enter -> hold -> exit
var hold_timer := 0.0
var burst := 0            # shots left in the current burst
var burst_cd := 0.0
var shots_fired := 0      # test seam: aimed shots fired so far
var spawn_x := 0.0        # P3: dive-arc reference (entry x), set in _ready

func setup(lvl: int) -> void:
	hp = int(ceil((12.0 + 2.0 * lvl) * 4.0))   # BALANCE2: hits-to-kill model

func _ready() -> void:
	position = Vector2(Game.WIDTH + 70.0, randf_range(100.0, Game.HEIGHT - 100.0))
	base_y = position.y
	hold_x = Game.WIDTH - 170.0
	spawn_x = position.x
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "striker", 44.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	# P3: dive arc — while entering, the proxy swoops from high altitude down
	# to floor level at the hold spot, nose-down pitch easing out as it lands.
	# Purely visual: the 2-D sim path is the same straight line it always was.
	var lift := 0.0
	var pitch := -0.4
	if state == "enter":
		var span := maxf(spawn_x - hold_x, 1.0)
		var p := clampf((spawn_x - position.x) / span, 0.0, 1.0)
		var eased := p * p * (3.0 - 2.0 * p)   # smoothstep
		lift = (1.0 - eased) * 0.30
		pitch = -0.4 - 0.55 * (1.0 - p)
	return {"basis": Basis(Vector3.UP, t * 0.5) * Basis(Vector3.RIGHT, pitch),
			"col": Color.from_hsv(0.55, 0.85, 1.0),
			"lift": lift}

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	var sp := Game.total_mult("enemy_speed") * elite_speed
	match state:
		"enter":
			position.x -= 3.4 * sp
			phase += 0.03
			position.y = base_y + sin(phase) * 30.0
			if position.x <= hold_x:
				state = "hold"
				hold_timer = 330.0
				burst = 0
				burst_cd = 40.0
		"hold":
			phase += 0.05
			position.x = hold_x
			position.y = clampf(base_y + sin(phase) * 90.0, 40.0, Game.HEIGHT - 40.0)
			hold_timer -= 1.0
			if burst > 0:
				burst_cd -= 1.0
				if burst_cd <= 0.0:
					_fire(target)
					burst -= 1
					burst_cd = 10.0
			else:
				burst_cd -= 1.0
				if burst_cd <= 0.0:
					burst = 3
					burst_cd = 0.0
			if hold_timer <= 0.0:
				state = "exit"
		"exit":
			position.x -= 4.4 * sp
			if position.x < -80.0:
				active = false

func _fire(target: Vector2) -> void:
	var g = game
	if g and g.has_method("spawn_enemy_bullet"):
		var dir := (target - position).normalized()
		g.spawn_enemy_bullet(position, dir * 5.6 * Game.total_mult("bullet_speed"))
		g.play_sound("enemy_shot")
		shots_fired += 1

func _draw() -> void:
	# 3-D proxy owns the visual; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hue := fposmod(0.55 + t * 0.03, 1.0)
	var sat := 0.85 * (1.0 - hit_flash)
	var d := Fx3d.solid_data("tetra_down")
	Fx3d.chroma(self, Vector2.ZERO, 22.0, -t * 0.5, 0.4, hue, sat, 1.0, 1.3, 0.15, 0.85, d["verts"], d["faces"], d["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 26.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	if b.distance_to(position) < hit_radius():
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	return p.distance_to(position) < 28.0
