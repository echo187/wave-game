class_name Projectile
extends Node2D

var vel := Vector2.ZERO
var life := 50
var type := "normal"
var dmg := 2
var weapon_id := ""
var homing_target := Vector2.ZERO  # set by main each frame for homing_lance

func update() -> void:
	if type == "homing_lance" and homing_target != Vector2.ZERO:
		var desired := (homing_target - position).normalized() * vel.length()
		vel = vel.lerp(desired, 0.09)
	position += vel
	life -= 1

func color() -> Color:
	if type == "twin_fang":
		return Color(0.3, 0.8, 1.0)
	if type == "nova_burst":
		return Color(0.7, 0.3, 1.0)
	if type == "homing_lance":
		return Color(0.2, 0.95, 0.6)
	if type == "spread":
		return Color(1.0, 0.392, 1.0)
	elif type == "hyper":
		return Color(0.392, 1.0, 0.392)
	elif type == "charge":
		return Color(1.0, 0.85, 0.4)
	return Color(1.0, 1.0, 0.392)

func _draw() -> void:
	var col := color()
	var is_hyper := type == "hyper"
	var is_charge := type == "charge"
	var is_lance := type == "homing_lance"
	var trail_len := 22.0 if is_hyper else (46.0 if is_charge else (30.0 if is_lance else 13.0))
	var width := 4.5 if is_hyper else (7.0 if is_charge else (3.4 if is_lance else 2.8))
	var back := -vel.normalized() * trail_len
	# wide soft glow (bloom amplifies this)
	var glow := col
	glow.a = 0.45 if is_charge else 0.30
	draw_line(Vector2.ZERO, back, glow, width + 6.0)
	# mid trail
	var mid := col
	mid.a = 0.75
	draw_line(Vector2.ZERO, back, mid, width + 2.0)
	# bright core line
	draw_line(Vector2.ZERO, back, col, width)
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
