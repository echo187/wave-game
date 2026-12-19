extends Node3D
# Hangar diorama (slice C, 2026-12-19): the equipped hull on a pedestal,
# parked in its own SubViewport behind the HUD while the hangar is open from
# the title (main.gd toggles visibility + rebuilds on hull changes).
#
# The hull geometry is NOT duplicated here: world3d._ship_mesh() builds it via
# a tree-less world3d instance, so the showcase can never drift from the hull
# the run actually flies (junk ids fall back to LATTICE inside _ship_mesh).

var _w3: Node3D = null          # tree-less world3d, mesh-builder only
var _ship_root: Node3D
var _ship: MeshInstance3D
var _t := 0.0
var last_hull := ""

func _ready() -> void:
	setup()

# Explicit so headless tests can build the rig without a live tree (a
# SceneTree -s script's root.add_child does not enter the tree until the
# first frame, which would defer _ready past the checks).
func setup() -> void:
	# Environment: same dark-space + glow convention as world3d / asset_showcase
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.008, 0.024)
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.22
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.13, 0.22)
	we.environment = env
	add_child(we)
	# Lights: key + cool fill, same convention as asset_showcase
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	key.light_energy = 1.1
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 140.0, 0.0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.5, 0.7, 1.0)
	add_child(fill)
	# Pedestal: dark drum with a thin emissive ring the hull hovers over
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.05
	pm.bottom_radius = 1.15
	pm.height = 0.3
	ped.mesh = pm
	ped.position = Vector3(0.0, -0.15, 0.0)
	ped.material_override = _mat(Color(0.08, 0.09, 0.12), 0.6, 0.5, Color.BLACK)
	add_child(ped)
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 1.3
	rm.bottom_radius = 1.3
	rm.height = 0.04
	ring.mesh = rm
	ring.position = Vector3(0.0, 0.02, 0.0)
	ring.material_override = _mat(Color(0.05, 0.1, 0.14), 0.0, 0.6, Color(0.06, 0.35, 0.5))
	add_child(ring)
	# Hull hover point: slow yaw spin + gentle bob in _process
	_ship_root = Node3D.new()
	_ship_root.position = Vector3(0.0, 1.15, 0.0)
	add_child(_ship_root)
	# Camera: three-quarter view of the pedestal
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 4.4)
	cam.look_at_from_position(cam.position, Vector3(0.0, 0.95, 0.0), Vector3.UP)
	add_child(cam)

func _process(delta: float) -> void:
	_t += delta
	if _ship_root == null:
		return
	_ship_root.rotation.y += delta * 0.45
	_ship_root.position.y = 1.15 + sin(_t * 1.6) * 0.06

# Swap the showcased hull. Junk ids are handled by world3d._ship_mesh's own
# fallback, so the showcase can never come up empty.
func rebuild(hull: String) -> void:
	last_hull = hull
	if _ship != null:
		_ship.queue_free()
		_ship = null
	if _ship_root == null:
		return
	var mesh := _build_mesh(hull)
	if mesh == null:
		return
	_ship = MeshInstance3D.new()
	_ship.mesh = mesh
	_ship.material_override = _mat(Color(0.62, 0.82, 1.0), 0.35, 0.35, Color(0.12, 0.45, 0.75))
	_ship_root.add_child(_ship)

func _build_mesh(hull: String) -> ArrayMesh:
	# world3d carries the real faceted-mesh pipeline; a tree-less instance is
	# enough because _ship_mesh/_faceted_mesh touch no node state.
	if _w3 == null:
		_w3 = load("res://world3d.gd").new()
	return (_w3 as Node3D).call("_ship_mesh", hull)

func _mat(albedo: Color, metallic: float, rough: float, emission: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = rough
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	return m
