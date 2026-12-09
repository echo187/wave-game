extends Node3D
# G2.1 slice 1: the backdrop becomes a real 3-D scene. main.gd renders this into
# a SubViewport on a TextureRect behind the 2-D world: a slowly drifting camera
# flying through a true 3-D star cloud (real parallax + depth falloff), with the
# NASA nebula photos re-lit as alpha billboards at real distances. The flat 2-D
# backdrop node is retired while this runs.

const STAR_N := 160            # per palette cluster
const STAR_PAL := [
	Color(0.82, 0.88, 1.00),
	Color(0.45, 0.80, 1.00),
	Color(1.00, 0.62, 0.92),
	Color(1.00, 0.88, 0.52),
	Color(1.00, 1.00, 1.00),
]
const NEB_A := [0.34, 0.22]    # far / near billboard base alphas

var cam: Camera3D
var we: WorldEnvironment
var nebs: Array = []           # [far MeshInstance3D, near MeshInstance3D]
var neb_tex: Array = []
var region_idx := -1
var pending := -1
var xfade := 0.0   # ramps 0→1 once a region is applied (also hides the
                   # pre-region grey tint; see the region_idx guard in _process)
var t := 0.0
var vel := Vector2.ZERO      # ship velocity (main sets each frame)
var focus := 0.0             # 0..1 boss-approach dim/pull-in (eased)
var warp := 0.0              # 0..1 chrono/boost streak intensity (eased)
var sway := Vector2.ZERO     # eased parallax lean
var pulse := 0.0             # wave-transition pulse (decays)
var _focus_t := 0.0          # eased targets, set by set_mood()
var _warp_t := 0.0

func _ready() -> void:
	we = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.008, 0.024)
	# G3.1: gameplay proxies live in THIS viewport, so glow must be on here too
	# or their emissive meshes won't bloom (the 2-D world env is a separate env)
	env.glow_enabled = true
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.position = Vector3(0.0, 0.0, 10.0)
	add_child(cam)
	for r in Background.REGIONS:
		neb_tex.append(load(r["tex"]))
	_build_stars()
	_build_nebs()

func _build_stars() -> void:
	for ci in STAR_PAL.size():
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = STAR_PAL[ci]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = STAR_N
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		mm.mesh = qm
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		add_child(mmi)
		var xf := Transform3D()
		for i in STAR_N:
			var zz := randf_range(-240.0, -24.0)
			var s := randf_range(0.22, 0.7) * (-zz / 90.0)
			xf.origin = Vector3(randf_range(-160.0, 160.0), randf_range(-100.0, 100.0), zz)
			xf.basis = Basis(Vector3(0.0, 0.0, 1.0), randf() * TAU).scaled(Vector3(s, s, s))
			mm.set_instance_transform(i, xf)

func _bake(tex: Texture2D) -> ImageTexture:
	# Bake the nebula photo over a dark space gradient into one OPAQUE image.
	# The 2D photo alpha is soft (radial falloff); as a live 3D-alpha billboard it
	# composites over the bright env colour and blows out to a white veil. Baking
	# here means alpha=1 everywhere: no transparency sort, no washout, and the
	# photo reads as nebula clouds at true depth.
	var W := 512
	var H := 512
	var src := tex.get_image()
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	if src == null:
		return ImageTexture.create_from_image(img)
	for y in H:
		var ty := float(y) / float(H - 1)
		# radial falloff to pure black: the quad edges vanish into the dark space
		# colour instead of showing a hard seam (the old square-quad tell)
		var sky := Color(0.010, 0.012, 0.028).lerp(Color(0.026, 0.030, 0.058), ty)
		for x in W:
			var dx := float(x) / float(W - 1) - 0.5
			var dy := float(y) / float(H - 1) - 0.5
			# feather alpha to 0 at the quad border so the billboard blends to
			# nothing instead of showing a hard (dark-cornered) square edge
			var fall := clampf(1.0 - (dx * dx + dy * dy) * 2.6, 0.0, 1.0)
			fall = fall * fall
			var px := src.get_pixel(clampi(int(float(x) / float(W) * src.get_width()), 0, src.get_width() - 1),
					clampi(int((1.0 - float(y) / float(H - 1)) * src.get_height()), 0, src.get_height() - 1))
			var v := sky.lerp(Color(px.r, px.g, px.b), clampf(px.a * 0.92, 0.0, 1.0))
			img.set_pixel(x, y, Color(v.r, v.g, v.b, fall))
	return ImageTexture.create_from_image(img)

