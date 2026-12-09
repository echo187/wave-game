extends Node2D

# Constants (Export makes them editable in the editor!)
@export var rotation_speed: float = 0.5
@export var major_radius: float = 580.0
@export var minor_radius: float = 280.0

var time: float = 0.0

# This replaces your "while running" loop
func _process(delta):
	time += delta * 0.5 # Time moves forward
	queue_redraw() # Tells Godot "Please run the _draw() function this frame"

# This replaces your "SacredTorus.draw()" function
func _draw():
	var center = get_viewport_rect().size / 2
	var cam_angle = time * 20.0
	var rot_z = deg_to_rad(cam_angle * 0.5)
	var flow_offset = time * 0.5
	
	# We can use your exact math logic here!
	# (Simplified for the demo)
	var num_strands = 8
	
	for i in range(num_strands):
		var start_theta = (PI * 2 * i) / num_strands
		draw_strand(center, start_theta, 1, rot_z, flow_offset, Color(0, 1, 1)) # Cyan
		draw_strand(center, start_theta + 0.1, -1, rot_z, flow_offset, Color(1, 0, 1)) # Magenta

func draw_strand(center, start_theta, direction, rot_z, flow_offset, color):
	var prev_pos = Vector2.ZERO
	var points = 50
	
	for i in range(points + 1):
		var t = float(i) / points
		var theta = start_theta + (t * PI * 2) + rot_z
		var phi = (t * PI * 2 * 5 * direction) + flow_offset
		
		# Your 3D Math logic ported to GDScript
		var x = (major_radius + minor_radius * cos(phi)) * cos(theta)
		var y = (major_radius + minor_radius * cos(phi)) * sin(theta)
		var z = minor_radius * sin(phi)
		
		# Simple 3D Tilt
		var tilt = 0.4
		var y_tilt = y * cos(tilt) - z * sin(tilt)
		var z_tilt = y * sin(tilt) + z * cos(tilt)
		
		# Project to 2D
		var fov = 800
		var depth = z_tilt + fov
		if depth < 10: continue
		
		var scale_proj = fov / depth
		var screen_pos = center + Vector2(x, y_tilt) * scale_proj
		
		if i > 0:
			# Godot's draw line function
			draw_line(prev_pos, screen_pos, color, 2.0)
			
		prev_pos = screen_pos
