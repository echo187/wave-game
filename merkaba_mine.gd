class_name MerkabaMine
extends Node2D

var elite_kind := ""   # B6: "" | "armored" | "champion" (set by main)
var elite_speed := 1.0 # B6: champion multiplier applied to enemy_speed

var game  # back-ref to main (set at spawn; parent is the bullet-time SubViewport)

var active := true
var angle := 0.0
var generation := 0
var hit_flash := 0.0
var hp := 2
var power := 1.0
# signature drop: tanky enemy -> shield
var drop_type := "shield"
var drop_chance := 0.40
var shard_base := 3  # R4 trim (-25%): essence economy rebalance
const PULSE_R := 220.0   # P3: proximity-pulse radius (arena px)

func _ready() -> void:
	position = Vector2(Game.WIDTH + 60.0, randf_range(90.0, Game.HEIGHT - 90.0))
	# G3.3: 3-D merkaba proxy; gen-1 shards shrink via entity_visual scale
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "mine", 68.0)

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

func entity_visual() -> Dictionary:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var hueA := fposmod(0.99 + t * 0.05, 1.0)
	if generation == 1:
		hueA = fposmod(0.05 + t * 0.05, 1.0)
	var spin := t * 0.4 + angle * 0.01
	var scl := 18.0 / 34.0 if generation == 1 else 1.0
	var col := Color.from_hsv(hueA, 0.9, 1.0)
	# P3: proximity pulse — inside PULSE_R of the player the mine throbs
	# faster and hotter (scale + warm colour). The throb has a 0.35 floor so
	# the warning reads even at the pulse's trough. Visual only; the blast
	# logic (check_col) is untouched.
	if game != null and game.get("player") != null:
		var d: float = position.distance_to(game.player.position)
		if d < PULSE_R:
			var near := 1.0 - d / PULSE_R
			var rate := 4.0 + near * 14.0
			var throb := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * rate))
			scl *= 1.0 + near * 0.24 * throb
			col = col.lerp(Color(1.0, 0.85, 0.5), near * throb * 0.6)
	return {"basis": Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, -0.5),
			"col": col,
			"scale": scl}

func configure(gen: int, lvl: int) -> void:
	generation = gen
	hp = 2 if gen == 0 else 1
	power = (1.0 + (lvl - 1) * 0.10) * (1.6 if gen == 1 else 1.0)

func _process(_delta: float) -> void:
	hit_flash = maxf(hit_flash - 0.18, 0.0)
	queue_redraw()

func update(target: Vector2) -> void:
	var sp := 2.2 if generation == 1 else 1.2
	position.x -= sp * power * Game.total_mult("enemy_speed") * elite_speed
	position.y += clampf((target.y - position.y) * 0.02, -1.6, 1.6) * power
	angle += 3.0
	if position.x < -60.0:
		active = false

func _draw() -> void:
	# G3.3: the 3-D proxy owns the visual now; 2-D chroma only as fallback
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		return
	var t := float(Time.get_ticks_msec()) / 1000.0
	var r := 34.0 if generation == 0 else 18.0
	# warm danger palette: gen 0 = crimson/ember, gen 1 = hot orange/red
	var hueA := fposmod(0.99 + t * 0.05, 1.0)
	if generation == 1:
		hueA = fposmod(0.05 + t * 0.05, 1.0)
	var hueB := fposmod(hueA + 0.5, 1.0)
	var sat := 0.9 * (1.0 - hit_flash)
	var spin := t * 0.4 + angle * 0.01
	var du := Fx3d.solid_data("tetra")
	var dd := Fx3d.solid_data("tetra_down")
	Fx3d.chroma(self, Vector2.ZERO, r, spin, -0.5, hueA, sat, 1.0, 1.3, 0.12, 0.8, du["verts"], du["faces"], du["edges"])
	Fx3d.chroma(self, Vector2.ZERO, r, spin, -0.5, hueB, sat, 1.0, 1.3, 0.12, 0.8, dd["verts"], dd["faces"], dd["edges"])

# P2: swept collision - main sphere-tests the bullet's swept flight path
# against this radius so fast shots cannot tunnel through small hitboxes.
# check_hit() stays the point authority for damage.
func hit_radius() -> float:
	return 30.0 if generation == 0 else 15.0

func check_hit(b: Vector2, dmg := 1) -> bool:
	var r := hit_radius()
	if b.distance_to(position) < r:
		hit_flash = 1.0
		hp -= maxi(1, dmg)
		if hp <= 0:
			active = false
		return true
	return false

func check_col(p: Vector2) -> bool:
	var r := hit_radius()
	return p.distance_to(position) < r