func _build_nebs() -> void:
	for k in 2:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(360.0, 360.0) if k == 0 else Vector2(180.0, 180.0)
		mi.mesh = qm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# real alpha blend: the feathered nebula composites over the star field
		# instead of punching an opaque (dark-cornered) rectangle through it
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.62, 0.62, 0.66, 0.0)  # alpha 0 until _apply
		mi.material_override = mat
		mi.position = Vector3(0.0 if k == 0 else -46.0, 0.0 if k == 0 else 26.0, -240.0 if k == 0 else -120.0)
		add_child(mi)
		nebs.append(mi)
	# soft dark disc behind the far nebula: reads as depth without a hard quad edge
	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc_mat.albedo_color = Color(0.0, 0.0, 0.004, 0.55)
	disc_mat.albedo_texture = _soft_disc_tex()
	var disc := MeshInstance3D.new()
	var dqm := QuadMesh.new()
	dqm.size = Vector2(430.0, 430.0)
	disc.mesh = dqm
	disc.material_override = disc_mat
	disc.position = Vector3(0.0, 0.0, -244.0)
	add_child(disc)

func _soft_disc_tex() -> ImageTexture:
	# radial alpha: 1 at centre -> 0 at the border, so the disc fades to nothing
	var W := 128
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	for y in W:
		var dy := float(y) / float(W - 1) - 0.5
		for x in W:
			var dx := float(x) / float(W - 1) - 0.5
			var d := sqrt(dx * dx + dy * dy) * 2.0
			img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func set_region(idx: int) -> void:
	if idx < 0 or idx == region_idx:
		return
	if region_idx < 0:
		region_idx = idx
		_apply(idx)
	else:
		pending = idx

func _apply(idx: int) -> void:
	for mi in nebs:
		(mi.material_override as StandardMaterial3D).albedo_texture = _bake(neb_tex[idx])
	we.environment.background_color = Background.REGIONS[idx]["col_a"].darkened(0.97)

# main drives the mood each frame (render rate): ship velocity for parallax
# lean, boss-approach flag for the dim/pull-in, and a 0..1 warp target
# (chrono blend or sprint) for the FOV kick + camera push-in.
func set_mood(ship_vel: Vector2, is_boss: bool, warp_t: float) -> void:
	vel = ship_vel
	_focus_t = 1.0 if is_boss else 0.0
	_warp_t = warp_t

# one-shot star-field pulse on region change / boss warning (decays in _process)
func pulse_stars(amt: float = 1.0) -> void:
	pulse = amt

