@tool
extends Node3D
# G4 viewport asset showcase: opens in the EDITOR, not the game. Builds the
# real procedural assets (same Fx3d.solid_data + faceted pipeline world3d uses)
# in a row so the Unsloth Preview viewport mirror shows actual game geometry.
# Double-click asset_showcase.tscn in the FileSystem dock; orbit as usual.

const SOLIDS := ["tetra", "tetra_down", "octa", "ico", "dodeca", "hexa"]
const HUES := [0.0, 0.08, 0.55, 0.3, 0.75, 0.15]
const SPACING := 1.4
var _t := 0.0
var _spinners: Array = []

func _ready() -> void:
	# Environment: same look as world3d (dark space + glow)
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
	# Lights: key + fill, same convention as world3d
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	key.light_color = Color(1.0, 0.95, 0.85)
	key.light_energy = 1.2
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30.0, 145.0, 0.0)
	fill.light_color = Color(0.55, 0.65, 1.0)
	fill.light_energy = 0.4
	add_child(fill)

	# Row of solid assets
	var fx3d := load("res://fx3d.gd")
	var n := SOLIDS.size() + 2   # + merkaba + ship-sierp
	var x0 := -float(n - 1) * SPACING * 0.5
	for i in SOLIDS.size():
		var solid: String = SOLIDS[i]
		var d: Dictionary = fx3d.solid_data(solid)
		var mi := MeshInstance3D.new()
		mi.name = "Solid_" + solid
		mi.mesh = _faceted(d["verts"], d["faces"])
		mi.material_override = _mat(Color.from_hsv(HUES[i], 0.75, 0.95))
		mi.position = Vector3(x0 + i * SPACING, 0.0, 0.0)
		add_child(mi)
		_spinners.append(mi)
		_label(str(solid), mi.position)
	# Merkaba: interpenetrating tetra up+down (mine / powerup asset)
	var mv: Array = []
	var mf: Array = []
	for sname in ["tetra", "tetra_down"]:
		var dd: Dictionary = fx3d.solid_data(sname)
		var base := mv.size()
		for v in dd["verts"]:
			mv.append(Vector3(v.x, v.y, v.z))
		for f in dd["faces"]:
			mf.append({"idx": [base + int(f["idx"][0]), base + int(f["idx"][1]), base + int(f["idx"][2])]})
	var mk := MeshInstance3D.new()
	mk.name = "Solid_merkaba"
	mk.mesh = _faceted(mv, mf)
	mk.material_override = _mat(Color.from_hsv(0.85, 0.8, 1.0))
	mk.position = Vector3(x0 + SOLIDS.size() * SPACING, 0.0, 0.0)
	add_child(mk)
	_spinners.append(mk)
	_label("merkaba", mk.position)
	# Ship asset: Sierpinski tetrahedron (player hull)
	var sv: Array = []
	var sf: Array = []
	for tet in fx3d.sierp_tets(2):
		var base := sv.size()
		for v in tet:
			sv.append(Vector3(v.x, v.y, v.z))
		for f in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
			sf.append({"idx": [base + f[0], base + f[1], base + f[2]]})
	var sh := MeshInstance3D.new()
	sh.name = "Solid_ship_sierp"
	sh.mesh = _faceted(sv, sf)
	sh.material_override = _mat(Color.from_hsv(0.5, 0.6, 1.0))
	sh.position = Vector3(x0 + (SOLIDS.size() + 1) * SPACING, 0.0, 0.0)
	add_child(sh)
	_spinners.append(sh)
	_label("ship (sierp)", sh.position)
	# G4a particle billboards: disc + ring quads, additive like the game pools
	var disc := MeshInstance3D.new()
	disc.name = "Particle_disc"
	disc.mesh = _quad()
	disc.material_override = _additive(_disc_tex())
	disc.position = Vector3(-1.0, -1.6, 0.0)
	add_child(disc)
	_label("particle disc", disc.position)
	var ring := MeshInstance3D.new()
	ring.name = "Particle_ring"
	ring.mesh = _quad()
	ring.material_override = _additive(_ring_tex())
	ring.position = Vector3(1.0, -1.6, 0.0)
	add_child(ring)
	_label("particle ring", ring.position)
	# Editor camera to frame the row
	var cam := Camera3D.new()
	cam.name = "ShowcaseCam"
	cam.position = Vector3(0.0, 0.6, 6.5)
	cam.fov = 60.0
	add_child(cam)

func _process(delta: float) -> void:
	# slow turntable so the mirror shows the faceting catching light
	_t += delta
	for m in _spinners:
		if is_instance_valid(m):
			m.rotation.y = _t * 0.6

# --- mesh/material builders (same faceted convention as world3d.gd) ---------

func _faceted(verts: Array, faces: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	for f in faces:
		var idx: Array = f["idx"]
		var a: Vector3 = verts[idx[0]]
		var b: Vector3 = verts[idx[1]]
		var c: Vector3 = verts[idx[2]]
		var nrm := (b - a).cross(c - a).normalized()
		for v in [a, b, c]:
			vs.append(v)
			ns.append(nrm)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission = col * 0.25
	m.emission_energy_multiplier = 0.5
	m.metallic = 0.1
	m.roughness = 0.35
	return m

func _additive(tex: ImageTexture) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _quad() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var verts := PackedVector3Array([
		Vector3(-0.3, -0.3, 0), Vector3(0.3, -0.3, 0),
		Vector3(0.3, 0.3, 0), Vector3(-0.3, 0.3, 0)])
	var uvs := PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _disc_tex() -> ImageTexture:
	var W := 64
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	for y in W:
		var dy := float(y) / float(W - 1) - 0.5
		for x in W:
			var dx := float(x) / float(W - 1) - 0.5
			var d := sqrt(dx * dx + dy * dy) * 2.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(0.4, 0.9, 1.0, a))
	return ImageTexture.create_from_image(img)

func _ring_tex() -> ImageTexture:
	var W := 128
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	for y in W:
		var dy := float(y) / float(W - 1) - 0.5
		for x in W:
			var dx := float(x) / float(W - 1) - 0.5
			var d := sqrt(dx * dx + dy * dy) * 2.0
			var a := clampf(1.0 - abs(d - 0.7) * 5.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.9, 0.5, 1.0, a * a))
	return ImageTexture.create_from_image(img)

func _label(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = at + Vector3(0.0, -0.85, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 28
	l.no_depth_test = false
	add_child(l)
