class_name Projectile
extends Node2D

var vel := Vector2.ZERO
var life := 50
var type := "normal"
var dmg := 2
var weapon_id := ""
var homing_target := Vector2.ZERO  # set by main each frame for homing_lance
var pierce := false  # R5c: boss-weapon charge bolts fly through everything
var hist: Array = []        # world-space flight history (newest first) for the depth ribbon
var game  # G3.3b: back-ref to main, set at spawn; used to register the 3-D proxy

func update() -> void:
	if type == "homing_lance" and homing_target != Vector2.ZERO:
		var desired := (homing_target - position).normalized() * vel.length()
		vel = vel.lerp(desired, 0.09)
		queue_redraw()   # steered rounds redraw their 2-D trail; straight shots skip it
	elif type == "null_void" and homing_target != Vector2.ZERO:
		# R8: void orbs seek slower and weaker than lances — dodgeable with room
		var nd := (homing_target - position).normalized() * vel.length()
		vel = vel.lerp(nd, 0.055)
		queue_redraw()
	position += vel
	life -= 1
	hist.push_front(position)
	if hist.size() > 9:
		hist.pop_back()

func color() -> Color:
	if type == "twin_fang":
		return Color(0.3, 0.8, 1.0)
	if type == "nova_burst":
		return Color(0.7, 0.3, 1.0)
	if type == "homing_lance":
		return Color(0.2, 0.95, 0.6)
	# R8 boss-weapon volley colours
	if type == "hydra_volley":
		return Color(0.7, 0.95, 0.25)
	if type == "lattice_beam":
		return Color(0.6, 0.78, 1.0)
	if type == "prism_spiral":
		return Color(1.0, 0.35, 0.85)
	if type == "shard_chorus":
		return Color(0.8, 0.7, 1.0)
	if type == "null_void":
		return Color(0.55, 0.3, 0.9)
	if type == "spread":
		return Color(1.0, 0.392, 1.0)
	elif type == "hyper":
		return Color(0.392, 1.0, 0.392)
	elif type == "charge":
		return Color(1.0, 0.85, 0.4)
	elif type == "parry":
		# #8: reflected hostile shot — white-gold so a parry bolt never reads
		# as one of the player's own weapon types
		return Color(1.0, 0.93, 0.6)
	return Color(1.0, 1.0, 0.392)

# G3.3b: 3-D handoff. The head becomes a real spinning octa (px ~ 2x the old
# 2-D head radius); 2-D keeps only the soft motion-trail line under it.
func _ready() -> void:
	if game != null and game.world3d != null:
		game.world3d.register_entity_as(self, "bullet", proxy_px())

func _exit_tree() -> void:
	if game != null and game.world3d != null:
		game.world3d.unregister_entity(self)

# 2026-12-14 thruster fix: altitude (arena px) the hull had when this shot
# was fired. While the ship hops/hovers the 2-D sim never moves, so without
# this the 3-D head would streak out from UNDER the lifted hull. Kept for
# the whole flight - the bolt keeps the altitude it left the ship at.
var lift_px := 0.0

func proxy_px() -> float:
	# P2: 3-D floor camera sits ~10 units away; the old 10-12px values were
	# near-invisible at that distance (chaser reads at 68px ~40 screen px).
	# Verified visually via capture: 24px still read as a dim speck, 44px+
	# reads as a solid energy head. Charge bolts stay the heaviest.
	match type:
		"charge":
			# 2026-12-14 (user: "charge shot graphics a bit bigger"): 52 -> 64,
			# ~23% heavier read at the floor camera without dwarfing the hull.
			return 64.0
		"hyper":
			return 44.0
		"homing_lance":
			return 40.0
		"lattice_beam":
			return 48.0
		"null_void":
			return 40.0
		_:
			return 44.0