func _process(delta: float) -> void:
	t += delta
	# reactive easing toward main-driven targets
	sway = sway.lerp(-vel * 0.012, delta * 2.5)
	focus = lerpf(focus, _focus_t, delta * 1.6)
	warp = lerpf(warp, _warp_t, delta * 5.0)
	pulse = maxf(pulse - delta * 1.8, 0.0)
	# camera: drift + reactive lean + warp FOV kick + boss pull-in + transition pulse
	cam.position = Vector3(sin(t * 0.05) * 7.0 + sway.x, cos(t * 0.041) * 5.0 + sway.y,
			10.0 - warp * 2.2 - focus * 1.4 + pulse * 1.6)
	cam.fov = 70.0 + warp * 9.0 - focus * 5.0 + pulse * 5.0
	cam.rotation_degrees = Vector3(sin(t * 0.031) * 1.4, cos(t * 0.026) * 1.4,
			sin(t * 0.019) * 0.7 - sway.x * 0.04)
	nebs[0].rotate_z(delta * 0.020)    # swirl you can actually see
	nebs[1].rotate_z(-delta * 0.030)
	# G3.1: entities live in this scene on the gameplay plane, so keep the
	# projection fresh while the camera drifts/sways/pulses (cheap: one matrix).
	_sync_entity_proj()
	# region crossfade: dip alpha out, swap the photo, dip back in
	if pending >= 0:
		xfade = maxf(xfade - delta / 0.7, 0.0)
		if xfade <= 0.0:
			region_idx = pending
			pending = -1
			_apply(region_idx)
			xfade = 0.001
	elif xfade < 1.0:
		xfade = minf(xfade + delta / 0.7, 1.0)
	# stay invisible until a region photo is actually assigned — the raw grey
	# tint must never show on the menu/hangar screens
	if region_idx >= 0:
		var breathe := 1.0 + 0.02 * sin(t * 0.23)
		for k in nebs.size():
			(nebs[k].material_override as StandardMaterial3D).albedo_color.a = \
				NEB_A[k] * xfade * (1.0 - focus * 0.45) * breathe

# --- G3.1: gameplay-plane projection (pipeline proof) ----------------------
# The 2-D arena lives on a virtual gameplay plane inside THIS scene: a plane
# held PLANE_DIST in front of the backdrop camera, parallel to its image plane.
# The plane is CAMERA-LOCKED - re-derived from the live camera transform every
# frame - so one arena pixel projects to exactly one screen pixel no matter how
# the camera drifts, and a future tilt (G3.4) is compensated for free. Collision
# stays 2-D: meshes are pinned to the plane, nothing else. (world3d's transform
# is identity, so cam.position/cam.basis ARE the camera's world transform.)
var _ents: Dictionary = {}      # Node2D -> MeshInstance3D (one proxy per entity)
var _ent_light: OmniLight3D     # single shared light: proof the lighting path works
var screen_s := 1.0             # 2-D layer screen scale, pushed by main.apply_display
var cam2d: Camera2D             # G3.1: live 2-D game camera (pushed by main): the
                                # plane anchors on its view centre and scales by its
                                # zoom, so darts stay glued to the 2-D world through
                                # look-ahead pans, chrono dolly, zoom punch and shake
var _px2u := 0.003              # world units per arena px on the plane (per frame)
var _octa_span := 0.0           # local width of the unit octa mesh (measured once)

const PLANE_DIST := 2.0         # plane distance in front of the camera
const ENTITY_PX := 40.0         # on-screen width parity with the old 2-D chroma octa

# arena px -> world-space position on the camera-locked gameplay plane. The
# camera basis maps camera-space x/y into the world; y is flipped (CanvasItem is
# +y-down, the camera is +y-up); -z is "in front of" the camera.
func arena_to_world(p: Vector2) -> Vector3:
	# anchor on the 2-D camera's live view centre (position + shake offset, the
	# same convention main.gd uses) so darts track the 2-D world through pans
	var c: Vector2 = Game.CENTER
	if is_instance_valid(cam2d):
		c = cam2d.position + cam2d.offset
	return cam.position + cam.basis * Vector3(
			(p.x - c.x) * _px2u,
			(c.y - p.y) * _px2u,
			-PLANE_DIST)

# re-derive the plane's px->unit scale each frame from the LIVE cameras so the
# projection stays pixel-exact through drift, fov pulses, dolly/punch and shake:
# 1 arena px = cam2d.zoom screen px, and a plane at PLANE_DIST spans
# 2*PLANE_DIST*tan(fov/2) world units over vp_h px -> invert for units per px.
func _update_plane() -> void:
	var vp_h := float(get_viewport().size.y)
	if vp_h <= 0.0 or cam == null:
		return
	# scale by the 2-D camera's LIVE zoom (fit-scale x chrono dolly x impact
	# punch), not the static fit-scale, or darts would slide against the 2-D
	# world whenever the director zooms or pans.
	var zs := screen_s
	if is_instance_valid(cam2d):
		zs = cam2d.zoom.x
	_px2u = zs * 2.0 * PLANE_DIST * tan(deg_to_rad(cam.fov) * 0.5) / vp_h

# does this 2-D node currently own a 3-D proxy? (draw-side gate)
func has_entity(n: Node2D) -> bool:
	return _ents.has(n)

func _ent_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = Color(1.0, 0.55, 0.20)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.15)
	mat.emission_energy_multiplier = 1.6
	return mat

func _sync_entity_proj() -> void:
	if cam == null:
		return
	_update_plane()
	if _ent_light != null and not is_instance_valid(_ent_light):
		_ent_light = null
	if _ent_light == null:
		_ent_light = OmniLight3D.new()
		_ent_light.light_color = Color(1.0, 0.72, 0.45)
		_ent_light.omni_range = 6.0
		_ent_light.light_energy = 1.6
		add_child(_ent_light)
	var lit := false
	for n in _ents.keys():
		if not is_instance_valid(n):
			_ents.erase(n)
			continue
		var mi: MeshInstance3D = _ents[n]
		if not is_instance_valid(mi):
			_ents.erase(n)
			continue
		var w := arena_to_world(n.position)
		mi.global_position = w
		# uniform scale: make the unit octa span ENTITY_PX arena px on the plane
		var k := ENTITY_PX * _px2u / _octa_span
		var rot := Basis()
		if n.has_method("dart_visual"):
			rot = n.dart_visual()
			var mat := mi.material_override as StandardMaterial3D
			var hitf: float = n.hit_flash
			var tt := float(Time.get_ticks_msec()) / 1000.0
			# same chroma hue language as the old 2-D draw (slow drift, desat on hit)
			mat.albedo_color = Color.from_hsv(fposmod(0.25 + tt * 0.05, 1.0), 0.9 * (1.0 - hitf), 1.0)
			mat.emission = mat.albedo_color
		mi.basis = rot.scaled(Vector3.ONE * k)
		if not lit:
			lit = true
			# light rides just in front of the first dart, toward the camera
			_ent_light.global_position = w + cam.basis.z * 0.5
	if not lit and is_instance_valid(_ent_light):
		_ent_light.global_position = cam.position + cam.basis * Vector3(0, 0, -PLANE_DIST)

# register/unregister a 2-D node's 3-D proxy; called from the owning node's
# _ready / _exit_tree so spawns and frees wire themselves up automatically.
func register_entity(n: Node2D) -> void:
	if _ents.has(n):
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _octa_mesh()
	mi.material_override = _ent_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_ents[n] = mi
	if _octa_span <= 0.0:
		var aabb := mi.mesh.get_aabb()
		_octa_span = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if _octa_span <= 0.0:
			_octa_span = 2.0

func unregister_entity(n: Node2D) -> void:
	var mi: MeshInstance3D = _ents.get(n)
	if mi != null and is_instance_valid(mi):
		mi.queue_free()
	_ents.erase(n)

func _octa_mesh() -> ArrayMesh:
	# built at unit scale; _sync_entity_proj scales the instance to ENTITY_PX
	var verts := PackedVector3Array()
	for v in Fx3d.solid_data("octa")["verts"]:
		verts.append(Vector3(v.x, v.y, v.z))
	var idx := PackedInt32Array()
	for f in Fx3d.solid_data("octa")["faces"]:
		for vi in f["idx"]:
			idx.append(int(vi))
	var st := []
	st.resize(ArrayMesh.ARRAY_MAX)
	st[ArrayMesh.ARRAY_VERTEX] = verts
	st[ArrayMesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st)
	return am