func entity_visual() -> Dictionary:
	# fast spin reads as energy; head colour is the weapon-type colour
	var v := {"basis": Basis(Vector3.UP, float(Time.get_ticks_msec()) / 1000.0 * 6.0), "col": color()}
	if lift_px > 0.0:
		# fired from the air: ride the shared "off" contract (arena px, Y-up)
		# so the 3-D rig seats the head at the hull's altitude, not the floor.
		v["off"] = Vector3(0.0, lift_px, 0.0)
	return v

func _draw() -> void:
	# G3.3b: the 3-D octa proxy owns the head; 2-D keeps only the soft trail
	if game != null and game.world3d != null and game.world3d.has_entity(self):
		var tc := color()
		tc.a = 0.30
		draw_line(Vector2.ZERO, -vel.normalized() * (22.0 if type == "hyper" else 13.0), tc, 8.0)
		return
	var col := color()
	var is_hyper := type == "hyper"
	var is_charge := type == "charge"
	var is_lance := type == "homing_lance"
	var trail_len := 22.0 if is_hyper else (46.0 if is_charge else (30.0 if is_lance else 13.0))
	var width := 4.5 if is_hyper else (7.0 if is_charge else (3.4 if is_lance else 2.8))
	if pierce:
		# R5c: charged boss bolts read heavier than their volley twins
		trail_len += 8.0
		width += 2.0
	var back := -vel.normalized() * trail_len
	# wide soft glow (bloom amplifies this)
	var glow := col
	glow.a = 0.45 if is_charge else 0.30
	draw_line(Vector2.ZERO, back, glow, width + 6.0)
	# depth ribbon (G1.4): tapering quad strip through the flight history. Older
	# points shrink toward the arena centre and lift upward, so the trail reads
	# as arcing back through depth instead of lying flat on the screen.
	if hist.size() > 1:
		var npts := hist.size()
		var pts: Array = []
		for i in npts:
			var age := float(i)
			var rel: Vector2 = hist[i] - Game.CENTER
			var s := 1.0 / (1.0 + age * 0.045)
			var lift := -age * age * 0.55
			pts.append(Game.CENTER + rel * s + Vector2(0.0, lift) - position)
		for i in range(npts - 1):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			var d := p1 - p0
			if d.length() < 0.01:
				continue
			var nrm := d.orthogonal().normalized()
			var f0 := 1.0 - float(i) / float(npts - 1)
			var f1 := 1.0 - float(i + 1) / float(npts - 1)
			var w0 := width * f0 * 0.5 + 0.4
			var w1 := width * f1 * 0.5 + 0.3
			var qa := PackedVector2Array([p0 + nrm * w0, p0 - nrm * w0, p1 - nrm * w1, p1 + nrm * w1])
			var c0: Color = col
			c0.a = 0.5 * f0
			var c1: Color = col
			c1.a = 0.5 * f1
			draw_polygon(qa, PackedColorArray([c0, c0, c1, c1]))
	# hot head
	var head_r := 6.0 if is_hyper else (13.0 if is_charge else (5.5 if is_lance else 5.0))
	var head := col.lerp(Color.WHITE, 0.6)
	draw_circle(Vector2.ZERO, head_r, head)
	var halo := col
	halo.a = 0.35
	draw_circle(Vector2.ZERO, head_r * 1.7, halo)
	if is_lance:
		# lance tip: small diamond ahead of the head
		var dir := vel.normalized()
		var tip := dir * 8.0
		var side := dir.rotated(PI / 2.0) * 3.0
		var tip_col := col.lerp(Color.WHITE, 0.7)
		draw_line(tip + side, tip - side, tip_col, 2.0)
		draw_line(dir * 3.0 + side, tip, tip_col, 1.5)
		draw_line(dir * 3.0 - side, tip, tip_col, 1.5)
	if is_charge:
		# rotating energy ring around the head
		var t := float(Time.get_ticks_msec()) * 0.001
		var ring := Color(1.0, 1.0, 1.0)
		ring.a = 0.5
		draw_arc(Vector2.ZERO, head_r + 6.0, t * 8.0, t * 8.0 + TAU * 0.7, 32, ring, 1.5)
