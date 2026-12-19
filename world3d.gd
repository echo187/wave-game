extends Node3D
# G2.1 slice 1: the backdrop becomes a real 3-D scene. main.gd renders this into
# a SubViewport on a TextureRect behind the 2-D world: a slowly drifting camera
# flying through a true 3-D star cloud (real parallax + depth falloff), with the
# NASA nebula photos re-lit as alpha billboards at real distances. The flat 2-D
# backdrop node is retired while this runs.

# N3: sky family per region, cycled by index - "aurora" shows the four
# gradient curtains, "pulsar" the flashing beacon, "crystal" the drifting
# crystal field and "ion" the layered ion-storm sheets. Tinting rides the
# region palette. Index 0 stays aurora and index 1 stays pulsar (tests pin
# those two families).
const SKY_FAMILY := ["aurora", "pulsar", "crystal", "aurora", "ion",
	"pulsar", "crystal", "ion", "aurora", "crystal"]
# S2 #28: decorative background props per region (purely cosmetic, no sim).
# kind: "asteroid" = dull rock chunks, "ice" = bright crystal shards.
const REGION_PROPS := [
	{"kind": "asteroid", "count": 6, "color": Color(0.72, 0.58, 0.42)},
	{"kind": "asteroid", "count": 5, "color": Color(0.78, 0.48, 0.36)},
	{"kind": "ice",      "count": 6, "color": Color(0.55, 0.78, 1.00)},
	{"kind": "asteroid", "count": 7, "color": Color(0.70, 0.66, 0.45)},
	{"kind": "ice",      "count": 5, "color": Color(0.72, 0.65, 1.00)},
	{"kind": "ice",      "count": 6, "color": Color(0.50, 0.68, 1.00)},
	{"kind": "asteroid", "count": 5, "color": Color(0.80, 0.55, 0.34)},
	{"kind": "ice",      "count": 7, "color": Color(0.45, 0.92, 0.86)},
	{"kind": "asteroid", "count": 6, "color": Color(0.62, 0.70, 0.78)},
	{"kind": "ice",      "count": 5, "color": Color(0.95, 0.55, 0.62)},
]
const REGION_PROP_SLOTS := 8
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
# N4 (arena motion): the deck slides at the wall sweep's speed. The uv offset
# integrates on FIXED steps (main's step_game -> step_floor_flow), so chrono /
# bullet-time slows floor and threat together instead of the floor running
# full-speed under a slowed arena. 1 uv unit = FLOOR_TILE_PX arena px.
const FLOOR_STEP := 1.0 / 60.0        # mirrors main's fixed sim step
const FLOOR_TILE_PX := 256.0          # matches _build_p1_floor's uv1_scale
const FLOOR_AMBIENT_FLOW := 6.0       # px/s idle drift - the deck is never dead
var floor_flow_target := 0.0          # px/s wall speed, fed every sim step
var floor_flow := 0.0                 # px/s, eased toward the target
var floor_uv_off := 0.0               # current albedo u offset (tile units)
var _floor_mat: StandardMaterial3D = null
# P6 juice channels (all eased/decayed in _process, written by main's hooks)
var kick := 0.0              # impact kick: hit-stop punches the fov in + dips the cam
var rim_heat := 0.0          # kill heat: the arena rim brightens on kills, cools slowly
var dash_t := 0.0            # 0..1 target while the player sprints
var dash_k := 0.0            # eased dash lean/fov-widen (eases toward dash_t)
var _focus_t := 0.0          # eased targets, set by set_mood()
var _warp_t := 0.0
# S2 #26: boss-scale FOV kick (boss spawn / phase turns) + idle breathing.
const BOSS_FOV_KICK := 7.0
const BOSS_FOV_DECAY := 1.8
const BOSS_FOV_MAX := 2.0
const IDLE_BREATH_FOV := 0.8
const IDLE_BREATH_POS := 0.015
var boss_fov_t := 0.0        # 1.0 = fresh boss FOV kick, decays in _process
# S2 #25: distance LOD for edge cages + perf/wireframe mode toggle.
const CAGE_LOD_DIST := 680.0  # arena px from screen centre; farther entities skip cages
var wireframe := false
var _wire_solid_mat: StandardMaterial3D = null
var _wire_saved: Dictionary = {}   # node -> original proxy material (for toggle off)
var _cages: Dictionary = {}        # node -> cage MeshInstance3D child
# S2 #28: procedural region hazard props (built with the 3-D sky).
var _p1_props: Node3D = null
var _prop_nodes: Array = []
var _prop_mat: StandardMaterial3D = null
var _prop_region := -1
var _base_bg := Color(0.006, 0.008, 0.024)
# P1 textures (Poly Haven CC0, see assets/textures/CREDITS.txt): the floor slab
# can wear a real PBR skin instead of the flat navy shader. "none" keeps the
# old look; "metal_plate" / "granite_tile" load their diff/nor/rough 1K maps.
# N4: "" (default) = per-region theme table below; any non-empty value (env
# FLOOR_SKIN or direct assignment, e.g. the capture tools) forces one skin for
# every region - "none" included.
var floor_skin := OS.get_environment("FLOOR_SKIN")
# N4 theme table: which skin each region wears (the 3 CC0 families, 5 baked
# Blender families (sacred_tile, titan_grid, obsidian_gold, desert_crack,
# verdant_marble - see CREDITS.txt) plus 3 code-generated procedural
# families); col_b tints the plate per key. Indices 0..2 stay the 3 CC0
# skins (tests pin those paths). 2026-12-19: all 10 regions now wear a
# UNIQUE skin (the two duplicate slots - blue_metal_plate @7, sacred_tile
# @9 - were replaced by fresh bakes).
const FLOOR_THEMES := ["granite_tile", "blue_metal_plate", "metal_plate",
		"sacred_tile", "circuit_plate", "titan_grid", "hex_basalt",
		"obsidian_gold", "ion_ice", "desert_crack"]
# N4: new procedural floor families generated in code (no binary assets).
const FLOOR_PROC_THEMES := ["circuit_plate", "hex_basalt", "ion_ice"]
var _proc_floor_tex := {}   # family name -> generated albedo ImageTexture
const FLOOR_TINT_BASE := Color(0.38, 0.47, 0.72)   # neutral navy base tint
# Entity surface detail (2026-12-14): a neutralised baked map (luminance of Poly
# Haven blue_metal_plate remapped to 0.70..1.06, grayscale) multiplies the
# palette albedo so hulls keep their hue but stop reading as flat plastic.
# ENT_SKIN=none restores the pre-texture flat look. Tiny/fast kinds (bullets,
# shards, drops, fuel) never wear it - readability first.
var ent_skin := OS.get_environment("ENT_SKIN") if OS.get_environment("ENT_SKIN") != "" else "blue_metal_plate"
const ENT_TEX_REPEAT := 1.0   # baked-UV tile count across each solid's bbox
var _hull_tex: Texture2D = null    # lazily loaded, shared by every proxy
var _hull_rough: Texture2D = null
var _p1_sky: Node3D = null   # lazily built sky dome + star shell (mode_3d only)
var _p1_dome_mat: StandardMaterial3D = null
# N3 (living skies): animation state. The dome and star rig counter-rotate
# for parallax drift, a sliding window of stars twinkles per frame, and the
# region's sky family (aurora curtains / pulsar beacon) animates. All
# cosmetic - nothing here touches the 2-D sim.
var _p1_dome_mi: MeshInstance3D = null
var _p1_star_rig: Node3D = null
var _tw_data: Array = []   # per-star {mmi, i, pos, b, s, ph, spd}
var _tw_i := 0               # twinkle cursor (TW_N stars re-phased per frame)
var _auroras: Array = []     # per-curtain {mi, mat, ph, spd}
var _pulsar := {}            # {core, cmat, beam, beam_mat}
var _crystals: Array = []    # N3 crystal field: {mi, mat, base, ph, spd}
var _ion: Array = []         # N3 ion storm sheets: {mi, mat, base, ph, spd}
# N2 v2 crown rig: entity node -> crown Node3D parented under its proxy
var _crowns: Dictionary = {}
var _crown_mat: StandardMaterial3D = null
# Daily ghost replay (2026-12-17): one translucent ship proxy driven by main.
var _ghost_mi: MeshInstance3D = null
var _ghost_hull := ""
# 3-D world detail pass (2026-12-17): multiplicative deck depth shade, drifting
# air dust motes above the deck, and floor light pools that mirror the flash
# lights onto the unshaded deck. All cosmetic; the 2-D sim is never touched.
const DUST_N := 72
var _deck_shade_mi: MeshInstance3D = null
var _dust_mmi: MultiMeshInstance3D = null
var _dust_mat: StandardMaterial3D = null
var _dust_data: Array = []   # per-mote {base, s, ph, spd, amp}
# Ground shadows (2026-12-17): soft dark shadows on the deck under the ship,
# bosses and larger enemies. Each shadow is the top-down outline of the
# entity's own proxy mesh under its live rotation (a convex polygon drawn with
# a soft-edge shader), so it matches the shape it shadows AND turns with it.
# Hop / hover height shrinks and lightens them. Floor mode only; purely visual.
const SHADOW_BASE_ALPHA := 0.80
const SHADOW_MIN_SCALE := 0.5
const SHADOW_MIN_ALPHA := 0.15
const SHADOW_FADE_H := 0.9       # world units of air height to reach min shape
# 1.3x the hull outline: a rim shows around the hull base (and past the ship's
# 2-D shield bubble) without the huge block a larger scale gave.
const SHADOW_SIZE := 1.3
# The deck shadow leans toward the camera by height * SHADOW_LEAN (light from
# the far side) and drops by SHADOW_DROP * its own depth, so it peeks below
# the hull (and the 2-D shield bubble) instead of hiding under it.
const SHADOW_LEAN := 0.35
const SHADOW_DROP := 0.24
const SHADOW_Y := 0.015          # world height above the deck
const SHADOW_MIN_PX := 48.0
const SHADOW_FEATHER_IN := 0.045 # world units: soft edge inside the outline
const SHADOW_FEATHER_OUT := 0.06 # world units: penumbra outside the outline
const SHADOW_HULL_MAX := 32      # shader polygon point cap
# Soft polygon shadow: ALPHA fades from 1 (inside) to 0 (outside) using the
# signed distance to the convex hull edges passed in `pts` (world units,
# relative to the quad centre; quad UV maps to (UV - 0.5) * quad_size).
const SHADOW_SHADER_CODE := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, blend_mix;\nuniform float alpha = 0.8;\nuniform float quad_size = 1.0;\nuniform float feather_in = 0.045;\nuniform float feather_out = 0.06;\nuniform int count = 0;\nuniform vec2 pts[32];\nuniform vec2 poly_center = vec2(0.0);\n\nvoid fragment() {\n\tif (count < 3) {\n\t\tdiscard;\n\t}\n\tvec2 p = (UV - vec2(0.5)) * quad_size;\n\tfloat sd = -1e5;\n\tfor (int i = 0; i < 32; i++) {\n\t\tif (i >= count) {\n\t\t\tbreak;\n\t\t}\n\t\tint j = (i + 1) % count;\n\t\tvec2 a = pts[i];\n\t\tvec2 e = pts[j] - a;\n\t\tfloat el = length(e);\n\t\tif (el > 1e-6) {\n\t\t\tvec2 nr = vec2(e.y, -e.x) / el;\n\t\t\tif (dot(nr, a - poly_center) < 0.0) {\n\t\t\t\tnr = -nr;\n\t\t\t}\n\t\t\tsd = max(sd, dot(p - a, nr));\n\t\t}\n\t}\n\tfloat cov = 1.0 - smoothstep(-feather_in, feather_out, sd);\n\tALBEDO = vec3(0.0);\n\tALPHA = alpha * cov;\n}\n"
const SHADOW_BIG_KINDS := ["ship", "boss", "aegis", "hydra", "titan",
		"prism", "choir", "monolith", "merkaba"]
const SHADOW_ENEMY_KINDS := ["bulwark", "dodeca", "halo", "mine", "chaser",
		"spinner", "splitter", "bearer", "nova", "stella"]
var _shadows: Dictionary = {}   # Node2D -> {mi, mat, mesh_id, verts, mid, quad}
var _shadow_shader: Shader = null
const TW_N := 48             # stars re-phased per frame (all 800 in ~0.3 s)

func _ready() -> void:
	we = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.008, 0.024)
	# G3.1: gameplay proxies live in THIS viewport, so glow must be on here too
	# or their emissive meshes won't bloom (the 2-D world env is a separate env)
	env.glow_enabled = true
	# G3.4: bloom parity - proxies bloomed in the 2-D world env (intensity 1.0 /
	# bloom 0.45) before the G3.2/3.3 conversion moved them here; on this env's
	# defaults (0.3 / 0.0) their glow went flat. Near the 2-D grade but dialed
	# back a touch: ~800 unshaded stars share this glow and the build has no
	# glow_threshold property to separate them.
	env.glow_intensity = 0.7
	env.glow_bloom = 0.22
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# G3.4: cool ambient lift so key-shadowed facets keep their colour instead of
	# sinking to black (matches the cool fill light). Unshaded layers (stars,
	# nebulae, cages) ignore ambient, so only the solids are affected.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.13, 0.22)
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
		# P8: named so the perf harness (tests/_perf_p8.gd) can toggle star
		# fields for the star-vs-glow cost measurement; also friendlier in-editor.
		mmi.name = "Stars%d" % ci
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
	region_idx = idx
	for mi in nebs:
		(mi.material_override as StandardMaterial3D).albedo_texture = _bake(neb_tex[idx])
	if _p1_dome_mat != null:
		_p1_dome_mat.albedo_texture = _bake(neb_tex[idx])
	_base_bg = Background.REGIONS[idx]["col_a"].darkened(0.97)
	we.environment.background_color = _base_bg
	_apply_region_props(idx)
	# N3: show this region's sky family, tinted from its palette
	var fam: String = SKY_FAMILY[idx % SKY_FAMILY.size()]
	for a in _auroras:
		a.mi.visible = fam == "aurora"
		if fam == "aurora":
			var cb: Color = Background.REGIONS[idx]["col_b"]
			a.mat.albedo_color = Color(cb.r, cb.g, cb.b, 1.0)
	if _pulsar.has("core"):
		_pulsar.core.visible = fam == "pulsar"
		_pulsar.beam.visible = fam == "pulsar"
		if fam == "pulsar":
			var ca: Color = Background.REGIONS[idx]["col_a"]
			_pulsar.beam_mat.albedo_color = Color(ca.r, ca.g, ca.b, 1.0)
	# N3 v2: crystal field + ion storm families, tinted by the region palette
	var cb2: Color = Background.REGIONS[idx]["col_b"]
	var ca2: Color = Background.REGIONS[idx]["col_a"]
	for cr in _crystals:
		cr.mi.visible = fam == "crystal"
		if fam == "crystal":
			cr.mat.albedo_color = Color(cb2.r, cb2.g, cb2.b, 0.82)
			cr.mat.emission = Color(cb2.r, cb2.g, cb2.b)
	for io in _ion:
		io.mi.visible = fam == "ion"
		if fam == "ion":
			io.mat.albedo_color = Color(ca2.r, ca2.g, ca2.b, 0.55)
			io.mat.emission = Color(ca2.r, ca2.g, ca2.b)
	# N4: the deck wears this region's skin, tinted in its key
	_apply_floor_theme(idx)
	# 3-D world detail: air dust picks up the region's key colour
	if _dust_mat != null:
		var dc: Color = Background.REGIONS[idx]["col_b"]
		_dust_mat.albedo_color = dc.lerp(Color.WHITE, 0.35)
	if wireframe:
		_apply_wire_cosmetics()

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

# P6: camera juice hooks, all called from main (hit-stop, kills, sprint).
func impact_kick(amt: float) -> void:
	kick = maxf(kick, amt)

func rim_flash(amt: float) -> void:
	rim_heat = minf(2.0, rim_heat + amt)

func set_dash(on: bool) -> void:
	dash_t = 1.0 if on else 0.0

# S2 #25: distance LOD - cages drop past CAGE_LOD_DIST from the arena centre.
# Big/important proxies (bosses, player, bulwarks) always keep their cage.
func cage_lod_visible(dist_px: float, important: bool = false) -> bool:
	return important or dist_px <= CAGE_LOD_DIST

# S2 #25: perf/wireframe mode. Returns the new state. Solid proxies dim to a
# shared translucent shell, cages stay bright, and heavy sky cosmetics switch
# off. Safe to call before or after entities/sky exist.
func toggle_wireframe() -> bool:
	return set_wireframe(not wireframe)

func set_wireframe(on: bool) -> bool:
	wireframe = on
	if _wire_solid_mat == null:
		_wire_solid_mat = StandardMaterial3D.new()
		_wire_solid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wire_solid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wire_solid_mat.albedo_color = Color(0.05, 0.09, 0.14, 0.10)
	for n in _ents.keys():
		if not is_instance_valid(n):
			continue
		var mi: MeshInstance3D = _ents[n]
		if not is_instance_valid(mi):
			continue
		if on:
			if not _wire_saved.has(n):
				_wire_saved[n] = mi.material_override
			mi.material_override = _wire_solid_mat
		elif _wire_saved.has(n):
			mi.material_override = _wire_saved[n]
			_wire_saved.erase(n)
		var cg = _cages.get(n)
		if cg != null and is_instance_valid(cg):
			var kind := str(_ent_kind.get(n, {}).get("kind", "dart"))
			var big: bool = kind in ["boss", "aegis", "merkaba", "hydra", "titan",
					"prism", "choir", "monolith", "bulwark"]
			cg.visible = on or cage_lod_visible(n.position.distance_to(Game.CENTER), big)
	_apply_wire_cosmetics()
	return wireframe

func _apply_wire_cosmetics() -> void:
	var show_cos := not wireframe
	for i in STAR_PAL.size():
		var st := get_node_or_null("Stars%d" % i) as Node3D
		if st != null:
			st.visible = show_cos
	for nb in nebs:
		if is_instance_valid(nb):
			nb.visible = show_cos
	if _p1_star_rig != null:
		_p1_star_rig.visible = show_cos
	if _p1_dome_mi != null:
		_p1_dome_mi.visible = show_cos
	if _p1_props != null:
		_p1_props.visible = show_cos
	if not show_cos:
		for a in _auroras:
			a.mi.visible = false
		for cr in _crystals:
			cr.mi.visible = false
		for io in _ion:
			io.mi.visible = false
		if _pulsar.has("core"):
			_pulsar.core.visible = false
			_pulsar.beam.visible = false
		for L in _flash_lights:
			if is_instance_valid(L):
				L.visible = false
		for fp in _flash_pools:
			if is_instance_valid(fp):
				fp.visible = false
		for sh in _shadows.values():
			var smi = sh.get("mi")
			if smi != null and is_instance_valid(smi):
				smi.visible = false
		if _dust_mmi != null:
			_dust_mmi.visible = false
		if _deck_shade_mi != null:
			_deck_shade_mi.visible = false
		if we != null and we.environment != null:
			we.environment.glow_enabled = false
		for cn in _crowns:
			if is_instance_valid(_crowns[cn]):
				(_crowns[cn] as Node3D).visible = false
	else:
		if _dust_mmi != null:
			_dust_mmi.visible = true
		if _deck_shade_mi != null:
			_deck_shade_mi.visible = true
		if we != null and we.environment != null:
			we.environment.glow_enabled = true
		for cn in _crowns:
			if is_instance_valid(_crowns[cn]):
				(_crowns[cn] as Node3D).visible = true
		if region_idx >= 0:
			var fam: String = SKY_FAMILY[region_idx % SKY_FAMILY.size()]
			for a in _auroras:
				a.mi.visible = fam == "aurora"
			for cr in _crystals:
				cr.mi.visible = fam == "crystal"
			for io in _ion:
				io.mi.visible = fam == "ion"
			if _pulsar.has("core"):
				_pulsar.core.visible = fam == "pulsar"
				_pulsar.beam.visible = fam == "pulsar"

# S2 #26: boss spawn / phase turn camera kick. Eases out in _process.
func boss_fov_kick(amount: float = 1.0) -> void:
	boss_fov_t = maxf(boss_fov_t, clampf(amount, 0.0, BOSS_FOV_MAX))

# S2 #26: slow idle breathing factor. Fades out with ship speed and with any
# busy channel (boss focus / warp / dash), so it only shows in calm moments.
func idle_breath(t_s: float, vel_px: float, busy: float = 0.0) -> float:
	var still := clampf(1.0 - vel_px / 60.0, 0.0, 1.0)
	var calm := clampf(1.0 - clampf(busy, 0.0, 1.0), 0.0, 1.0)
	return sin(t_s * 0.55) * still * calm

# S2 #28: wormhole background tint for a region. warp 0 -> WHITE (neutral),
# warp 1 -> the region's secondary colour warmed toward white. Clamped.
func warp_bg_tint(idx: int, warp_amt: float) -> Color:
	var k := clampf(warp_amt, 0.0, 1.0)
	if k <= 0.0:
		return Color.WHITE
	var ii := maxi(idx, 0) % Background.REGIONS.size()
	var cb: Color = Background.REGIONS[ii]["col_b"]
	return Color.WHITE.lerp(cb.lerp(Color.WHITE, 0.25), k * 0.6)

# S2 #28: procedural drifting hazards for the sky - asteroids / ice shards.
# Nothing here touches entity positions or gameplay; it is pure scenery.
func _build_region_props() -> void:
	if _p1_props != null or _p1_sky == null:
		return
	_p1_props = Node3D.new()
	_p1_props.name = "RegionProps"
	_p1_sky.add_child(_p1_props)
	_prop_mat = StandardMaterial3D.new()
	_prop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_prop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	for i in REGION_PROP_SLOTS:
		var mi := MeshInstance3D.new()
		mi.name = "Prop%d" % i
		mi.material_override = _prop_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base := Vector3(rng.randf_range(-12.0, 12.0),
				rng.randf_range(1.4, 5.0), rng.randf_range(3.6, 10.5))
		mi.position = base
		var sc := rng.randf_range(0.35, 0.95)
		mi.scale = Vector3.ONE * sc
		_p1_props.add_child(mi)
		_prop_nodes.append({"mi": mi, "base": base,
				"ph": rng.randf() * TAU, "spd": rng.randf_range(0.12, 0.42)})
	_apply_region_props(maxi(region_idx, 0))

func _apply_region_props(idx: int) -> void:
	_prop_region = idx
	if _p1_props == null or _prop_mat == null:
		return
	var ii := maxi(idx, 0) % REGION_PROPS.size()
	var spec: Dictionary = REGION_PROPS[ii]
	var kind := str(spec["kind"])
	var col: Color = spec["color"]
	var n := int(spec["count"])
	var pc := col
	pc.a = 0.92 if kind == "ice" else 1.0
	_prop_mat.albedo_color = pc
	_prop_mat.emission_enabled = kind == "ice"
	_prop_mat.emission = col
	_prop_mat.emission_energy_multiplier = 0.55 if kind == "ice" else 0.0
	_prop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in _prop_nodes.size():
		var pn: Dictionary = _prop_nodes[i]
		var mi: MeshInstance3D = pn["mi"]
		mi.visible = i < n and not wireframe
		if kind == "ice":
			if not (mi.mesh is PrismMesh):
				var pm := PrismMesh.new()
				pm.left_to_right = 0.45
				pm.size = Vector3(0.34, 0.78, 0.20)
				mi.mesh = pm
		else:
			if not (mi.mesh is SphereMesh):
				var sm := SphereMesh.new()
				sm.radius = 0.5
				sm.height = 0.85
				sm.radial_segments = 6
				sm.rings = 3
				mi.mesh = sm
	if _p1_props != null:
		_p1_props.visible = not wireframe

func _animate_region_props(delta: float) -> void:
	if _p1_props == null or not _p1_props.visible:
		return
	for pn in _prop_nodes:
		var mi: MeshInstance3D = pn["mi"]
		if not mi.visible:
			continue
		var base: Vector3 = pn["base"]
		var ph: float = pn["ph"]
		var spd: float = pn["spd"]
		mi.position = base + Vector3(sin(t * spd + ph) * 0.35,
				cos(t * spd * 0.8 + ph) * 0.18, sin(t * spd * 0.6 + ph) * 0.25)
		mi.rotate_y(delta * spd * 0.6)
		mi.rotate_x(delta * spd * 0.25)

func _process(delta: float) -> void:
	t += delta
	# P1: while mode_3d is on, the sim clock is main's fixed-step accumulator
	# (written into sim_t each step_game); wall-clock t is display-only.
	if mode_3d:
		t = sim_t
	# reactive easing toward main-driven targets
	sway = sway.lerp(-vel * 0.012, delta * 2.5)
	focus = lerpf(focus, _focus_t, delta * 1.6)
	warp = lerpf(warp, _warp_t, delta * 5.0)
	pulse = maxf(pulse - delta * 1.8, 0.0)
	boss_fov_t = maxf(boss_fov_t - delta * BOSS_FOV_DECAY, 0.0)
	var breath := idle_breath(t, vel.length(), clampf(maxf(focus, warp) + dash_k * 0.5, 0.0, 1.0))
	if mode_3d:
		# P1: fixed angled camera over the arena floor - breathing + a touch of
		# velocity lean, no plane-lock drift (the floor is the reference now).
		# P6: three juice channels ride the same camera -
		#  - dash: sprint widens fov (+4) and leans harder into the velocity
		#  - kick: hit-stop punches fov IN and dips the cam a hair (impact weight)
		#  - everything eases/decays, nothing snaps (floor stays readable)
		dash_k = lerpf(dash_k, dash_t, delta * 6.0)
		kick = maxf(kick - delta * 4.0, 0.0)
		rim_heat = maxf(rim_heat - delta * 1.1, 0.0)
		cam.position = CAM_P1 + Vector3(sway.x * (0.3 + dash_k * 0.45),
				sin(t * 0.3) * 0.05 - kick * 0.05 + breath * IDLE_BREATH_POS, 0.0)
		cam.fov = 62.0 - warp * 6.0 + focus * 3.0 + pulse * 4.0 \
				+ dash_k * 4.0 - kick * 5.0 + boss_fov_t * BOSS_FOV_KICK \
				+ breath * IDLE_BREATH_FOV
		cam.look_at(CAM_P1_AT + Vector3(vel.x * (0.0012 + dash_k * 0.0025), 0.0, 0.0), Vector3.UP)
		# N3: living sky - drift, breathing, twinkle, family animation
		if _p1_dome_mi != null:
			_animate_sky(delta)
		_animate_region_props(delta)
		_animate_world_dust()
	else:
		# camera: drift + reactive lean + warp FOV kick + boss pull-in + pulse
		cam.position = Vector3(sin(t * 0.05) * 7.0 + sway.x, cos(t * 0.041) * 5.0 + sway.y,
				10.0 - warp * 2.2 - focus * 1.4 + pulse * 1.6 + breath * 0.08)
		cam.fov = 70.0 + warp * 9.0 - focus * 5.0 + pulse * 5.0 \
				+ boss_fov_t * BOSS_FOV_KICK + breath * IDLE_BREATH_FOV
	# G3.4: slight perspective tilt - a constant pitch looking down into the star
	# field plus a banking roll into horizontal ship velocity. The gameplay plane
	# is camera-locked (re-derived from cam.basis every frame), so every proxy
	# stays pixel-pinned; only the deep backdrop actually shifts - a free
	# "tilted cockpit" read with zero projection changes.
		cam.rotation_degrees = Vector3(-2.1 + sin(t * 0.031) * 1.4, cos(t * 0.026) * 1.4,
				-vel.x * 0.0045 + sin(t * 0.019) * 0.7 - sway.x * 0.04)
	nebs[0].rotate_z(delta * 0.020)    # swirl you can actually see
	nebs[1].rotate_z(-delta * 0.030)
	# G3.1: entities live in this scene on the gameplay plane, so keep the
	# projection fresh while the camera drifts/sways/pulses (cheap: one matrix).
	_sync_entity_proj()
	_animate_fallen_crowns(delta)
	_sync_walls()   # 2026-12-13 #4: setpiece barrier rigs ride their own path
	# hybrid play-bounds wall: flares cool ~0.8 s after a bump; shimmer idles on
	if _border_mats.size() == 4:
		for i in 4:
			if _border_flare[i] > 0.0:
				_border_flare[i] = maxf(_border_flare[i] - delta * 1.3, 0.0)
		_refresh_border_mats()
	_sync_flash_lights(delta)
	_sync_particles()
	_sync_ceremonies(delta)   # S9: sigil-bloom wave-clear ceremonies
	_sync_collapses(delta)    # N5: ship-collapse singularity death rig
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
	# S2 #28: wormhole tints the backdrop toward the region's secondary colour
	if we != null and we.environment != null:
		var wt := warp_bg_tint(region_idx if region_idx >= 0 else 0, warp)
		we.environment.background_color = Color(_base_bg.r * wt.r,
				_base_bg.g * wt.g, _base_bg.b * wt.b).lerp(_base_bg, 0.5)

# --- G3.1: gameplay-plane projection (pipeline proof) ----------------------
# The 2-D arena lives on a virtual gameplay plane inside THIS scene: a plane
# held PLANE_DIST in front of the backdrop camera, parallel to its image plane.
# The plane is CAMERA-LOCKED - re-derived from the live camera transform every
# frame - so one arena pixel projects to exactly one screen pixel no matter how
# the camera drifts, and a future tilt (G3.4) is compensated for free. Collision
# stays 2-D: meshes are pinned to the plane, nothing else. (world3d's transform
# is identity, so cam.position/cam.basis ARE the camera's world transform.)
var _ents: Dictionary = {}      # Node2D -> MeshInstance3D (one proxy per entity)
var _ent_kind: Dictionary = {}  # node -> proxy mesh kind ('octa'/'ship'/'merkaba'/'dodeca')
# P8: shared mesh cache. ArrayMesh objects are immutable once built, and many
# MeshInstance3D nodes may safely reference the same mesh resource. Before P8
# every register_entity rebuilt a solid mesh AND an edge-cage mesh from the
# cached Fx3d vertex data - two ArrayMesh builds + surface uploads per spawn
# (bullets, shards, every enemy). Now only the first spawn of each kind pays;
# all later spawns share. Per-entity state lives on the material (_ent_mat),
# never on the mesh, so sharing is safe. Measured by tests/_perf_p8.gd churn.
var _mesh_cache := {}   # kind key -> solid ArrayMesh (shared, read-only)
var _cage_cache := {}   # kind key -> edge-cage ArrayMesh (shared, read-only)
var _seat_cache := {}   # F5: kind key -> measured floor-seat depth (local units)
var _sigils: Dictionary = {}    # G3.7: boss node -> sigil rig {ring1, ring2, flower}
var _auras: Dictionary = {}     # P3: bulwark node -> shield-ring rig {ring1, ring2}
var _shields: Dictionary = {}   # player node -> shield rig {root, bub, df, orb, mats}
var _phantoms: Dictionary = {}  # player node -> phase-shift phantom rig {root, pa, pb, ma, mb} (R6)
var _key_light: DirectionalLight3D   # G3.2b: plane-locked key light (facet contrast)
var _fill_light: DirectionalLight3D  # G3.2b: dim cool fill from the opposite side
# G3.5: the arena boundary as real 3-D geometry on the gameplay plane — a bright
# rim line + corner brackets + outer glow strip, plus a faint breathing grid.
# One Node3D whose transform re-derives from the camera every frame (same path
# as entity proxies), geometry built once in arena-pixel coords.
var _arena_rim: Node3D
var _glow_mat: ShaderMaterial
var screen_s := 1.0             # 2-D layer screen scale, pushed by main.apply_display

# P1: 3-D placement mode. Entities flagged mode_3d are real children of this
# Node3D whose .position IS their arena coords (x right, y down). Sync reads
# them straight instead of projecting through cam2d. Defaults false so the
# legacy 2-D path stays untouched. main.gd also writes sim_t each fixed step.
var mode_3d := false
var sim_t := 0.0                # P1: fixed-step sim clock, written by main.gd

# P1 arena floor: a dark slab lying on the y=0 floor plane, in arena-px local
# coords under a rig scaled by FLOOR_S (same pattern as the rim). The old
# additive grid layer was removed 2026-12-13 #4; the skin texture does the rest.
var _p1_rig: Node3D
# 2026-12-13 #4: Wave Wall (setpiece) 3-D barrier. The WaveWall node sits at
# the origin and its face rides `x`, so a plain entity proxy would draw at the
# arena's top-left corner - in mode_3d the barrier was invisible BUT lethal.
# This rig stands each cell up as a glowing energy slab (arena-y -> world-z).
# 2026-12-14 restyle (user playtest): the old light-blue shattered-cell floor
# seams are GONE, and cell slabs are FULL depth so contiguous solids fuse into
# one continuous energy curtain (hot core strip + bright top rail per cell)
# instead of a stack of tiles. A shot-open cell is now a clean gap in the
# curtain. Registered from wave_wall.gd _ready.
var _wall_rigs: Dictionary = {}   # wall Node2D -> {root, cells[], mats[], core_mats[], rail_mats[]}

# P1 floor-plane constants (mode_3d on). The arena becomes a real FLOOR: 1
# arena px = FLOOR_S world units, y=0 plane, arena-down -> world -Z (toward
# the camera). Perspective gives depth for free; proxies hover at FLOOR_LIFT.
const FLOOR_S := 0.01
const FLOOR_LIFT := 0.10
# FLOOR_WING_PX: side wings (2026-12-13). The arena slab + grid stretch this
# many arena px LEFT and RIGHT past the play rim, so the deck meets the screen
# edges (CAM_P1 frustum needs ~1320 px of half-width at the slab's far edge;
# 640+1408=2048 px keeps 64-px grid phase exact).
# 2026-12-13 #3 (user-drawn lines v2): the slab is CUT to the band between the
# user's red lines - Game.FLOOR_FAR_EXT=-144 / FLOOR_NEAR_EXT=64 put the far
# edge at arena y=144 and the near edge at arena y=784. Above the far edge and
# below the near edge the dome + star shell show through as void. Both ends
# land on 64-px grid lines (phase held by ext_n being a multiple of 64), and
# the player trapezoid (Game.PLAY_*) follows the drawn arrows.
const FLOOR_WING_PX := 1408.0
# F5: floor seating. The F4 approach (hand-tuned per-kind CAGE_LIFT constants +
# a 0.85 CAGE_SCALE) failed both ways: the raw tetra/hexa coords aren't
# centre-symmetric so constant lifts still left cage edges below the floor,
# AND a cage smaller than its solid gets depth-occluded INSIDE the opaque hull
# ("enemies missing geometry" - only some wire edges read). Now the seat lift
# is measured from each kind's actual mesh AABB in _sync_entity_proj (with a
# tilt margin for the pitch/bank in entity_visual bases), and cages ride 1.12x
# LARGER than their solid so the wireframe reads as a hull AROUND the craft.
const CAM_P1 := Vector3(0.0, 7.6, -6.4)     # fixed angled camera over the floor
const CAM_P1_AT := Vector3(0.0, 0.0, 0.4)   # its look-at target (slight lean-in)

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
	if mode_3d:
		# P1: real arena FLOOR. arena-down -> world -Z (near the camera); depth
		# comes from perspective, not a camera-locked plane. The camera sits at
		# -Z looking toward +Z, so world +X projects to screen LEFT: arena +x
		# maps to world -x to keep A/D and spawn sides reading correctly.
		return Vector3(-(p.x - float(Game.WIDTH) * 0.5) * FLOOR_S, 0.0,
				(float(Game.HEIGHT) * 0.5 - p.y) * FLOOR_S)
	# anchor on the 2-D camera's live view centre (position + shake offset, the
	# same convention main.gd uses) so darts track the 2-D world through pans
	var c: Vector2 = Game.CENTER
	if is_instance_valid(cam2d):
		c = cam2d.position + cam2d.offset
	return cam.position + cam.basis * Vector3(
			(p.x - c.x) * _px2u,
			(c.y - p.y) * _px2u,
			-PLANE_DIST)

# P1: window-space point -> arena px, by intersecting the camera ray with the
# floor plane. bg3d_vp renders at window size, so no viewport rescale needed.
func screen_to_arena(screen: Vector2) -> Vector2:
	if cam == null:
		return Game.CENTER
	var ro: Vector3 = cam.project_ray_origin(screen)
	var rd: Vector3 = cam.project_ray_normal(screen)
	if absf(rd.y) < 0.0001:
		return Game.CENTER
	var tt: float = -ro.y / rd.y
	if tt < 0.0:
		return Game.CENTER
	var wp: Vector3 = ro + rd * tt
	return Vector2(float(Game.WIDTH) * 0.5 - wp.x / FLOOR_S,
			float(Game.HEIGHT) * 0.5 - wp.z / FLOOR_S)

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

# G3.2: register a proxy with an explicit kind + on-plane size in arena px.
# kind selects the mesh builder; px is the entity's old 2-D draw width.
func register_entity_as(n: Node2D, kind: String, px: float) -> void:
	if _ents.has(n):
		return
	_ent_kind[n] = {"kind": kind, "px": px}
	register_entity(n)

# unregister + free the proxy (entities that die mid-run rather than leaving
# the tree get this from their owner)
func despawn_entity(n: Node2D) -> void:
	unregister_entity(n)
	_ent_kind.erase(n)

# --- 2026-12-13 #4: Wave Wall 3-D barrier (the setpiece) ---------------------
# See the _wall_rigs comment above for why the wall needs its own rig instead
# of the entity-proxy path. One BoxMesh slab per cell (full arena-cell depth,
# no gaps) + a nested hot core and a bright top rail; each slab owns its
# materials so the pulse band + shatter read per-cell.
const WALL_H := 0.58          # slab height, world units (2026-12-14: was 0.52)
const WALL_THICK := 0.08      # slab thickness along arena x

func wall_register(n: Node2D) -> void:
	if _wall_rigs.has(n):
		return
	var root := Node3D.new()
	root.name = "WaveWall"
	add_child(root)
	var cells: Array = []
	var mats: Array = []
	var core_mats: Array = []
	var rail_mats: Array = []
	for i in range(int(n.cells.size())):
		# cell i covers arena y i*CELL_H..(i+1)*CELL_H; its centre maps to a
		# world-z strip (arena-down -> world -Z, same as every entity). FULL
		# cell depth (the first pass left a 6 px gap - that plus the floor
		# seams read as tiles): solid slabs now touch end-to-end and fuse into
		# one continuous curtain.
		var yc := (float(i) + 0.5) * WaveWall.CELL_H
		var zc := (float(Game.HEIGHT) * 0.5 - yc) * FLOOR_S
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(WALL_THICK, WALL_H, WaveWall.CELL_H * FLOOR_S)
		mi.mesh = bm
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mm.albedo_color = Color(0.45, 0.06, 0.05, 0.5)
		mm.emission_enabled = true
		mm.emission = Color(1.0, 0.24, 0.10)
		mi.material_override = mm
		mi.position = Vector3(0.0, WALL_H * 0.5, zc)
		root.add_child(mi)
		cells.append(mi)
		mats.append(mm)
		# hot inner core + bright top rail, both CHILDREN of the body slab so
		# the per-cell solid/gap visibility toggle covers all three at once.
		# The core is kept strictly inside the body (z shrunk 8%) or its
		# coplanar faces z-fight against the body's.
		var ci := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(WALL_THICK * 0.42, WALL_H * 0.6, WaveWall.CELL_H * FLOOR_S * 0.92)
		ci.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.albedo_color = Color(0.9, 0.30, 0.20, 0.22)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.40, 0.28)
		ci.material_override = cmat
		mi.add_child(ci)
		core_mats.append(cmat)
		var ri := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(WALL_THICK * 1.9, 0.035, WaveWall.CELL_H * FLOOR_S)
		ri.mesh = rm
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.albedo_color = Color(1.0, 0.52, 0.42, 0.6)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.55, 0.42)
		ri.material_override = rmat
		# sits on the slab's top edge (a hair above, so the faces never coplane)
		ri.position = Vector3(0.0, WALL_H * 0.5 + 0.02, 0.0)
		mi.add_child(ri)
		rail_mats.append(rmat)
	_wall_rigs[n] = {"root": root, "cells": cells, "mats": mats,
		"core_mats": core_mats, "rail_mats": rail_mats}

func wall_unregister(n: Node2D) -> void:
	if not _wall_rigs.has(n):
		return
	var r: Dictionary = _wall_rigs[n]
	_wall_rigs.erase(n)
	if is_instance_valid(r["root"]):
		r["root"].queue_free()

func _sync_walls() -> void:
	if _wall_rigs.is_empty():
		return
	for n in _wall_rigs.keys():
		if not is_instance_valid(n):
			wall_unregister(n)
			continue
		var r: Dictionary = _wall_rigs[n]
		var root: Node3D = r["root"]
		if not is_instance_valid(root):
			_wall_rigs.erase(n)
			continue
		root.visible = mode_3d
		if not mode_3d:
			continue
		# the face rides `x` (the node itself stays at the origin): park the rig
		# on the seam, exactly where check_col() reads the hit
		var w: Vector3 = arena_to_world(Vector2(float(n.x), 0.0))
		root.global_position = Vector3(w.x, 0.0, 0.0)
		# energy pulse sweeps the barrier in arena y (the old 2-D pulse language)
		var pulse_y := fposmod(t * 260.0, float(Game.HEIGHT))
		var cells: Array = r["cells"]
		var mats: Array = r["mats"]
		var core_mats: Array = r["core_mats"]
		var rail_mats: Array = r["rail_mats"]
		for i in range(cells.size()):
			var solid: bool = bool(n.cells[i])
			var mi: MeshInstance3D = cells[i]
			if is_instance_valid(mi):
				mi.visible = solid
			if not solid or not is_instance_valid(mi):
				continue
			var yc := (float(i) + 0.5) * WaveWall.CELL_H
			var band := exp(-pow((yc - pulse_y) / 90.0, 2))
			var mm: StandardMaterial3D = mats[i]
			# one curtain-wide breath: the old per-cell phase (+ float(i)) made
			# neighbours shimmer out of step, which read as tiles again. The
			# travelling pulse band is what gives the curtain its motion now.
			mm.albedo_color.a = clampf(0.40 + 0.10 * sin(t * 6.0) + band, 0.0, 1.0)
			mm.emission = Color(1.0, 0.24, 0.10) * (0.9 + 1.7 * band)
			core_mats[i].emission = Color(1.0, 0.40, 0.28) * (1.0 + 1.9 * band)
			rail_mats[i].emission = Color(1.0, 0.55, 0.42) * (1.0 + 1.6 * band)

func _solid_mesh(kind: String, n: Node2D = null) -> ArrayMesh:
	# P8: cache wrapper (see _mesh_cache). Keyed by kind; "drop" also keys by
	# drop type since each type maps to a different solid family.
	var key := kind
	if kind == "drop":
		var dtp = n.get("type") if n != null else null
		key = "drop:" + str(dtp) if dtp != null else "drop:xp"
	if kind == "fuel":
		# S10: each boss weapon's cell wears its own sigil form, so the cache
		# keys by weapon id (same trick as the drop-type key above).
		var wid = n.get("wid") if n != null else null
		key = "fuel:" + str(wid) if wid != null else "fuel:x"
	if kind == "ship":
		# N9: the hull frame is part of the cache key (mesh bakes at registration)
		var hull = n.get("hull") if n != null else null
		key = "ship:" + str(hull) if hull != null else "ship"
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := _solid_mesh_build(kind, n)
	_mesh_cache[key] = m
	return m

# 2026-12-19 boss hulls: Blender-modeled GLB silhouettes (tools/bake_boss_hulls.py,
# assets/models/boss/*.glb) replace the bare platonic proxies - each hull keeps
# its boss's 2-D solid DNA (boss=dodeca+flares, aegis=ico+shield ring, merkaba=
# twin-tetra beams, hydra=hexa+nozzles, titan=braced inv-tetra, prism=gem cut,
# choir=8-spike star+bells, monolith=obelisk+chip). The procedural solids stay
# as the fallback when a model is missing (fresh clone before the import pass).
var _hull_mesh_cache: Dictionary = {}   # kind -> ArrayMesh (null = no model)

func _boss_hull_mesh(kind: String):
	if _hull_mesh_cache.has(kind):
		return _hull_mesh_cache[kind]
	var m = null
	var path := "res://assets/models/boss/%s.glb" % kind
	if ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			var inst = ps.instantiate()
			var stack: Array = [inst]
			while not stack.is_empty() and m == null:
				var cur = stack.pop_back()
				for c in cur.get_children():
					if c is MeshInstance3D:
						m = c.mesh
						break
					stack.append(c)
			inst.free()
	_hull_mesh_cache[kind] = m
	return m

func _solid_mesh_build(kind: String, n: Node2D = null) -> ArrayMesh:
	match kind:
		"ship":
			return _ship_mesh(str(n.get("hull")) if n != null else "sierpinski")
		"merkaba":
			# boss Warden keeps the modeled twin-tetra beams; mines stay procedural
			var hm = _boss_hull_mesh("merkaba")
			return hm if hm != null else _merkaba_mesh()
		"mine":
			return _merkaba_mesh()
		"dodeca":
			return _solid_mesh_of("dodeca")
		"aegis":
			# G3.7: Aegis Prime's 2-D identity was a chroma ICOSAHEDRON shield
			# dome; the proxy must match or the boss changes solid on handoff.
			var hm = _boss_hull_mesh("aegis")
			return hm if hm != null else _solid_mesh_of("ico")
		"chaser":
			return _solid_mesh_of("tetra")
		"spinner":
			return _solid_mesh_of("ico")
		"striker":
			return _solid_mesh_of("tetra_down")
		"bulwark":
			return _solid_mesh_of("dodeca")
		"skitter":
			return _solid_mesh_of("hexa")
		# B3: orbiter / sniper / splitter + splinter fragments keep the family look
		"orbiter":
			return _solid_mesh_of("octa")
		"sniper":
			return _solid_mesh_of("tetra_down")
		"splitter":
			return _solid_mesh_of("ico")
		"splinter":
			return _solid_mesh_of("tetra")
		# B15: the mine layer keeps the hex family, rust identity
		"miner":
			return _solid_mesh_of("hexa")
		# B15: bearer is a bulky ico, zigzagger a hard-banked octahedron
		"bearer":
			return _solid_mesh_of("ico")
		"zigzagger":
			return _solid_mesh_of("octa")
		# R8 bosses: each new boss keeps its 2-D solid identity on the 3-D handoff
		# (modeled GLB hull when present, platonic fallback otherwise)
		"hydra":
			var hm = _boss_hull_mesh("hydra")
			return hm if hm != null else _solid_mesh_of("hexa")
		"titan":
			var hm = _boss_hull_mesh("titan")
			return hm if hm != null else _solid_mesh_of("tetra_down")
		"prism":
			var hm = _boss_hull_mesh("prism")
			return hm if hm != null else _solid_mesh_of("octa")
		"choir":
			var hm = _boss_hull_mesh("choir")
			if hm != null:
				return hm
			var sd: Dictionary = _star_data()
			return _faceted_mesh(sd["verts"], sd["faces"], [])
		"monolith":
			var hm = _boss_hull_mesh("monolith")
			return hm if hm != null else _solid_mesh_of("tetra")
		"nova":
			# G3.3: stellated-star stand-in (octa core + 6 axis spikes)
			var sd: Dictionary = _star_data()
			return _faceted_mesh(sd["verts"], sd["faces"], [])
		"halo":
			# B14: torus family - a REAL torus; the hole is gameplay, not
			# decoration, so it has to survive the 3-D handoff at full size.
			var td: Dictionary = _torus_data(1.0, 0.34, 44, 8)
			return _faceted_mesh(td["verts"], td["faces"], [])
		"stella":
			# B14: stellated family - true small stellated dodecahedron.
			return _stellated_mesh()
		"boss":
			# Solstice's retired 2-D identity was a chroma DODECA core; the proxy
			# must match or the boss silently changes solid on the 3-D handoff.
			var hm = _boss_hull_mesh("boss")
			return hm if hm != null else _solid_mesh_of("dodeca")
		"bullet", "ebullet":
			# G3.3b: bullets + enemy orbs become real octa heads (the 2-D trail
			# stays as a drawn line under the proxy)
			return _solid_mesh_of("octa")
		"shard":
			return _shard_mesh()
		"drop":
			var dtp = n.get("type")
			return _drop_mesh(str(dtp) if dtp != null else "xp")
		"fuel":
			# S10: boss-weapon fuel cell -> that weapon's sigil glyph (was a
			# generic octa before; the tint already told the weapon, now the
			# SILHOUETTE does too - same motif family as the boss rigs).
			if n != null and "wid" in n:
				return _fuel_sigil_mesh(str(n.get("wid")))
			return _fuel_sigil_mesh("")
		_:
			return _solid_mesh_of("octa")

# per-entity material state (spawn-time colour + hit desat, G3.2 language)
func _ent_mat(n: Node2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var kind := str(_ent_kind.get(n, {}).get("kind", "dart"))
	var base := Color(0.2, 1.0, 0.9)
	var sat := 0.9
	if kind == "dart":
		base = Color.from_hsv(fposmod(0.25 + float(Time.get_ticks_msec()) / 1000.0 * 0.05, 1.0), 0.9, 1.0)
	elif kind == "ship":
		if n.has_method("ship_color"):
			base = n.ship_color()
	elif kind == "merkaba":
		base = Color(0.62, 0.35, 1.0)
	elif kind == "chaser":
		base = Palette.hsv("chaser", 0.07, 0.9, 1.0)  # B9: palette seam
	elif kind == "mine":
		base = Palette.hsv("mine", 0.99, 0.9, 1.0)
	elif kind == "spinner":
		base = Palette.hsv("spinner", 0.75, 0.85, 1.0)
	elif kind == "striker":
		base = Palette.hsv("striker", 0.55, 0.85, 1.0)
	elif kind == "skitter":
		base = Palette.hsv("skitter", 0.45, 0.85, 1.0)
	# B3 family colours: orbiter magenta, sniper alarm red, splitter/splinter amber
	elif kind == "orbiter":
		base = Palette.hsv("orbiter", 0.87, 0.85, 1.0)
	elif kind == "sniper":
		base = Palette.hsv("sniper", 0.99, 0.9, 1.0)
	elif kind == "splitter" or kind == "splinter":
		base = Palette.hsv("splitter", 0.09, 0.9, 1.0)
	# B15 family colours: miner rust-orange (palette-seam aware)
	elif kind == "miner":
		base = Palette.hsv("miner", 0.055, 0.95, 1.0)
	elif kind == "bearer":
		base = Palette.hsv("bearer", 0.52, 0.55, 1.0)
	elif kind == "zigzagger":
		base = Palette.hsv("zigzagger", 0.25, 0.9, 1.0)
	elif kind == "bulwark":
		base = Palette.hsv("bulwark", 0.5917, 0.4, 1.0)
	elif kind == "nova":
		base = Palette.hsv("nova", 0.13, 0.9, 1.0)
	# B14 family colours: halo amber-gold, stella violet (palette-seam aware)
	elif kind == "halo":
		base = Palette.hsv("halo", 0.11, 0.9, 1.0)
	elif kind == "stella":
		base = Palette.hsv("stella", 0.83, 0.85, 1.0)
	elif kind == "dodeca":
		base = Color.from_hsv(fposmod(0.95 + float(Time.get_ticks_msec()) / 1000.0 * 0.04, 1.0), 0.9, 1.0)
	elif kind in ["boss", "aegis", "merkaba", "hydra", "titan", "prism", "choir", "monolith"]:
		if n.has_method("boss_col"):
			base = n.boss_col()
	elif kind == "bullet":
		if n.has_method("color"):
			base = n.color()
	elif kind == "ebullet":
		base = Palette.hsv("ebullet", 0.9667, 0.75)
	elif kind == "shard":
		base = Color(0.45, 0.9, 1.0)
	elif kind == "drop":
		if n.has_method("_color"):
			base = n._color()
	# B6: elite tint (armored ember / champion gold) — kind is set by main
	# BEFORE add_world, because the proxy material bakes at registration.
	base = Game.elite_tint(base, str(n.get("elite_kind")) if n != null else "", str(n.get_meta("elite_affix", "")) if n != null else "")
	# G3.2b: emission was 1.6x full albedo + bloom = every facet fused into one
	# glowing square. Albedo carries the colour, emission is just seasoning.
	mat.albedo_color = base * 0.55
	mat.emission_enabled = true
	mat.emission = base * 0.3
	mat.emission_energy_multiplier = 0.5
	mat.roughness = 0.55
	mat.metallic = 0.1
	# Hull detail skin (2026-12-14): neutral grayscale map multiplies the palette
	# albedo (mean 0.85 -> albedo bumped 0.55 -> 0.65 to hold average brightness)
	# and the Poly Haven rough map varies the facet sheen. Emission untouched.
	if ent_skin != "none" and kind not in ["bullet", "ebullet", "shard", "drop", "fuel"]:
		if _hull_tex == null:
			_hull_tex = load("res://assets/textures/ent_hull_detail_1k.png")
			_hull_rough = load("res://assets/textures/blue_metal_plate_rough_1k.jpg")
		mat.albedo_color = base * 0.65
		mat.albedo_texture = _hull_tex
		mat.roughness_texture = _hull_rough
		mat.roughness = 1.0
	return mat

# G3.2b: two plane-locked directionals replace the old ride-along OmniLight. A
# single point light hopping between entities left most proxies in flat ambient
# and facets unreadable; a fixed warm key + dim cool fill lights every proxy the
# same way no matter who is registered. Both aim at the gameplay plane centre
# from fixed camera-space offsets, so they sweep with camera drift instead of
# sitting out in the arena. Re-derived every frame (cheap: two transforms).
func _ensure_lights() -> void:
	if _key_light == null or not is_instance_valid(_key_light):
		_key_light = DirectionalLight3D.new()
		_key_light.light_color = Color(1.0, 0.88, 0.72)
		_key_light.light_energy = 2.4
		_key_light.shadow_enabled = false
		add_child(_key_light)
	if _fill_light == null or not is_instance_valid(_fill_light):
		_fill_light = DirectionalLight3D.new()
		_fill_light.light_color = Color(0.45, 0.62, 1.0)
		_fill_light.light_energy = 0.8
		_fill_light.shadow_enabled = false
		add_child(_fill_light)
	# aim point = centre of the gameplay plane, straight in front of the camera
	var c: Vector2 = Game.CENTER
	if is_instance_valid(cam2d):
		c = cam2d.position + cam2d.offset
	var aim := arena_to_world(c)
	_key_light.position = aim + cam.basis * Vector3(1.6, 2.0, -0.8)
	_fill_light.position = aim + cam.basis * Vector3(-1.8, -0.8, -1.0)
	# DirectionalLight3D shines along its local -Z; look_at orients that axis
	_key_light.look_at_from_position(_key_light.position, aim, Vector3.UP)
	_fill_light.look_at_from_position(_fill_light.position, aim, Vector3.UP)

# G3.5 (revised): build the arena edge once (lazy; per-frame sync).
# Local space = arena pixels, origin at arena centre, +z toward the camera.
# One additive gradient quad at z=-2 glows at the boundary and fades both
# ways - LIGHT, not drawn lines (standing "no lines" order, G2.0): no grid,
# no rim line, no brackets. The 2-D veils outside finish the read.
func _ensure_arena_rim() -> void:
	if _arena_rim != null and is_instance_valid(_arena_rim):
		return
	_arena_rim = Node3D.new()
	_arena_rim.name = "ArenaRim"
	add_child(_arena_rim)
	var hw := float(Game.WIDTH) * 0.5
	var hh := float(Game.HEIGHT) * 0.5
	# G3.5 revised (standing "no lines" order, G2.0): the arena edge is LIGHT,
	# not drawn lines. One additive gradient quad glows at the boundary and
	# fades both ways - no grid, no rim line, no corner brackets. The 2-D veils
	# outside finish the read as "space falls away from the field".
	var go := 30.0
	var gq := QuadMesh.new()
	gq.size = Vector2(hw * 2.0 + go * 2.0, hh * 2.0 + go * 2.0)
	var gmi := MeshInstance3D.new()
	gmi.mesh = gq
	gmi.position = Vector3(0.0, 0.0, -2.0)
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = load("res://arena_glow.gdshader")
	_glow_mat.set_shader_parameter("quad_size", gq.size)
	_glow_mat.set_shader_parameter("arena_size", Vector2(hw * 2.0, hh * 2.0))
	gmi.material_override = _glow_mat
	_arena_rim.add_child(gmi)

# G3.5: per-frame — ride the glow on the camera-locked plane (same anchor as
# entity proxies) and breathe it. Cheap: one transform + one uniform.
# P1: arena floor slab + grid, laid on y=0 under a rig scaled by FLOOR_S.
func _update_p1_floor() -> void:
	if _p1_rig == null or not is_instance_valid(_p1_rig):
		_p1_rig = Node3D.new()
		_p1_rig.name = "P1Floor"
		add_child(_p1_rig)
		_build_p1_floor()
		_build_play_border()
	_p1_rig.global_transform = Transform3D(
			Basis(Vector3.RIGHT, -Vector3.FORWARD, Vector3.UP).scaled(Vector3.ONE * FLOOR_S),
			Vector3.ZERO)
	if _p1_sky == null:
		_build_p1_sky()

# P1 sky: the fixed arena camera looks DOWN at the floor, so the drifting-cam
# star cloud (all at -Z) and nebula billboards were entirely out of frame -
# the sky read as flat env colour since the 3-D switch. Fix: a camera-hugging
# dome carrying the region's baked nebula, plus a spherical star shell, both
# built once when mode_3d first runs. The 2-D escape hatch keeps the old set.
func _build_p1_sky() -> void:
	_p1_sky = Node3D.new()
	_p1_sky.name = "P1Sky"
	add_child(_p1_sky)
	# dome: big inverted-feel sphere (cull off), opaque, drawn first as backdrop
	var sm := SphereMesh.new()
	sm.radius = 380.0
	sm.height = 760.0
	sm.radial_segments = 64
	sm.rings = 32
	var di := MeshInstance3D.new()
	di.mesh = sm
	di.name = "P1Dome"
	_p1_dome_mat = StandardMaterial3D.new()
	_p1_dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_p1_dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# depth test ON: the dome is the FARTHEST thing in the scene (r=380), so it
	# occludes nothing and the star shell (r=340) always passes in front of it.
	# (no_depth_test here made the dome paint OVER the stars whenever the
	# renderer sorted the dome second - opaque sort ties at equal distance.)
	_p1_dome_mat.albedo_color = Color(1.05, 1.08, 1.18)
	di.material_override = _p1_dome_mat
	# drawn before everything else: negative render priority puts it behind the
	# floor, entities and old -Z billboards without any transparency sorting
	_p1_dome_mat.render_priority = -10
	_p1_sky.add_child(di)
	_p1_dome_mi = di
	# N3: stars live under their own rig so dome and field can counter-rotate
	var rig := Node3D.new()
	rig.name = "P1StarRig"
	_p1_sky.add_child(rig)
	_p1_star_rig = rig
	# star shell: same palette quads as the 2-D field, but distributed on a
	# sphere just inside the dome so they always sit in the camera's frustum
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
		mmi.name = "P1Stars%d" % ci
		mmi.multimesh = mm
		mmi.material_override = mat
		mat.render_priority = -9
		rig.add_child(mmi)
		var xf := Transform3D()
		for i in STAR_N:
			# uniform direction on the sphere, radius 340 (inside the dome)
			var cz := randf_range(-1.0, 1.0)
			var th := randf() * TAU
			var sr := sqrt(1.0 - cz * cz)
			var dir := Vector3(sr * cos(th), sr * sin(th), cz)
			var s := randf_range(0.5, 1.5)
			# face the shell centre (camera side) so quads never show edge-on
			var look := -dir
			var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
			var b := Basis()
			b.z = look.normalized()
			b.x = b.y.cross(b.z).normalized()
			b.y = b.z.cross(b.x)
			xf.origin = dir * 340.0
			xf.basis = b.scaled(Vector3(s, s, s))
			mm.set_instance_transform(i, xf)
			_tw_data.append({"mmi": mmi, "i": i, "pos": xf.origin, "b": b,
					"s": s, "ph": randf() * TAU, "spd": randf_range(1.5, 4.0)})
	_build_sky_extras()
	_build_region_props()
	_build_world_dust()
	# region crossfade drives the dome texture like the old billboards
	if region_idx >= 0:
		_apply(region_idx)

# N3 (living skies): per-frame sky animation, called from _process while
# mode_3d is on. Dome drifts one way, the star rig the other (parallax),
# dome brightness breathes on a slow sine and flares on the region-change
# pulse, the twinkle window keeps re-phasing stars, and the active sky
# family (aurora / pulsar) animates. Purely cosmetic; guard-first.
func _animate_sky(delta: float) -> void:
	_p1_dome_mi.rotate_y(delta * 0.006)
	var br := 1.0 + 0.05 * sin(t * 0.23) + pulse * 0.18
	var base_dome := Color(1.05, 1.08, 1.18) * br
	# S2 #28: wormhole tint on the dome (neutral Color.WHITE at warp 0)
	var wt := warp_bg_tint(region_idx if region_idx >= 0 else 0, warp)
	var tinted_dome := Color(base_dome.r * wt.r, base_dome.g * wt.g, base_dome.b * wt.b)
	_p1_dome_mat.albedo_color = base_dome.lerp(tinted_dome, 0.65)
	if _p1_star_rig != null:
		_p1_star_rig.rotate_y(-delta * 0.0035)
	_twinkle_tick()
	for a in _auroras:
		if not a.mi.visible:
			continue
		a.mi.rotate_y(delta * a.spd)
		a.mat.albedo_color = Color(a.mat.albedo_color, clampf(
				0.16 + 0.10 * sin(t * 0.7 + a.ph), 0.0, 0.4))
	if _pulsar.has("core") and _pulsar.core.visible:
		var fl := pow(maxf(0.0, sin(t * 1.9)), 24.0)
		(_pulsar.cmat as StandardMaterial3D).albedo_color = Color(1, 1, 1,
				clampf(0.25 + 0.75 * fl, 0.0, 1.0))
		_pulsar.beam_mat.albedo_color = Color(_pulsar.beam_mat.albedo_color,
				clampf(0.55 * fl, 0.0, 1.0))
	# N3 v2: crystal field drift + ion storm sheet sway/pulse
	for cr in _crystals:
		if not cr.mi.visible:
			continue
		var cph: float = cr.ph
		cr.mi.position = cr.base + Vector3(0.0, sin(t * 0.42 + cph) * 0.6, 0.0)
		cr.mi.rotate_y(delta * cr.spd)
		var cc: Color = cr.mat.albedo_color
		cc.a = clampf(0.72 + 0.22 * sin(t * 0.9 + cph), 0.25, 1.0)
		cr.mat.albedo_color = cc
	for io in _ion:
		if not io.mi.visible:
			continue
		var iph: float = io.ph
		io.mi.position = io.base + Vector3(sin(t * 0.5 + iph) * 1.8, 0.0, 0.0)
		io.mi.rotate_z(delta * io.spd)
		var ic: Color = io.mat.albedo_color
		ic.a = clampf(0.42 + 0.30 * sin(t * 1.4 + iph), 0.06, 0.85)
		io.mat.albedo_color = ic

# Sliding-window twinkle: re-phase TW_N stars per frame so every star in
# the shell gets a fresh scale within ~0.3 s. Basis/scale stored at build
# time; the sine is per-star phase + speed.
func _twinkle_tick() -> void:
	var n := _tw_data.size()
	if n == 0:
		return
	for k in TW_N:
		var sd: Dictionary = _tw_data[_tw_i]
		_tw_i = (_tw_i + 1) % n
		var s: float = sd.s * (1.0 + 0.45 * sin(t * sd.spd + sd.ph))
		(sd.mmi.multimesh as MultiMesh).set_instance_transform(sd.i,
				Transform3D((sd.b as Basis).scaled(Vector3.ONE * s), sd.pos))

# N3: sky extras - four aurora curtains high on the dome and a pulsar
# beacon. Built once with the sky (both start hidden); _apply() shows the
# region's family and tints it from the palette.
func _build_sky_extras() -> void:
	for i in 4:
		var th := TAU * float(i) / 4.0 + 0.7
		var el := 0.5
		var dir := Vector3(cos(th) * cos(el), sin(el), sin(th) * cos(el))
		var qm := QuadMesh.new()
		qm.size = Vector2(16.0, 60.0)
		var mi := MeshInstance3D.new()
		mi.name = "Aurora%d" % i
		mi.mesh = qm
		mi.position = dir * 300.0
		var b := Basis()
		b.z = (-dir).normalized()
		b.x = b.y.cross(b.z).normalized()
		b.y = b.z.cross(b.x)
		mi.basis = b
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_texture = _aurora_tex()
		mat.render_priority = -8
		mi.material_override = mat
		mi.visible = false
		_p1_sky.add_child(mi)
		_auroras.append({"mi": mi, "mat": mat, "ph": float(i) * 1.7,
				"spd": 0.05 + 0.02 * i})
	# pulsar: white-hot core plus one long beam quad through it
	var core := MeshInstance3D.new()
	core.name = "PulsarCore"
	var pm := SphereMesh.new()
	pm.radius = 3.0
	pm.height = 6.0
	core.mesh = pm
	core.position = Vector3(0.55, 0.72, -0.42).normalized() * 310.0
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.render_priority = -8
	core.material_override = cmat
	core.visible = false
	_p1_sky.add_child(core)
	var beam := MeshInstance3D.new()
	beam.name = "PulsarBeam"
	var bm := QuadMesh.new()
	bm.size = Vector2(2.5, 120.0)
	beam.mesh = bm
	beam.position = core.position
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.render_priority = -8
	beam.material_override = bmat
	beam.visible = false
	_p1_sky.add_child(beam)
	_pulsar = {"core": core, "cmat": cmat, "beam": beam, "beam_mat": bmat}
	# N3 v2: crystal field - faceted shards floating in the far sky
	for i in 7:
		var th := TAU * float(i) / 7.0
		var dir := Vector3(cos(th), 0.12 * sin(float(i) * 1.7), sin(th)).normalized()
		var cm := MeshInstance3D.new()
		cm.name = "Crystal%d" % i
		var pmesh := PrismMesh.new()
		pmesh.left_to_right = 0.28
		pmesh.size = Vector3(3.0, 14.0 + float(i % 3) * 4.0, 3.0)
		cm.mesh = pmesh
		cm.position = dir * (300.0 + float(i % 2) * 18.0)
		cm.rotation = Vector3(0.25 * sin(float(i)), th, 0.35 * cos(float(i) * 2.1))
		var cmat2 := StandardMaterial3D.new()
		cmat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat2.cull_mode = BaseMaterial3D.CULL_DISABLED
		cmat2.albedo_color = Color(0.55, 0.80, 1.0, 0.82)
		cmat2.emission_enabled = true
		cmat2.emission = Color(0.55, 0.80, 1.0)
		cmat2.render_priority = -8
		cm.material_override = cmat2
		cm.visible = false
		_p1_sky.add_child(cm)
		_crystals.append({"mi": cm, "mat": cmat2, "base": cm.position,
				"ph": float(i) * 1.3, "spd": 0.18 + 0.05 * float(i % 3)})
	# N3 v2: ion storm - wide additive plasma sheets drifting across the sky
	for i in 5:
		var th2 := -0.9 + float(i) * 0.45
		var dir2 := Vector3(cos(th2) * 0.75, 0.42 + 0.12 * float(i % 2), sin(th2) * 0.75).normalized()
		var qm2 := QuadMesh.new()
		qm2.size = Vector2(86.0, 5.5)
		var im := MeshInstance3D.new()
		im.name = "IonSheet%d" % i
		im.mesh = qm2
		im.position = dir2 * 286.0
		var ib := Basis()
		ib.z = (-dir2).normalized()
		ib.x = ib.y.cross(ib.z).normalized()
		ib.y = ib.z.cross(ib.x)
		im.basis = ib
		im.rotate_z(0.35 * sin(float(i) * 1.9))
		var imat := StandardMaterial3D.new()
		imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		imat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		imat.cull_mode = BaseMaterial3D.CULL_DISABLED
		imat.albedo_texture = _aurora_tex()
		imat.albedo_color = Color(0.60, 0.40, 1.0, 0.55)
		imat.emission_enabled = true
		imat.emission = Color(0.60, 0.40, 1.0)
		imat.render_priority = -8
		im.material_override = imat
		im.visible = false
		_p1_sky.add_child(im)
		_ion.append({"mi": im, "mat": imat, "base": im.position,
				"ph": float(i) * 1.1, "spd": 0.22 + 0.04 * float(i % 3)})

# Soft vertical gradient for the aurora curtains: fades in at the top,
# brightest mid-curtain, gone at the bottom edge.
func _aurora_tex() -> ImageTexture:
	var img := Image.create(2, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		var v := float(y) / 47.0
		var a := clampf(1.0 - absf(v - 0.45) * 2.2, 0.0, 1.0)
		img.set_pixel(0, y, Color(1, 1, 1, a))
		img.set_pixel(1, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

# 3-D world detail (2026-12-17): slow additive dust motes drifting above the
# deck. Pure scenery, deterministic in sim time; hidden in wireframe.
func _build_world_dust() -> void:
	if _dust_mmi != null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = DUST_N
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	mm.mesh = qm
	_dust_mmi = MultiMeshInstance3D.new()
	_dust_mmi.name = "WorldDust"
	_dust_mmi.multimesh = mm
	_dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_dust_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dust_mat.billboard_keep_scale = true
	_dust_mat.albedo_texture = _disc_fade_tex()
	_dust_mat.albedo_color = Color(0.55, 0.75, 1.0, 1.0)
	_dust_mmi.material_override = _dust_mat
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261218
	for i in DUST_N:
		var base := Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(0.12, 1.6),
				rng.randf_range(-4.4, 2.2))
		var s := rng.randf_range(0.025, 0.075)
		_dust_data.append({"base": base, "s": s, "ph": rng.randf() * TAU,
				"spd": rng.randf_range(0.35, 1.1), "amp": rng.randf_range(0.15, 0.5)})
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), base))
	add_child(_dust_mmi)
	if region_idx >= 0:
		var dc: Color = Background.REGIONS[region_idx]["col_b"]
		_dust_mat.albedo_color = dc.lerp(Color.WHITE, 0.35)

# Pure transform for one dust mote at sim time t_s (test seam).
func dust_mote_xf(t_s: float, d: Dictionary) -> Transform3D:
	var base: Vector3 = d["base"]
	var ph: float = d["ph"]
	var spd: float = d["spd"]
	var amp: float = d["amp"]
	var pos := base + Vector3(sin(t_s * spd + ph) * amp,
			cos(t_s * spd * 0.7 + ph) * amp * 0.5,
			sin(t_s * spd * 0.55 + ph * 1.7) * amp * 0.6)
	var tw := 0.55 + 0.45 * sin(t_s * spd * 1.3 + ph * 2.0)
	return Transform3D(Basis().scaled(Vector3.ONE * float(d["s"]) * tw), pos)

func _animate_world_dust() -> void:
	if _dust_mmi == null or not _dust_mmi.visible:
		return
	var mm: MultiMesh = _dust_mmi.multimesh
	for i in _dust_data.size():
		mm.set_instance_transform(i, dust_mote_xf(t, _dust_data[i]))

# 3-D world detail: multiplicative depth shade over the deck - bright near the
# camera (bottom of the view), darker and cooler toward the far cut edge.
func _deck_shade_tex() -> ImageTexture:
	var W := 4
	var H := 64
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var far := Color(0.40, 0.45, 0.58)
	var near := Color(1.0, 1.0, 1.0)
	for y in H:
		var k := float(y) / float(H - 1)
		var c := far.lerp(near, k * k)
		for x in W:
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	return ImageTexture.create_from_image(img)

# --- Hybrid play-bounds wall (2026-12-13): faint static trapezoid line that
# flares where the ship bumps the invisible clamp. Edge indices: 0=top,
# 1=bottom, 2=left slant, 3=right slant. Children of _p1_rig, so coords are
# arena px in rig space: lx = -(arena_x - cx), ly = cy - arena_y. Corners
# derive from Game.PLAY_* so the drawn line IS the collision trapezoid.
const BORDER_W := 12.0        # strip width (arena px)
const BORDER_BASE_A := 0.18   # idle line alpha (additive blend)
const BORDER_FLARE_K := 2.6   # extra emission at full flare
var _border_mats: Array = []
var _border_flare: Array = [0.0, 0.0, 0.0, 0.0]
var _border_col := Color(0.16, 0.62, 0.85)

func _build_play_border() -> void:
	if _border_mats.size() == 4:
		return
	var hw_t := float(Game.PLAY_HW_TOP)
	var hw_b := float(Game.PLAY_HW_BOT)
	var yt := float(Game.HEIGHT) * 0.5 - float(Game.PLAY_TOP)
	var yb := float(Game.HEIGHT) * 0.5 - float(Game.PLAY_BOTTOM)
	var tl := Vector2(hw_t, yt)
	var tr := Vector2(-hw_t, yt)
	var bl := Vector2(hw_b, yb)
	var br := Vector2(-hw_b, yb)
	for e in [[tl, tr], [bl, br], [tl, bl], [tr, br]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var d := b - a
		var qmi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		# +2*BORDER_W overlap so corners close without seams
		qm.size = Vector2(d.length() + BORDER_W * 2.0, BORDER_W)
		qmi.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.0, 0.0, 0.0, BORDER_BASE_A)
		m.emission_enabled = true
		m.emission = _border_col
		qmi.material_override = m
		var mid := (a + b) * 0.5
		# local z * FLOOR_S: 3.0 -> 0.03 world above the deck (0.03 local = 0.0003
		# world z-fought the slab straight out of the depth buffer)
		qmi.position = Vector3(mid.x, mid.y, 3.0)
		qmi.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(d.angle()))
		_p1_rig.add_child(qmi)
		_border_mats.append(m)

func border_hit(idx: int) -> void:
	if idx >= 0 and idx < _border_flare.size():
		_border_flare[idx] = 1.0

func _refresh_border_mats() -> void:
	for i in _border_mats.size():
		# idle shimmer + flare: emission scales the additive line's brightness
		var k: float = 1.0 + float(_border_flare[i]) * BORDER_FLARE_K
		k += 0.15 * (0.5 + 0.5 * sin(t * 1.9 + float(i) * 1.7))
		(_border_mats[i] as StandardMaterial3D).emission = _border_col * k

func _build_p1_floor() -> void:
	var w := float(Game.WIDTH)
	var h := float(Game.HEIGHT)
	var hw := w * 0.5
	var hh := h * 0.5
	# deck span (2026-12-13 #3): arena y = -FAR_EXT .. HEIGHT+NEAR_EXT (now
	# 144 .. 784 - FAR_EXT is NEGATIVE, the far edge cuts into the arena).
	# Rig-local y = arena_y inverted (arena-down -> local -y), so the slab's
	# centre sits at (FAR-NEAR)/2 and its height is h + FAR + NEAR. Grid phase
	# (24 mod 64) is carried by y0 = -360-ext_n, so ext_n must stay a multiple
	# of 64; with ext_n=64 the far end (local 216) also lands on a line.
	var ext_f := float(Game.FLOOR_FAR_EXT)
	var ext_n := float(Game.FLOOR_NEAR_EXT)
	var h2 := h + ext_f + ext_n
	var ycen := (ext_f - ext_n) * 0.5
	# dark slab: catches the key/fill lights so the arena reads as a surface
	var qmi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w + 2.0 * FLOOR_WING_PX, h2)
	qmi.mesh = qm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.012, 0.022, 0.05)
	fm.roughness = 0.85
	fm.metallic = 0.1
	fm.emission_enabled = true
	fm.emission = Color(0.02, 0.05, 0.09)
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# N4: skin + tint moved into _apply_floor_theme() so region changes can
	# swap the deck live (FLOOR_THEMES table per region; the floor_skin override
	# still forces one skin everywhere). The tile scale stays here: one tile
	# every 256 arena px, identical for every skin.
	fm.uv1_scale = Vector3((w + 2.0 * FLOOR_WING_PX) / 256.0, h2 / 256.0, 1.0)
	_floor_mat = fm
	_apply_floor_theme(region_idx)
	qmi.material_override = fm
	qmi.position = Vector3(0.0, ycen, -0.01)
	_p1_rig.add_child(qmi)
	# 3-D world detail (2026-12-17): multiplicative depth shade over the deck.
	# Drawn before the other transparent layers so glow, border and dust stay
	# bright on top of it.
	var sq := MeshInstance3D.new()
	sq.name = "DeckShade"
	var sqm := QuadMesh.new()
	sqm.size = Vector2(w + 2.0 * FLOOR_WING_PX, h2)
	sq.mesh = sqm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_texture = _deck_shade_tex()
	sm.render_priority = -12
	sq.material_override = sm
	sq.position = Vector3(0.0, ycen, 1.0)
	_p1_rig.add_child(sq)
	_deck_shade_mi = sq
	# 2026-12-13 #4: the additive 64-px grid layer is GONE (user ask) - the
	# textured slab alone carries the deck. The old grid block (SurfaceTool
	# LINES + additive material) was deleted here.

# N4: per-region deck theme - swaps the skin maps + region-tinted albedo on the
# existing slab material (no rebuild). Called from _build_p1_floor and _apply.
func _apply_floor_theme(idx: int) -> void:
	if _floor_mat == null:
		return
	var skin := floor_theme_for(idx)
	if skin == "none":
		_floor_mat.albedo_texture = null
		_floor_mat.roughness_texture = null
		_floor_mat.normal_enabled = false
		_floor_mat.albedo_color = Color(0.012, 0.022, 0.05)
		_floor_mat.emission = Color(0.02, 0.05, 0.09)
		return
	# N4 v2: code-generated procedural families (no binary asset)
	if FLOOR_PROC_THEMES.has(skin):
		_floor_mat.albedo_texture = _proc_floor_map(skin)
		var pidx := maxi(idx, 0) % Background.REGIONS.size()
		var pcb: Color = Background.REGIONS[pidx]["col_b"]
		_floor_mat.albedo_color = FLOOR_TINT_BASE.lerp(pcb, 0.35)
		_floor_mat.roughness = 1.0
		_floor_mat.roughness_texture = null
		_floor_mat.normal_enabled = false
		_floor_mat.normal_texture = null
		_floor_mat.emission = Color(0.03, 0.06, 0.10)
		_floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_floor_mat.uv1_offset = Vector3(floor_uv_off, 0.0, 0.0)
		return
	var p := "res://assets/textures/%s_" % skin
	_floor_mat.albedo_texture = load(p + "diff_1k.jpg")
	# the region palette bleeds onto the plate (albedo is a tint multiplier),
	# so each region's deck reads in its own key without any new textures
	var tidx := maxi(idx, 0) % Background.REGIONS.size()
	var cb: Color = Background.REGIONS[tidx]["col_b"]
	_floor_mat.albedo_color = FLOOR_TINT_BASE.lerp(cb, 0.35)
	_floor_mat.roughness = 1.0
	_floor_mat.roughness_texture = load(p + "rough_1k.jpg")
	_floor_mat.normal_enabled = true
	_floor_mat.normal_texture = load(p + "nor_gl_1k.jpg")
	_floor_mat.emission = Color(0.03, 0.06, 0.10)
	# UN_SHADED on purpose: the floor rig basis is a mirror (det -1), so lit
	# normals point away from the camera and the slab rendered black. Flat
	# shading matches the game's neon look anyway (grid/stars are unshaded);
	# the nor/rough maps stay assigned for a future lit rework.
	_floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# a fresh theme must not reset the slide
	_floor_mat.uv1_offset = Vector3(floor_uv_off, 0.0, 0.0)

# N4 v2: generated albedo map for a procedural family. Cached lazily per
# family; headless-safe (plain Image loop, no viewport reads). The deck is
# unshaded, so no roughness/normal maps are generated.
func _proc_floor_map(skin: String) -> ImageTexture:
	if _proc_floor_tex.has(skin):
		return _proc_floor_tex[skin]
	var W := 128
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	for y in W:
		for x in W:
			var v := 0.5
			var col := Color(1, 1, 1)
			if skin == "circuit_plate":
				# dark plate + glowing trace grid + solder pads
				var gx := x % 32
				var gy := y % 32
				var trace: float = 0.92 if (gx < 2 or gy < 2 or gx == 16 or gy == 16) else 0.38
				var padx := float(gx) - 16.0
				var pady := float(gy) - 16.0
				if padx * padx + pady * pady < 20.0:
					trace = 0.96
				if (gx > 8 and gx < 12 and gy > 2 and gy < 16) or (gy > 20 and gy < 24 and gx > 16 and gx < 30):
					trace = 0.86
				v = trace + 0.03 * sin(float(x + y) * 0.4)
				col = Color(v * 0.92, v, v * 0.96)
			elif skin == "hex_basalt":
				var row := int(y / 28)
				var offx := 16.0 if row % 2 == 0 else 0.0
				var hx := fposmod(float(x) + offx, 32.0) - 16.0
				var hy := float(y % 28) - 14.0
				var hd := maxf(absf(hx) * 0.866 + absf(hy) * 0.5, absf(hy))
				v = 0.80 if hd > 12.2 else 0.40 + 0.08 * sin(float(x) * 0.21 + float(y) * 0.17)
				col = Color(v * 1.02, v * 0.98, v * 0.92)
			else:  # ion_ice
				# frozen crystalline veins with dark fracture seams
				var n := sin(float(x) * 0.19 + sin(float(y) * 0.11) * 2.0) * cos(float(y) * 0.17 + sin(float(x) * 0.07) * 1.6)
				v = 0.55 + 0.34 * absf(n)
				if absf(n) < 0.09:
					v = 0.25
				v += 0.04 * sin(float(x + y * 2) * 0.33)
				col = Color(v * 0.86, v * 0.96, v * 1.04)
			img.set_pixel(x, y, Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0), 1.0))
	var out := ImageTexture.create_from_image(img)
	_proc_floor_tex[skin] = out
	return out

# N4: which skin a region wears - the floor_skin override wins, else the table.
func floor_theme_for(idx: int) -> String:
	if floor_skin != "":
		return floor_skin
	return FLOOR_THEMES[maxi(idx, 0) % FLOOR_THEMES.size()]

# N4: main feeds the current wall sweep speed (px/s) every fixed step, then
# steps the integrator. Eased per step (~0.25 s time constant) so wall
# spawn/despawn doesn't jerk the deck. Walls sweep arena -x, which the mirrored
# arena->world mapping renders as world +x, so the uv offset must DECREASE for
# the texture to slide with the wall.
func set_floor_flow(px_per_s: float) -> void:
	floor_flow_target = px_per_s

func step_floor_flow() -> void:
	floor_flow = lerpf(floor_flow, floor_flow_target + FLOOR_AMBIENT_FLOW, FLOOR_STEP * 4.0)
	floor_uv_off = fposmod(floor_uv_off - floor_flow * FLOOR_STEP / FLOOR_TILE_PX, 1.0)
	if _floor_mat != null:
		_floor_mat.uv1_offset = Vector3(floor_uv_off, 0.0, 0.0)

func _update_arena_rim() -> void:
	# 2026-12-13: the 3-D corner posts are GONE. The rim's additive quad was
	# read as four glowing corner posts floating on the open deck (user
	# annotation, circled all four). P1 has no rim at all now - the cut deck
	# edges against the dome/starfield do the boundary work.
	if mode_3d:
		if is_instance_valid(_arena_rim):
			_arena_rim.hide()
		return
	_ensure_arena_rim()
	if cam == null:
		return
	var c: Vector2 = Game.CENTER
	if is_instance_valid(cam2d):
		c = cam2d.position + cam2d.offset
	var s := _px2u
	if mode_3d:
		# P1: the rim lies FLAT on the arena floor as a boundary glow - local
		# XY -> floor XZ, normal -> up.
		_arena_rim.global_transform = Transform3D(
				Basis(Vector3.RIGHT, -Vector3.FORWARD, Vector3.UP).scaled(Vector3.ONE * FLOOR_S),
				Vector3(0.0, 0.02, 0.0))
		if _glow_mat != null:
			# P6: kill heat rides on top of the idle breathing (shader maps
			# 0.42 + 0.16*pulse; >1 = the rim visibly flares, then cools)
			_glow_mat.set_shader_parameter("pulse", clampf(0.5 + 0.5 * sin(t * 1.7) + rim_heat * 1.6, 0.0, 4.0))
		return
	_arena_rim.global_transform = Transform3D(
			cam.basis.scaled(Vector3(s, s, s)), arena_to_world(c))
	if _glow_mat != null:
		_glow_mat.set_shader_parameter("pulse", clampf(0.5 + 0.5 * sin(t * 1.7) + rim_heat * 1.6, 0.0, 4.0))

# --- G3.4: dynamic explosion lights ------------------------------------------
# A pooled OmniLight3D (this build has no PointLight3D) that briefly lights the
# REAL solids around an explosion: enemy kills, boss phase turns / death, lost
# lives, the crash itself. Every light lives in the tree from the first use on
# (idle ones at energy 0) so the forward+ light list never resizes and nothing
# recompiles. While alive a light is re-positioned each frame through
# arena_to_world and pushed toward the camera, so it lights front-facing
# facets instead of sitting inside the solid (inverse-square: at proxy scale
# ~0.1 units the energies are tiny - tuned for close-range pops).
const FLASH_POOL := 6
var _flash_lights: Array = []   # OmniLight3D, parallel to _flash_state
var _flash_pools: Array = []    # MeshInstance3D floor light pools, parallel to lights
var _flash_pool_mats: Array = []  # per-pool additive StandardMaterial3D
var _flash_state: Array = []    # {t, life, peak, at: Vector2, zoff, rng: float}

func _ensure_flash_pool() -> void:
	if not _flash_lights.is_empty():
		return
	var disc := _disc_fade_tex()
	for i in FLASH_POOL:
		var L := OmniLight3D.new()
		L.shadow_enabled = false
		L.visible = false
		L.light_energy = 0.0
		add_child(L)
		_flash_lights.append(L)
		# 3-D world detail: the deck is unshaded, so the omni light never lights
		# it. A matching additive pool on the floor shows the light splashing down.
		var qp := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE
		qp.mesh = qm
		qp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.albedo_texture = disc
		pm.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
		qp.material_override = pm
		qp.visible = false
		add_child(qp)
		_flash_pools.append(qp)
		_flash_pool_mats.append(pm)
		_flash_state.append({"t": 0.0, "life": 1.0, "peak": 0.0, "at": Vector2.ZERO,
				"zoff": 0.3, "rng": 0.65})

# One-shot flash at arena px `at`: `energy` peak, `life` seconds of decay,
# `rng` = omni range in world units (small = intimate pop, big = boss-scale).
func flash_light(at: Vector2, col: Color, energy: float, life: float = 0.35, rng: float = 0.65) -> void:
	if wireframe:
		return
	_ensure_flash_pool()
	var idx := -1
	var worst := 1e9
	for i in FLASH_POOL:
		if float(_flash_state[i]["t"]) <= 0.0:
			idx = i
			break
		if float(_flash_state[i]["t"]) < worst:
			worst = float(_flash_state[i]["t"])
			idx = i
	var L: OmniLight3D = _flash_lights[idx]
	L.light_color = col
	L.omni_range = rng
	# hold the light a little in front of the plane (toward the camera) so it
	# never sits inside the solid it is lighting
	_flash_state[idx] = {"t": life, "life": life, "peak": energy, "at": at,
			"zoff": rng * 0.3 + 0.15, "rng": rng}
	L.visible = true
	L.light_energy = energy

func _sync_flash_lights(delta: float) -> void:
	if _flash_lights.is_empty():
		return
	for i in FLASH_POOL:
		var st: Dictionary = _flash_state[i]
		if float(st["t"]) <= 0.0:
			continue
		st["t"] = float(st["t"]) - delta
		var L: OmniLight3D = _flash_lights[i]
		var pool: MeshInstance3D = _flash_pools[i]
		if float(st["t"]) <= 0.0:
			L.light_energy = 0.0
			L.visible = false
			pool.visible = false
			continue
		var k := float(st["t"]) / float(st["life"])
		# quick pop, then a smooth decay (pow keeps it bright for most of the life)
		var pop := pow(k, 0.75)
		L.light_energy = float(st["peak"]) * pop
		L.global_position = arena_to_world(st["at"]) + cam.basis * Vector3(0.0, 0.0, float(st["zoff"]))
		if mode_3d and not wireframe:
			var d := clampf(float(st["rng"]) * 2.0 + 0.2, 0.8, 4.5)
			pool.global_position = arena_to_world(st["at"]) + Vector3(0.0, 0.02, 0.0)
			pool.basis = Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * d)
			var fc: Color = L.light_color
			var e := clampf(float(st["peak"]) * 1.1, 0.06, 1.0) * pop
			(_flash_pool_mats[i] as StandardMaterial3D).albedo_color = Color(fc.r * e, fc.g * e, fc.b * e, 1.0)
			pool.visible = true
		else:
			pool.visible = false

# Pure ground-shadow size + alpha for an entity's air height (world units).
func shadow_shape(air_h_world: float) -> Vector2:
	var k := clampf(air_h_world / SHADOW_FADE_H, 0.0, 1.0)
	return Vector2(lerpf(1.0, SHADOW_MIN_SCALE, k), lerpf(SHADOW_BASE_ALPHA, SHADOW_MIN_ALPHA, k))

func _shadow_ok(kind: String, px: float) -> bool:
	if not mode_3d:
		return false
	if kind in SHADOW_BIG_KINDS:
		return true
	return kind in SHADOW_ENEMY_KINDS and px >= SHADOW_MIN_PX

# Unique mesh vertices (proxy local space) used to build the shadow outline.
func shadow_mesh_verts(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mesh == null:
		return out
	var seen := {}
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() >= 3:
			for j in idx:
				if not seen.has(v[j]):
					seen[v[j]] = true
					out.append(v[j])
		else:
			for p in v:
				if not seen.has(p):
					seen[p] = true
					out.append(p)
	return out

func _hull_cross(o: Vector2, a: Vector2, b: Vector2) -> float:
	return (a - o).cross(b - o)

# Pure shadow outline: convex hull of the mesh vertices under `xf` (the proxy
# basis: live rotation * scale), flattened onto the deck (world XZ). `origin_y`
# is the proxy centre height above the deck; each vertex leans toward the
# camera (world -Z) by SHADOW_LEAN * height, so taller shapes cast a longer
# shadow that peeks below the hull. Returns the hull in CCW order, capped to
# SHADOW_HULL_MAX points for the shader; empty when it has no area.
func shadow_hull(verts: PackedVector3Array, xf: Basis, origin_y: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for v in verts:
		var w: Vector3 = xf * v
		var h: float = maxf(0.0, origin_y + w.y)
		pts.append(Vector2(w.x, w.z - SHADOW_LEAN * h))
	var n := pts.size()
	if n < 3:
		return PackedVector2Array()
	var arr := Array(pts)
	arr.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		if absf(a.x - b.x) > 0.00001:
			return a.x < b.x
		return a.y < b.y)
	var lower: Array = []
	for i in n:
		var p: Vector2 = arr[i]
		while lower.size() >= 2 and _hull_cross(lower[lower.size() - 2], lower[lower.size() - 1], p) <= 0.0:
			lower.pop_back()
		lower.append(p)
	var upper: Array = []
	for i in range(n - 1, -1, -1):
		var p: Vector2 = arr[i]
		while upper.size() >= 2 and _hull_cross(upper[upper.size() - 2], upper[upper.size() - 1], p) <= 0.0:
			upper.pop_back()
		upper.append(p)
	lower.pop_back()
	upper.pop_back()
	var hull := PackedVector2Array()
	for p in lower:
		hull.append(p)
	for p in upper:
		hull.append(p)
	if hull.size() < 3:
		return PackedVector2Array()
	if hull.size() > SHADOW_HULL_MAX:
		var cap := PackedVector2Array()
		var hn := hull.size()
		for i in SHADOW_HULL_MAX:
			cap.append(hull[i * hn / SHADOW_HULL_MAX])
		return cap
	return hull

func _make_shadow(n: Node2D) -> Dictionary:
	if _shadow_shader == null:
		_shadow_shader = Shader.new()
		_shadow_shader.code = SHADOW_SHADER_CODE
	var mi := MeshInstance3D.new()
	mi.name = "EntityShadow"
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = _shadow_shader
	mat.set_shader_parameter("alpha", SHADOW_BASE_ALPHA)
	mat.set_shader_parameter("quad_size", 1.0)
	mat.set_shader_parameter("feather_in", SHADOW_FEATHER_IN)
	mat.set_shader_parameter("feather_out", SHADOW_FEATHER_OUT)
	mat.set_shader_parameter("poly_center", Vector2.ZERO)
	mat.set_shader_parameter("count", 0)
	var zeros := PackedVector2Array()
	zeros.resize(SHADOW_HULL_MAX)
	mat.set_shader_parameter("pts", zeros)
	mi.material_override = mat
	add_child(mi)
	return {"mi": mi, "mat": mat, "mesh_id": 0, "verts": PackedVector3Array(),
			"mid": Vector2.ZERO, "quad": 1.0}

func _drop_shadow(n) -> void:
	var sh = _shadows.get(n)
	if sh == null:
		return
	_shadows.erase(n)
	var mi = sh.get("mi")
	if mi != null and is_instance_valid(mi):
		mi.queue_free()

func _update_entity_shadow(n: Node2D, kind: String, px: float, air: float, mesh: Mesh = null, xf: Basis = Basis(), lift: float = 0.0) -> void:
	if not _shadow_ok(kind, px):
		_drop_shadow(n)
		return
	var sh = _shadows.get(n)
	if sh == null:
		sh = _make_shadow(n)
		_shadows[n] = sh
	var mi: MeshInstance3D = sh["mi"]
	var mat: ShaderMaterial = sh["mat"]
	# outline vertices follow the proxy mesh (hull swap / drop type change)
	if mesh != null:
		var key := mesh.get_instance_id()
		if int(sh.get("mesh_id", 0)) != key:
			sh["verts"] = shadow_mesh_verts(mesh)
			sh["mesh_id"] = key
	mi.visible = not wireframe
	var shape := shadow_shape(air)
	var verts: PackedVector3Array = sh.get("verts", PackedVector3Array())
	var hull: PackedVector2Array = shadow_hull(verts, xf, lift)
	var count := hull.size()
	if count < 3:
		mat.set_shader_parameter("count", 0)
		return
	# scale the outline by SHADOW_SIZE * hop scale about the entity centre
	var sc: float = SHADOW_SIZE * shape.x
	var mn := Vector2.INF
	var mx := Vector2(-INF, -INF)
	for i in count:
		var q: Vector2 = hull[i] * sc
		hull[i] = q
		mn = mn.min(q)
		mx = mx.max(q)
	# drop the outline toward the camera (world -Z) by a share of its depth
	var drop: float = -SHADOW_DROP * (mx.y - mn.y)
	for i in count:
		var q2: Vector2 = hull[i] + Vector2(0.0, drop)
		hull[i] = q2
	mn.y += drop
	mx.y += drop
	var mid := (mn + mx) * 0.5
	var qsize := maxf(mx.x - mn.x, mx.y - mn.y) + 2.0 * (SHADOW_FEATHER_OUT + 0.01)
	var pts := PackedVector2Array()
	pts.resize(SHADOW_HULL_MAX)
	var cent := Vector2.ZERO
	for i in SHADOW_HULL_MAX:
		if i < count:
			pts[i] = hull[i] - mid
			cent += pts[i]
		else:
			pts[i] = Vector2.ZERO
	cent /= float(count)
	mat.set_shader_parameter("pts", pts)
	mat.set_shader_parameter("poly_center", cent)
	mat.set_shader_parameter("count", count)
	mat.set_shader_parameter("quad_size", qsize)
	mat.set_shader_parameter("alpha", shape.y)
	sh["mid"] = mid
	sh["quad"] = qsize
	mi.global_position = arena_to_world(n.position) + Vector3(0.0, SHADOW_Y, 0.0) + Vector3(mid.x, 0.0, mid.y)
	mi.basis = Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE * qsize)

func _sync_entity_proj() -> void:
	if cam == null:
		return
	_update_plane()
	_ensure_lights()
	_update_arena_rim()
	if mode_3d:
		_update_p1_floor()
	for n in _ents.keys():
		if not is_instance_valid(n):
			_ents.erase(n)
			_sigils.erase(n)
			_cages.erase(n)
			_crowns.erase(n)
			_wire_saved.erase(n)
			_drop_shadow(n)
			_free_player_rigs(n)
			continue
		var mi: MeshInstance3D = _ents[n]
		if not is_instance_valid(mi):
			_ents.erase(n)
			_cages.erase(n)
			_crowns.erase(n)
			_wire_saved.erase(n)
			_drop_shadow(n)
			_free_player_rigs(n)
			continue
		var w := arena_to_world(n.position)
		var kind := str(_ent_kind.get(n, {}).get("kind", "dart"))
		var px := ENTITY_PX if kind == "dart" else float(_ent_kind.get(n, {}).get("px", ENTITY_PX))
		var k := px * (FLOOR_S if mode_3d else _px2u) / _octa_span
		var rot := Basis()
		var off := Vector3.ZERO
		var vlift := 0.0
		# G3.3b: every 3-D entity hands its spin/colour/offset over through the
		# shared entity_visual() contract; the dart keeps its dart_visual alias.
		# P3: "lift" (world units above FLOOR_LIFT) lets an entity arc through
		# the air visually - the 2-D sim path is untouched (striker dive).
		if n.has_method("entity_visual"):
			var v: Dictionary = n.entity_visual()
			rot = v.get("basis", Basis())
			k *= float(v.get("scale", 1.0))
			vlift = float(v.get("lift", 0.0))
			# "off" is in arena px (bob/float flourishes); convert with the live scale
			off = v.get("off", Vector3.ZERO) * (FLOOR_S if mode_3d else _px2u)
			if not wireframe:
				var mat2 := mi.material_override as StandardMaterial3D
				# hit-flash desat: enemies own `hit_flash`; the player owns `invuln`
				# instead, so read it defensively or the ship's per-frame sync aborts.
				var hitf := 0.0
				if n.get("hit_flash") != null:
					hitf = float(n.get("hit_flash"))
				mat2.albedo_color = v.get("col", mat2.albedo_color).lerp(Color.WHITE, hitf * 0.5) * 0.55
				mat2.emission = mat2.albedo_color * 0.55
		elif kind == "dart" and n.has_method("dart_visual"):
			rot = n.dart_visual()
			# same chroma hue language as the old 2-D draw (slow drift, desat on hit)
			if not wireframe:
				var mat := mi.material_override as StandardMaterial3D
				var hitf: float = n.hit_flash
				mat.albedo_color = Color.from_hsv(fposmod(0.25 + float(Time.get_ticks_msec()) / 1000.0 * 0.05, 1.0), 0.9 * (1.0 - hitf), 1.0)
				mat.emission = mat.albedo_color
		# F5: measured floor seating. The raw tetra/hexa/shard coords are not
		# centre-symmetric (a raw tetra spans z -1..+2.55), so ANY constant lift
		# leaves some vertex below y=0 ("enemies/shards clipping into the floor").
		# Instead, lift each proxy by its mesh's own lowest point: depth =
		# -aabb.min.y plus a tilt margin (entity_visual bases pitch/bank up to
		# ~0.5 rad, which swings the low corners down by ~0.35 * horizontal
		# radius). Cached per kind; ship + bullets keep the tuned old hover.
		var lift := FLOOR_LIFT + vlift
		if kind != "ship" and kind != "bullet" and kind != "ebullet":
			var skey := kind
			if kind == "drop":
				skey = "drop:" + str(n.get("type") if n.get("type") != null else "xp")
			if not _seat_cache.has(skey):
				var ab: AABB = mi.mesh.get_aabb()
				var rxy := 0.5 * sqrt(ab.size.x * ab.size.x + ab.size.z * ab.size.z)
				_seat_cache[skey] = -ab.position.y + 0.35 * rxy
			lift = float(_seat_cache[skey]) * k + 0.02 + vlift
		# P4: bosses are huge proxies - the shared 0.10 floor lift leaves them
		# ~90% buried (reads as "bosses sit too low"). Scale the hover with the
		# mesh size so the bulk rides above the floor while the bottom stays
		# just embedded, matching the small enemies' dome-on-floor look.
		if mode_3d and kind in ["boss", "aegis", "merkaba", "hydra", "titan",
				"prism", "choir", "monolith"]:
			lift = maxf(lift, k * 0.8)
		# P2: shots fly ABOVE the ground layer - player bolts higher than hostile
		# orbs, both above enemy hulls - so combat reads in depth instead of as
		# a flat exchange of stickers on the floor.
		if mode_3d and (kind == "bullet" or kind == "ebullet"):
			lift += 0.05 if kind == "bullet" else 0.025
		# 2026-12-14 thruster-jump fix: mode_3d used to DROP `off` entirely
		# (only the 2-D camera-basis path applied it), so the ship's hop arc was
		# computed but never rendered in the 3-D rig. `off` is already in world
		# units here (arena px * FLOOR_S), Y-up - add it to the seated position.
		mi.global_position = (w + cam.basis * off) if not mode_3d \
				else (w + Vector3.UP * lift + off)
		mi.basis = rot.scaled(Vector3.ONE * k)
		# ground shadow: sit on the deck, fade with extra air height (hop/hover)
		_update_entity_shadow(n, kind, px, vlift + off.y, mi.mesh, mi.basis, lift)
		# S2 #25: distance LOD for cages (wireframe mode keeps every cage on)
		var cg = _cages.get(n)
		if cg != null and is_instance_valid(cg):
			var big: bool = kind in ["boss", "aegis", "merkaba", "hydra", "titan",
					"prism", "choir", "monolith", "bulwark"]
			cg.visible = wireframe or cage_lod_visible(n.position.distance_to(Game.CENTER), big)
		# G3.7: the sigil rig rides the proxy transform automatically (children);
		# only spin/colour/state need driving from the boss itself.
		if _sigils.has(n):
			_update_sigils(n, _sigils[n])
		if _auras.has(n):
			_update_shield_rings(n, _auras[n])
		if _shields.has(n):
			_update_shield_rig(n, _shields[n])
		if _phantoms.has(n):
			_update_phantom_rig(n, _phantoms[n])

# Daily ghost replay: show/hide a translucent hull mesh at a recorded arena
# position + facing. Purely visual; never touches the 2-D sim.
func set_ghost(hull: String, arena_pos: Vector2, facing: float, on: bool) -> void:
	if _ghost_mi == null:
		if not on:
			return
		_ghost_mi = MeshInstance3D.new()
		_ghost_mi.name = "DailyGhost"
		_ghost_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.55, 0.85, 1.0, 0.38)
		_ghost_mi.material_override = mat
		add_child(_ghost_mi)
	_ghost_mi.visible = on
	if not on:
		return
	if hull != _ghost_hull:
		_ghost_hull = hull
		_ghost_mi.mesh = _ship_mesh(hull)
	var span := _octa_span if _octa_span > 0.0 else 2.0
	var k := 60.0 * (FLOOR_S if mode_3d else _px2u) / span
	var w := arena_to_world(arena_pos)
	_ghost_mi.global_position = (w + Vector3.UP * FLOOR_LIFT) if mode_3d else w
	_ghost_mi.basis = Basis(Vector3.BACK, facing + PI / 2.0).scaled(Vector3.ONE * k)

# register/unregister a 2-D node's 3-D proxy; called from the owning node's
# _ready / _exit_tree so spawns and frees wire themselves up automatically.
func register_entity(n: Node2D) -> void:
	if _ents.has(n):
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _solid_mesh(str(_ent_kind.get(n, {}).get("kind", "dart")), n)
	mi.material_override = _ent_mat(n)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# G3.2b: edge cage child for the regular solids (not the ship/merkaba, whose
	# structures already read as solids). Parented to the proxy so it inherits
	# position + basis; its own unshaded material keeps the wire bright.
	var kind := str(_ent_kind.get(n, {}).get("kind", "dart"))
	if kind in ["dart", "dodeca", "boss", "aegis", "merkaba", "mine", "chaser", "spinner", "nova", "drop", "striker", "bulwark", "skitter", "hydra", "titan", "prism", "choir", "monolith", "orbiter", "sniper", "splitter", "splinter", "miner", "bearer", "zigzagger"]:
		var solid := "octa"
		if kind in ["dodeca", "boss"]:
			solid = "dodeca"
		elif kind in ["merkaba", "mine"]:
			solid = "tetra"  # cage both tets: merged below
		elif kind == "aegis":
			solid = "ico"
		elif kind == "chaser":
			solid = "tetra"
		elif kind == "spinner":
			solid = "ico"
		elif kind == "striker":
			solid = "tetra_down"
		elif kind == "bulwark":
			solid = "dodeca"
		elif kind == "skitter" or kind == "hydra":
			solid = "hexa"
		elif kind == "titan":
			solid = "tetra_down"
		elif kind == "prism":
			solid = "octa"
		elif kind == "monolith":
			solid = "tetra"
		# B3: cage solids mirror the 2-D proxy meshes
		elif kind == "orbiter":
			solid = "octa"
		elif kind == "sniper":
			solid = "tetra_down"
		elif kind == "splitter":
			solid = "ico"
		elif kind == "splinter":
			solid = "tetra"
		elif kind == "miner":
			solid = "hexa"
		elif kind == "bearer":
			solid = "ico"
		elif kind == "zigzagger":
			solid = "octa"
		# cage tint follows the enemy's 2-D identity hue
		var cage_cols := Color(1.0, 0.85, 0.3)
		if kind == "chaser":
			cage_cols = Color(1.0, 0.55, 0.2)
		elif kind == "spinner":
			cage_cols = Color(0.75, 0.5, 1.0)
		elif kind == "mine":
			cage_cols = Color(1.0, 0.35, 0.4)
		elif kind == "striker":
			cage_cols = Color(0.4, 0.9, 1.0)
		elif kind == "skitter":
			cage_cols = Color(0.5, 1.0, 0.6)
		elif kind == "bulwark":
			cage_cols = Color(0.65, 0.8, 1.0)
		elif kind == "aegis":
			cage_cols = Color(0.45, 0.85, 1.0)  # shield-blue cage for the dome
		# R8 bosses: cage tint follows each boss's identity hue
		elif kind == "hydra":
			cage_cols = Color(0.7, 0.95, 0.25)
		elif kind == "titan":
			cage_cols = Color(0.6, 0.78, 1.0)
		elif kind == "prism":
			cage_cols = Color(1.0, 0.35, 0.85)
		elif kind == "choir":
			cage_cols = Color(0.8, 0.7, 1.0)
		elif kind == "monolith":
			cage_cols = Color(0.55, 0.3, 0.9)
		# B3 family tints: orbiter magenta, sniper alarm red, splitter/splinter amber
		elif kind == "orbiter":
			cage_cols = Color(1.0, 0.45, 0.9)
		elif kind == "sniper":
			cage_cols = Color(1.0, 0.3, 0.3)
		elif kind == "splitter" or kind == "splinter":
			cage_cols = Color(1.0, 0.75, 0.3)
		elif kind == "miner":
			cage_cols = Color(1.0, 0.55, 0.15)
		elif kind == "bearer":
			cage_cols = Color(0.55, 0.8, 1.0)
		elif kind == "zigzagger":
			cage_cols = Color(0.7, 1.0, 0.25)
		var cage := MeshInstance3D.new()
		# P8: cage construction moved to _cage_mesh() - cached per kind (+ drop
		# type), so repeat spawns share one ArrayMesh instead of rebuilding.
		cage.mesh = _cage_mesh(kind, n)
		# F5: cage rides slightly LARGER than its solid (wire hull around the
		# craft, never occluded inside it); floor seating happens per-frame in
		# _sync_entity_proj from the measured mesh AABB, not a constant.
		cage.scale = Vector3.ONE * 1.12
		cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cage.name = "Cage"
		mi.add_child(cage)
		_cages[n] = cage
	# G3.7: all three bosses share ONE sigil rig — two solid torus rings hugging
	# the core + a flower-of-life rosette floating in front. Real 3-D geometry,
	# driven per-frame from the boss's boss_visual() (accumulated spin, no lines).
	if kind in ["boss", "aegis", "merkaba", "hydra", "titan", "prism", "choir", "monolith"]:
		# S9: the boss's weapon_id (set in its _init, stable from spawn) picks
		# the sigil motif — a farmable tell of what the kill will drop.
		_sigils[n] = _build_sigils(mi, str(n.get("weapon_id")))
	# P3: the bulwark gets a shield-ring rig - two tilted wire rings orbiting
	# the tank so its soak-threshold identity reads at a glance from the cam.
	if kind == "bulwark":
		_auras[n] = _build_shield_rings(mi)
	# SHIELD RIG: 3-D replacement for the player's orphaned 2-D bubble/deflector/
	# charge-orb draws (add_world still parents 2-D into the retired bt_vp, so
	# nothing under it renders in 3-D mode - the bubble "went invisible").
	if kind == "ship":
		_shields[n] = _build_shield_rig()
		# R6: the phase-shift duplicates are 3-D rig children too - the 2-D
		# sierp draw is orphaned in floor mode exactly like the bubble was.
		_phantoms[n] = _build_phantom_rig(str(n.get("hull")))
	# N2 v2: fallen champion crown rig (gold spiked ring above the proxy)
	if n.has_meta("fallen_crown") and bool(n.get_meta("fallen_crown")):
		_crowns[n] = _build_fallen_crown(mi)
	_ents[n] = mi
	if wireframe:
		_wire_saved[n] = mi.material_override
		mi.material_override = _wire_solid_mat if _wire_solid_mat != null else _ent_mat(n)
	# _octa_span: meshes are now normalized to max-dim 2.0 at build time, so the
	# scale denominator is constant - set once, no per-kind measurement needed.
	if _octa_span <= 0.0:
		_octa_span = 2.0

# P8: edge-cage mesh builder, cached per kind (was inline in register_entity).
# Cage tint is a per-kind constant (drop cages tint per type), so every entity
# of a kind can share ONE ArrayMesh - built on first spawn, reused after.
func _cage_mesh(kind: String, n: Node2D) -> ArrayMesh:
	var key := kind
	if kind == "drop":
		var dt0 = n.get("type")
		key = "drop:" + (str(dt0) if dt0 != null else "xp")
	if _cage_cache.has(key):
		return _cage_cache[key]
	var mesh: ArrayMesh
	var solid := "octa"
	if kind in ["dodeca", "boss"]:
		solid = "dodeca"
	elif kind in ["merkaba", "mine"]:
		solid = "tetra"  # cage both tets: merged below
	elif kind == "aegis":
		solid = "ico"
	elif kind == "chaser":
		solid = "tetra"
	elif kind == "spinner":
		solid = "ico"
	elif kind == "striker":
		solid = "tetra_down"
	elif kind == "bulwark":
		solid = "dodeca"
	elif kind == "skitter" or kind == "hydra":
		solid = "hexa"
	elif kind == "titan":
		solid = "tetra_down"
	elif kind == "prism":
		solid = "octa"
	elif kind == "monolith":
		solid = "tetra"
	# cage tint follows the enemy's 2-D identity hue
	var cage_cols := Color(1.0, 0.85, 0.3)
	if kind == "chaser":
		cage_cols = Color(1.0, 0.55, 0.2)
	elif kind == "spinner":
		cage_cols = Color(0.75, 0.5, 1.0)
	elif kind == "mine":
		cage_cols = Color(1.0, 0.35, 0.4)
	elif kind == "striker":
		cage_cols = Color(0.4, 0.9, 1.0)
	elif kind == "skitter":
		cage_cols = Color(0.5, 1.0, 0.6)
	elif kind == "bulwark":
		cage_cols = Color(0.65, 0.8, 1.0)
	elif kind == "aegis":
		cage_cols = Color(0.45, 0.85, 1.0)  # shield-blue cage for the dome
	# R8 bosses: cage tint follows each boss's identity hue
	elif kind == "hydra":
		cage_cols = Color(0.7, 0.95, 0.25)
	elif kind == "titan":
		cage_cols = Color(0.6, 0.78, 1.0)
	elif kind == "prism":
		cage_cols = Color(1.0, 0.35, 0.85)
	elif kind == "choir":
		cage_cols = Color(0.8, 0.7, 1.0)
	elif kind == "monolith":
		cage_cols = Color(0.55, 0.3, 0.9)
	if kind in ["merkaba", "mine"]:
		var verts: Array = []
		var edges: Array = []
		for sname in ["tetra", "tetra_down"]:
			var d: Dictionary = Fx3d.solid_data(sname)
			var base := verts.size()
			for v in d["verts"]:
				verts.append(Vector3(v.x, v.y, v.z))
			for e in d["edges"]:
				edges.append([base + int(e[0]), base + int(e[1])])
		mesh = _edge_cage(verts, edges, cage_cols if kind == "mine" else Color(0.8, 0.55, 1.0))
	elif kind in ["nova", "choir"]:
		var sd: Dictionary = _star_data()
		mesh = _edge_cage(sd["verts"], sd["edges"], Color(1.0, 0.8, 0.25) if kind == "nova" else Color(0.8, 0.7, 1.0))
	elif kind == "drop":
		# G3.3b: the cage matches the drop's own solid family, tinted with
		# the type colour so it reads like the old 2-D glyph's wire outline
		var dt1 = n.get("type")
		var dt := str(dt1) if dt1 != null else "xp"
		var dcage := Color(1.0, 1.0, 1.0)
		if n.has_method("_color"):
			dcage = n._color()
		var cage_d: Dictionary = {}
		if dt == "speed":
			cage_d = _star_data()
		elif dt == "shield":
			cage_d = Fx3d.solid_data("ico")
		elif dt == "health":
			cage_d = Fx3d.solid_data("tetra")
		else:
			cage_d = Fx3d.solid_data("octa")
		mesh = _edge_cage(cage_d["verts"], cage_d["edges"], dcage)
	else:
		var d2: Dictionary = Fx3d.solid_data(solid)
		mesh = _edge_cage(d2["verts"], d2["edges"], cage_cols)
	_cage_cache[key] = mesh
	return mesh

func unregister_entity(n: Node2D) -> void:
	var mi: MeshInstance3D = _ents.get(n)
	if mi != null and is_instance_valid(mi):
		mi.queue_free()
	_ents.erase(n)
	_sigils.erase(n)
	_auras.erase(n)
	_cages.erase(n)
	_crowns.erase(n)
	_wire_saved.erase(n)
	_drop_shadow(n)
	_free_player_rigs(n)

# --- N2 v2: fallen champion crown rig ---------------------------------------
func _crown_material() -> StandardMaterial3D:
	if _crown_mat == null:
		_crown_mat = StandardMaterial3D.new()
		_crown_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_crown_mat.albedo_color = Color(1.0, 0.82, 0.28)
		_crown_mat.emission_enabled = true
		_crown_mat.emission = Color(1.0, 0.72, 0.18)
		_crown_mat.emission_energy_multiplier = 1.2
	return _crown_mat

func _build_fallen_crown(mi: MeshInstance3D) -> Node3D:
	var root := Node3D.new()
	root.name = "FallenCrown"
	root.position = Vector3(0.0, 0.62, 0.0)
	var mat := _crown_material()
	# base ring
	var ring := MeshInstance3D.new()
	ring.name = "CrownRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.26
	tm.outer_radius = 0.40
	tm.rings = 24
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	# six gold spikes around the ring
	for i in 6:
		var a := TAU * float(i) / 6.0
		var sp := MeshInstance3D.new()
		sp.name = "Spike%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.065
		cm.height = 0.34
		cm.radial_segments = 4
		sp.mesh = cm
		sp.material_override = mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3(cos(a) * 0.34, 0.16, sin(a) * 0.34)
		sp.rotation = Vector3(0.0, a, 0.0)
		root.add_child(sp)
	root.visible = not wireframe
	mi.add_child(root)
	return root

func has_fallen_crown(n: Node2D) -> bool:
	return _crowns.has(n) and is_instance_valid(_crowns[n])

func _animate_fallen_crowns(delta: float) -> void:
	if _crowns.is_empty():
		return
	if _crown_mat != null:
		_crown_mat.emission_energy_multiplier = 1.1 + 0.25 * sin(t * 2.8)
	for n in _crowns.keys():
		if not is_instance_valid(n) or not is_instance_valid(_crowns[n]):
			_crowns.erase(n)
			continue
		var cr: Node3D = _crowns[n]
		cr.visible = not wireframe
		if not cr.visible:
			continue
		cr.rotation.y = fposmod(cr.rotation.y + delta * 1.5, TAU)
		cr.position.y = 0.62 + 0.05 * sin(t * 2.2 + float(n.get_instance_id() % 11))

# G3.2b: faceted mesh builder. Indexed meshes share vertices, so Godot averages
# normals across faces and every facet of a solid shades identically -> the old
# "washed-out square" look. Instead: unindexed triangles with explicit per-face
# normals, so each facet takes its own lighting angle. Also normalized so the
# mesh's largest dimension is exactly 2.0 local units - every kind's `px` then
# means the same thing (px = on-screen width), which fixes the boss double-count
# (old _octa_span was measured from whichever kind registered first).
func _faceted_mesh(verts_in: Array, faces: Array, edges: Array = []) -> ArrayMesh:
	var arr := PackedVector3Array()
	var nrm := PackedVector3Array()
	# G3.2b fix: normalize by actual mesh DIAMETER, not max-abs-coordinate.
	# A dodecahedron's max coord is 1.618 but its diameter is 3.46 - the old
	# code normalized by 1.618, making the mesh 4.28 units wide (double). Now
	# every solid is normalized to exactly 2.0 units across its widest axis.
	var dmax := 0.0
	for i in verts_in.size():
		for j in range(i + 1, verts_in.size()):
			var d: float = (verts_in[i] as Vector3).distance_to(verts_in[j] as Vector3)
			dmax = maxf(dmax, d)
	var s := 1.0
	if dmax > 0.0:
		s = 2.0 / dmax
	# Box-projection UVs (2026-12-14, entity hull detail): each triangle projects
	# onto the two axes its normal is NOT dominant along, normalised over the
	# whole-mesh bbox and pre-multiplied by ENT_TEX_REPEAT. Additive data only -
	# positions/normals/winding untouched, the 2-D sim never sees this.
	var uvs := PackedVector2Array()
	var vmin := Vector3(INF, INF, INF)
	var vmax := Vector3(-INF, -INF, -INF)
	for i in verts_in.size():
		var sv: Vector3 = verts_in[i] * s
		vmin = vmin.min(sv)
		vmax = vmax.max(sv)
	var span := vmax - vmin
	for f in faces:
		# fan-triangulate polygon faces (dodeca pentagons, hexa quads): the old
		# code used only the first 3 corners, leaving holes in those solids (and
		# in any shadow baked from them). Triangles are unchanged.
		var fidx: Array = f["idx"]
		for k in range(1, fidx.size() - 1):
			var a: Vector3 = verts_in[int(fidx[0])] * s
			var b: Vector3 = verts_in[int(fidx[k])] * s
			var c: Vector3 = verts_in[int(fidx[k + 1])] * s
			var n := (b - a).cross(c - a).normalized()
			var ax := 0
			if absf(n[1]) > absf(n[ax]):
				ax = 1
			if absf(n[2]) > absf(n[ax]):
				ax = 2
			var ua := (ax + 1) % 3
			var va := (ax + 2) % 3
			var sa := maxf(span[ua], 1e-6)
			var sb := maxf(span[va], 1e-6)
			for v in [a, b, c]:
				arr.append(v)
				nrm.append(n)
				uvs.append(Vector2((v[ua] - vmin[ua]) / sa, (v[va] - vmin[va]) / sb)
					* ENT_TEX_REPEAT)
	var st := []
	st.resize(ArrayMesh.ARRAY_MAX)
	st[ArrayMesh.ARRAY_VERTEX] = arr
	st[ArrayMesh.ARRAY_NORMAL] = nrm
	st[ArrayMesh.ARRAY_TEX_UV] = uvs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st)
	return am

# edge cage: unshaded lines along the solid's wireframe. The strongest 3-D cue
# (same trick the ship's Sierpinski structure gets for free from its own edges).
func _edge_cage(verts: Array, edges: Array, col: Color) -> ArrayMesh:
	var arr := PackedVector3Array()
	var dmax := 0.0
	for i in verts.size():
		for j in range(i + 1, verts.size()):
			var d: float = (verts[i] as Vector3).distance_to(verts[j] as Vector3)
			dmax = maxf(dmax, d)
	var s := 2.0 / maxf(dmax, 0.001)
	for e in edges:
		var a: Vector3 = verts[int(e[0])] * s
		var b: Vector3 = verts[int(e[1])] * s
		arr.append(a)
		arr.append(b)
	var st := []
	st.resize(ArrayMesh.ARRAY_MAX)
	st[ArrayMesh.ARRAY_VERTEX] = arr
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, st)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.2
	am.surface_set_material(0, mat)
	return am

# G3.3: star nova's 2-D identity is a stellated star; the 3-D stand-in is an
# octa core with six axis spikes (stella-octangula-style burst). Raw coords
# (apexes at +-1.9); _faceted_mesh normalizes to the 2.0 diameter like every
# other solid. Winding: faces CCW seen from outside so backface culling works.
func _star_data() -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	# core octahedron, radius 0.5
	var cv := [Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0.5, 0),
			Vector3(0, -0.5, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5)]
	for v in cv:
		verts.append(v)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var i0 := 0 if sx > 0 else 1
				var i1 := 2 if sy > 0 else 3
				var i2 := 4 if sz > 0 else 5
				# (v0,v1,v2) winds outward only when sx*sy*sz > 0; flip otherwise
				if sx * sy * sz < 0:
					faces.append({"idx": [i2, i1, i0]})
				else:
					faces.append({"idx": [i0, i1, i2]})
	# six spikes: apex on each axis, square base tucked inside the core.
	# (a, u, v) with u x v == a so corners below wind CCW seen from outside.
	var axes := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)],
	]
	var edges: Array = []
	var corner_defs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for ax in axes:
		var a: Vector3 = ax[0]
		var u: Vector3 = ax[1]
		var v: Vector3 = ax[2]
		var base_i := verts.size()
		verts.append(a * 1.9)
		for cd in corner_defs:
			verts.append(a * 0.42 + (u * cd.x + v * cd.y) * 0.17)
		for i in range(4):
			# outward side tris: (apex, c_{i-1}, c_i)
			faces.append({"idx": [base_i, base_i + (i + 3) % 4, base_i + i]})
			edges.append([base_i, base_i + i])
		for i in range(4):
			edges.append([base_i + i, base_i + (i + 1) % 4])
	return {"verts": verts, "faces": faces, "edges": edges}

# G3.3b: essence shard = elongated diamond (bipyramid). 2026-12-14 (user
# playtest: "rotating on its side"): the long axis stands along local Y again,
# so the yaw spin (Basis(Vector3.UP, ...)) twirls an upright crystal like a
# top instead of a lying propeller. The old F5 floor-clip worry is handled by
# the measured seating pass (lift = -aabb.min.y), which raises the proxy by
# the mesh's own lowest point whatever the orientation - tips at +/-1.6, ring
# in the XZ plane; fans wound so every face normal points outward.
func _shard_mesh() -> ArrayMesh:
	var verts: Array = [
		Vector3(0, 1.6, 0), Vector3(0, -1.6, 0),
		Vector3(0.75, 0, 0), Vector3(0, 0, 0.75), Vector3(-0.75, 0, 0), Vector3(0, 0, -0.75)]
	var faces: Array = []
	for i in range(2, 6):
		var j := 2 + (i + 1) % 4
		faces.append({"idx": [0, j, i]})  # top-tip fan (outward)
		faces.append({"idx": [1, i, j]})  # bottom-tip fan (outward)
	return _faceted_mesh(verts, faces, [])

# G3.3b: powerup drops become real solids, matching their old 2-D glyph family
func _drop_mesh(t: String) -> ArrayMesh:
	match t:
		"shield":
			return _solid_mesh_of("ico")
		"invincible":
			return _merkaba_mesh()
		"speed":
			var sd: Dictionary = _star_data()
			return _faceted_mesh(sd["verts"], sd["faces"], [])
		"health":
			return _solid_mesh_of("tetra")
		"energy":
			return _ship_mesh()  # sierpinski lattice
		"stamina":
			return _cube_mesh()
		"phase":
			# R6: a torus ring — the phase-shift mark, distinct from every other family
			var td: Dictionary = _torus_data(1.0, 0.32, 36, 6)
			return _faceted_mesh(td["verts"], td["faces"], [])
		_:
			return _solid_mesh_of("octa")  # weapon dart / xp gem / default

# B14: stellated enemy family. Geometry is SHARED with the 2-D fx3d stellated
# primitive (dodeca core + a thorn tip at each of the 12 face centres), but the
# spike-face winding gets corrected against the core face normal here - the 2-D
# renderer shades off stored normals, the faceted 3-D mesh derives them from
# winding, and a flipped tri would read as a hole in the hull.
func _stellated_mesh() -> ArrayMesh:
	var d: Dictionary = Fx3d._stellated_data()
	var verts: Array = d["verts"]
	var faces: Array = []
	for sf in d["spike_faces"]:
		var idx: Array = (sf["idx"] as Array).duplicate()
		var a: Vector3 = verts[int(idx[0])]
		var b: Vector3 = verts[int(idx[1])]
		var c: Vector3 = verts[int(idx[2])]
		if (b - a).cross(c - a).dot(sf["n"]) < 0.0:
			idx.reverse()
		faces.append({"idx": idx})
	return _faceted_mesh(verts, faces, [])

func _cube_mesh() -> ArrayMesh:
	var verts: Array = [
		Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
		Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]
	# six quads (as vert lists), each wound CCW seen from outside, split into tris
	var quads: Array = [
		[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [3, 0, 4, 7]]
	var faces: Array = []
	for q in quads:
		faces.append({"idx": [q[0], q[1], q[2]]})
		faces.append({"idx": [q[0], q[2], q[3]]})
	return _faceted_mesh(verts, faces, [])

func _solid_mesh_of(solid: String) -> ArrayMesh:
	var d: Dictionary = Fx3d.solid_data(solid)
	return _faceted_mesh(d["verts"], d["faces"], d["edges"])

# G3.2: ship = Sierpinski tetrahedron, apex along local +Y (player_visual orients it)
func _ship_mesh(hull := "sierpinski") -> ArrayMesh:
	# N9: hull selects the fractal frame; unknown ids fall back to the original
	# Sierpinski lattice so a junk save can never produce an empty hull.
	match hull:
		"merkaba":
			return _merkaba_mesh()
		"stellated":
			return _stellated_mesh()
		_:
			pass
	# Sierpinski stack of tetrahedra, apex along local +Y (player aims via
	# entity_visual). Built faceted like the other solids: each small tet's
	# faces get their own normals so the structure reads as solid, not a blob.
	var verts: Array = []
	var faces: Array = []
	for tet in Fx3d.sierp_tets(2):
		var base := verts.size()
		for v in tet:
			verts.append(Vector3(v.x, v.y, v.z))
		for f in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
			faces.append({"idx": [base + f[0], base + f[1], base + f[2]]})
	return _faceted_mesh(verts, faces, [])

# G3.2: merkaba = two interpenetrating tetrahedra (up + down)
func _merkaba_mesh() -> ArrayMesh:
	var verts: Array = []
	var faces: Array = []
	for solid in ["tetra", "tetra_down"]:
		var d: Dictionary = Fx3d.solid_data(solid)
		var base := verts.size()
		for v in d["verts"]:
			verts.append(Vector3(v.x, v.y, v.z))
		for f in d["faces"]:
			faces.append({"idx": [base + int(f["idx"][0]), base + int(f["idx"][1]), base + int(f["idx"][2])]})
	return _faceted_mesh(verts, faces, [])

# ============================================================
# SIGIL SYSTEM (part of the boss system, named 2026-12-12)
# The boss's aura apparatus: a Node3D rig parented to the boss proxy
# carrying three orbiting solids — two beaded rings (r1 boss-colour,
# r2 complement hue) and the flower-of-life. Driven every frame by the
# boss's boss_visual() dict: col (hp-ramp -> telegraph -> hit-flash ->
# death white-out), glow, die, and the accumulated spins s1/s2/sf so
# telegraph swells can never teleport the rings. P4b gave the flower a
# world-Y precession (~16 s/rev) so the assembly tumbles in readable 3-D.
# Entry points: _build_sigils / _update_sigils; state lives in _sigils.
# ============================================================
# G3.7: boss sigil rig — real 3-D geometry replacing the retired 2-D line rings.
# Parametric torus on the XY plane (normal +Z), faceted like every other solid.
# Local units match the proxy convention: the core solid's diameter is 2.0.
func _torus_data(R: float, r: float, nseg: int = 56, ntube: int = 8) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	for i in nseg:
		var a := TAU * float(i) / float(nseg)
		for j in ntube:
			var b := TAU * float(j) / float(ntube)
			var rr := R + r * cos(b)
			verts.append(Vector3(cos(a) * rr, sin(a) * rr, r * sin(b)))
	for i in nseg:
		var i2 := (i + 1) % nseg
		for j in ntube:
			var j2 := (j + 1) % ntube
			var v0 := i * ntube + j
			var v1 := i2 * ntube + j
			var v2 := i2 * ntube + j2
			var v3 := i * ntube + j2
			faces.append({"idx": [v0, v1, v2]})
			faces.append({"idx": [v0, v2, v3]})
	return {"verts": verts, "faces": faces}

# G3.7: flower of life as SOLID geometry — the classic rosette (centre
# circle + N petals + bounding rim), every circle a real torus. No lines.
# S9: petal count is parametric — the sigil weapon-tells use 5/6/7-petal
# variants (petals=0 = rim-only "hollow", the null_void tell).
func _flower_data(radius: float, tube: float, petals: int = 6) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	var pr := radius * 0.5
	for i in petals + 1:
		var cx := 0.0
		var cy := 0.0
		if i > 0:
			var ang := TAU * float(i - 1) / float(petals)
			cx = cos(ang) * pr
			cy = sin(ang) * pr
		var td := _torus_data(pr, tube, 32, 6)
		var base := verts.size()
		for v in td["verts"]:
			verts.append(Vector3(v.x + cx, v.y + cy, v.z))
		for f in td["faces"]:
			faces.append({"idx": [base + int(f["idx"][0]), base + int(f["idx"][1]), base + int(f["idx"][2])]})
	var rim := _torus_data(radius, tube, 64, 6)
	var rbase := verts.size()
	for v in rim["verts"]:
		verts.append(v)
	for f in rim["faces"]:
		faces.append({"idx": [rbase + int(f["idx"][0]), rbase + int(f["idx"][1]), rbase + int(f["idx"][2])]})
	return {"verts": verts, "faces": faces}

# Like _faceted_mesh but WITHOUT the diameter normalisation: sigil parts are
# sized relative to the (already normalised) core solid, so their local units
# must survive intact.
func _raw_faceted_mesh(data: Dictionary) -> ArrayMesh:
	var verts_in: Array = data["verts"]
	var faces: Array = data["faces"]
	var arr := PackedVector3Array()
	var nrm := PackedVector3Array()
	for f in faces:
		var a: Vector3 = verts_in[int(f["idx"][0])]
		var b: Vector3 = verts_in[int(f["idx"][1])]
		var c: Vector3 = verts_in[int(f["idx"][2])]
		var n := (b - a).cross(c - a).normalized()
		for v in [a, b, c]:
			arr.append(v)
			nrm.append(n)
	var st := []
	st.resize(ArrayMesh.ARRAY_MAX)
	st[ArrayMesh.ARRAY_VERTEX] = arr
	st[ArrayMesh.ARRAY_NORMAL] = nrm
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st)
	return am

func _sigil_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # winding-agnostic: never vanish
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.3)
	return mat

# --- player shield rig (aegis bubble + deflector wall + charge orb) ----------
# One root Node3D placed on the ship every frame; yaw driven straight from
# player.facing (the deflector wall needs a clean floor-plane frame, not the
# ship's bank/roll proxy basis). Geometry is centred on local -X; with
# basis = Basis(UP, -facing), local -X maps to the facing direction because
# arena +x -> world -x and arena +y(down) -> world -z (see arena_to_world).
const PROJ_ARC_3D := 1.309   # mirror of player.PROJ_ARC (const, not cross-script)
const PARRY_WIN_3D := 12.0  # mirror of player.PARRY_WINDOW (const, not cross-script)

func _build_shield_rig() -> Dictionary:
	var rig := Node3D.new()
	add_child(rig)
	# aegis bubble: translucent unshaded shell, alpha tracks shield_hp.
	# F4: smooth-normed ICO, NOT the shared faceted solids - flat facets +
	# alpha blend read as "broken geometry" (user playtest).
	var bub := MeshInstance3D.new()
	bub.mesh = _bubble_mesh()
	# F5: the bubble gets its OWN glass material, not _sigil_mat(): unshaded
	# flat colour has no shading cue at all, so at F4's alpha it read as a solid
	# blob. Per-pixel shading + low roughness gives the two plane lights a
	# travelling specular glint, which is what sells "glass sphere".
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED  # far wall shows through = depth
	bm.roughness = 0.18
	bm.metallic = 0.55
	bm.emission_enabled = true
	bm.emission = Color(0.5, 0.85, 1.0)
	bm.emission_energy_multiplier = 0.15  # F5b: bloom amplified this into haze
	bub.material_override = bm
	bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(bub)
	# deflector: curved wall on the floor plane, ±75° frontal arc (hold-RMB)
	var df := MeshInstance3D.new()
	df.mesh = _arc_wall_mesh(0.56, 0.34, PROJ_ARC_3D)
	var dm := _sigil_mat()
	df.material_override = dm
	df.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(df)
	# charge orb: unit-diameter sphere parked at the nose, grows with charge
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 24
	sm.rings = 16
	orb.mesh = sm
	var om := _sigil_mat()
	orb.material_override = om
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(orb)
	var out_rings: Array = []
	# N10: rotating outline — the bubble goes near-transparent, so TWO thin
	# edge-cage rings carry the shape: slow precession on tilted planes (same
	# wire language as the bulwark rings), brightness tracks shield fill, and
	# the hit pulse spikes scale + emission (see _update_shield_rig).
	var rv: Array = []
	var re: Array = []
	for i in 48:
		var ra := TAU * float(i) / 48.0
		rv.append(Vector3(cos(ra), sin(ra), 0.0))
		re.append([i, (i + 1) % 48])
	var rcols := [Color(0.55, 0.82, 1.0), Color(0.72, 0.58, 1.0)]
	for i in 2:
		var r := MeshInstance3D.new()
		r.mesh = _edge_cage(rv, re, rcols[i])
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(r)
		out_rings.append(r)
	return {"root": rig, "bub": bub, "df": df, "orb": orb,
			"bm": bm, "dm": dm, "om": om, "rings": out_rings}

# R6: PHANTOM RIG - two translucent violet ship duplicates flanking the player
# while phase shift burns down. Same story as the shield rig: floor mode samples
# bg3d_vp, so the player's 2-D sierp phantom draw never renders; these meshes
# are the visible duplicates. Free-standing root (not a proxy child) because the
# flank offsets are absolute arena positions, not ship-local ones.
func _build_phantom_rig(hull := "sierpinski") -> Dictionary:
	var rig := Node3D.new()
	add_child(rig)
	var out := {"root": rig}
	for sfx in ["a", "b"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _ship_mesh(hull)
		var m := _sigil_mat()
		m.albedo_color = Color(0.72, 0.45, 1.0, 0.0)
		m.emission = Color(0.72, 0.45, 1.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(mi)
		out["p" + sfx] = mi
		out["m" + sfx] = m
	return out

func _update_phantom_rig(n: Node2D, p: Dictionary) -> void:
	var rig: Node3D = p["root"]
	var timer := float(n.get("phase_timer"))
	var act: bool = timer > 0.0 and n.has_method("phantom_positions")
	var pp: Array = n.phantom_positions() if act else []
	act = act and pp.size() >= 2
	rig.visible = act
	if not act:
		return
	# same fade envelope + flicker the 2-D draw used, so both paths agree
	var dur := float(n.PHASE_DUR)
	var penv := clampf(minf((dur - timer) / 18.0, timer / 26.0), 0.0, 1.0)
	var tms := float(Time.get_ticks_msec())
	var rot := Basis(Vector3.UP, -float(n.facing))
	# phantom hull runs at 0.7x the ship proxy (mirrors the 2-D 21px vs 30px)
	var k := 42.0 * FLOOR_S / _octa_span
	for i in 2:
		var mi: MeshInstance3D = p["pa"] if i == 0 else p["pb"]
		var m: StandardMaterial3D = p["ma"] if i == 0 else p["mb"]
		# spread the flank offsets ~1.4x: at 1x the duplicates sit almost on top
		# of the hull at floor scale and read as one messy cluster (cap26)
		var pp2: Vector2 = n.position + (Vector2(pp[i]) - n.position) * 1.4
		mi.global_position = arena_to_world(pp2) + Vector3.UP * FLOOR_LIFT + _hop_off(n)
		mi.basis = rot
		mi.scale = Vector3.ONE * k
		var fl := 0.30 + 0.12 * sin(tms * 0.03 + pp2.y * 0.2)
		var a: float = clampf(fl * penv, 0.0, 0.6)
		m.albedo_color = Color(0.72, 0.45, 1.0, a)
		m.emission_energy_multiplier = 0.6 + a

# Free the two free-standing player rigs (shield + phantoms) when their owner
# goes away - their roots hang off the world node, not the freed proxy, so the
# dictionary erase alone would strand them mid-flicker on screen.
func _free_player_rigs(n) -> void:
	for d in [_shields, _phantoms]:
		if d.has(n):
			var root = d[n].get("root")
			if root != null and is_instance_valid(root):
				root.queue_free()
			d.erase(n)

# Curved wall strip: `segs` quads along an arc of half-angle `half` at radius
# R, height H, centred on local -X, base at y=0. Per-face outward normals;
# the material is cull-disabled so it reads from either side.
func _arc_wall_mesh(R: float, H: float, half: float, segs: int = 24) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in segs:
		var a0 := PI - half + 2.0 * half * float(i) / float(segs)
		var a1 := PI - half + 2.0 * half * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * R, 0.0, sin(a0) * R)
		var p1 := Vector3(cos(a1) * R, 0.0, sin(a1) * R)
		var q0 := p0 + Vector3(0.0, H, 0.0)
		var q1 := p1 + Vector3(0.0, H, 0.0)
		var n0 := Vector3(cos(a0), 0.0, sin(a0))
		var n1 := Vector3(cos(a1), 0.0, sin(a1))
		verts.append_array([p0, p1, q1, p0, q1, q0])
		norms.append_array([n0, n1, n1, n0, n1, n0])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

# F4: smooth icosphere for the AEGIS bubble. The shared solid meshes carry
# per-face normals (they need it for faceted shading); blended into a shell
# that shatters the silhouette into polygon shards. This one keeps smooth
# vertex normals so the bubble reads as clean glass.
# F5: normalised to diameter 2.0 like every other solid - F4 fed the RAW ico
# coords (diameter ~3.24) into a 0.52 scale, i.e. a ~1.7-unit sphere around a
# 0.6-unit ship: the "solid blob" was mostly just a giant opaque shell.
func _bubble_mesh() -> ArrayMesh:
	var d: Dictionary = Fx3d.solid_data("ico")
	var verts: Array = d["verts"]
	var faces: Array = d["faces"]
	var nrm := PackedVector3Array()
	var ctr := Vector3.ZERO
	for v in verts:
		ctr += Vector3(v.x, v.y, v.z)
	ctr /= float(maxi(verts.size(), 1))
	var dmax := 0.0
	for i in verts.size():
		for j in range(i + 1, verts.size()):
			dmax = maxf(dmax, (verts[i] as Vector3).distance_to(verts[j] as Vector3))
	var s := 2.0 / maxf(dmax, 0.001)
	var am := ArrayMesh.new()
	var st := []
	st.resize(ArrayMesh.ARRAY_MAX)
	var arr := PackedVector3Array()
	for f in faces:
		var a: Vector3 = verts[int(f["idx"][0])] * s
		var b: Vector3 = verts[int(f["idx"][1])] * s
		var c: Vector3 = verts[int(f["idx"][2])] * s
		for v in [a, b, c]:
			arr.append(v)
			nrm.append((v - ctr).normalized())
	st[ArrayMesh.ARRAY_VERTEX] = arr
	st[ArrayMesh.ARRAY_NORMAL] = nrm
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st)
	return am

# Thruster-hop offset for a player-side rig (shield rig, phantoms): the rigs
# are free-standing Node3Ds, NOT proxy children, so they must ride the hop
# offset themselves (user playtest: the shield stayed on the floor mid-jump).
func _hop_off(n: Node2D) -> Vector3:
	if n.has_method("entity_visual"):
		var v: Dictionary = n.entity_visual()
		return v.get("off", Vector3.ZERO) * FLOOR_S
	return Vector3.ZERO

func pw_heat(n: Node2D) -> float:
	# N10 x #8: 1 at the raise edge, cooling to 0 across the window (mirror of
	# the 2-D white-hot ramp; parry_age is frame-counted on the fixed step)
	if not n.has_method("parry_active"):
		return 0.0
	return clampf(1.0 - float(n.get("parry_age")) / PARRY_WIN_3D, 0.0, 1.0)

func _update_shield_rig(n: Node2D, s: Dictionary) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var rig: Node3D = s["root"]
	rig.global_position = arena_to_world(n.position) + Vector3.UP * FLOOR_LIFT + _hop_off(n)
	rig.basis = Basis(Vector3.UP, -float(n.facing))
	# aegis bubble: visible while AEGIS charge remains. F4: smooth ICO shell
	# instead of the faceted dodeca (read as "broken geometry"), floating at
	# hull height, with the alpha floor raised - the shell was too faint.
	var bub: MeshInstance3D = s["bub"]
	var shf := float(n.shield_hp) / float(maxi(1, n.shield_max))
	# N10: the hit pulse — 1 -> 0 after any shield take; spikes bubble scale +
	# alpha and flashes the outline rings (the "pulse ripple on hit")
	var pulse := float(n.get("shield_pulse_t")) if n.get("shield_pulse_t") != null else 0.0
	bub.visible = shf > 0.0
	if bub.visible:
		# F5: 0.38 on the now-normalised (diameter-2.0) ico = 0.76-wide bubble,
		# a snug hull around the 0.6-wide ship proxy (F4's was ~3x the ship).
		bub.scale = Vector3.ONE * (0.38 * (1.0 + 0.04 * sin(t * 2.2)) * (1.0 + 0.10 * pulse))
		bub.position = Vector3(0.0, 0.10, 0.0)
		var bc: Color = n.ship_color() if n.has_method("ship_color") else Color(0.4, 0.85, 1.0)
		bc = bc.lerp(Color.WHITE, 0.35)  # the floor is cyan too: a pure ship-hue
		var bm: StandardMaterial3D = s["bm"]
		# F5b: glass read, taken further down after the first pass still read
		# dense. CULL_DISABLED means near+far walls BOTH blend (~1-(1-a)^2
		# effective), and bloom multiplies whatever emission adds - so per-wall
		# alpha and emission both stay very low; the specular glint + rim
		# contrast carry the sphere shape, not the opacity.
		# N10: near-transparent shell — the rotating outline carries the shape now
		bm.albedo_color = Color(bc.r, bc.g, bc.b, clampf(0.03 + 0.04 * shf + 0.015 * sin(t * 3.0) + 0.12 * pulse, 0.0, 0.25))
		bm.emission = bc
	# deflector: hold-RMB frontal wall; amber -> flashing red as it empties
	var df: MeshInstance3D = s["df"]
	var act: bool = n.has_method("deflector_up") and bool(n.deflector_up())
	df.visible = act
	if act:
		var pf := float(n.proj_hp) / float(maxi(1, n.proj_max))
		var dc := Color(1.0, 0.78, 0.3)
		if pf < 0.25:
			dc = dc.lerp(Color(1.0, 0.25, 0.2), 0.5 + 0.5 * sin(t * 22.0))
		# N10 x #8: floor mode samples bg3d_vp only — the 2-D white-hot arc and halo
		# never render, so the parry-window tell rides the wall itself: white-hot
		# while the raise-flash window is open, amber once it shuts.
		var pw := n.has_method("parry_active") and bool(n.parry_active())
		if pw:
			dc = dc.lerp(Color(1.0, 1.0, 1.0), 0.55 + 0.4 * pw_heat(n))
		var dm: StandardMaterial3D = s["dm"]
		dm.albedo_color = Color(dc.r, dc.g, dc.b, clampf(0.26 + 0.32 * pf + 0.20 * pulse, 0.0, 0.9))
		dm.emission = dm.albedo_color
		dm.emission_energy_multiplier = 1.7 if pw else (1.0 + 1.5 * pulse)
	# N10: the rotating outline — two precessing edge-cage rings at hull height;
	# they brighten with shield fill and spike on the hit pulse. Visible while
	# the aegis holds (the pulse keeps them lit ~1 s through the last pip).
	var rings: Array = s.get("rings", [])
	for i in rings.size():
		var r: MeshInstance3D = rings[i]
		r.visible = shf > 0.0 or pulse > 0.0
		if not r.visible:
			continue
		var tilt := (1.15 + 0.22 * sin(t * 0.40)) if i == 0 else (-0.75 + 0.20 * cos(t * 0.31))
		var spin := t * 0.55 if i == 0 else -t * 0.38
		r.basis = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, spin)
		r.position = Vector3(0.0, 0.10, 0.0)
		r.scale = Vector3.ONE * ((0.36 + 0.08 * float(i)) * (1.0 + 0.10 * pulse))
		var rm := r.mesh.surface_get_material(0) as StandardMaterial3D
		if rm != null:
			rm.emission_energy_multiplier = (0.6 + 0.7 * shf) * (1.0 + 3.0 * pulse)
	# charge orb: grows at the nose while the secondary charge builds
	var orb: MeshInstance3D = s["orb"]
	var ch: bool = bool(n.get("charging")) and float(n.get("charge")) > 0.02
	orb.visible = ch
	if ch:
		var c := float(n.charge)
		orb.scale = Vector3.ONE * (0.06 + 0.26 * c)
		orb.position = Vector3(-0.30, 0.12, 0.0)
		var om: StandardMaterial3D = s["om"]
		om.albedo_color = Color(1.0, 1.0, 1.0, 0.35 + 0.4 * c)
		om.emission = om.albedo_color

# G3.7b: one sigil rig for all three bosses, rebuilt after the first pass got
# flagged as "a stuck-on neon hat + dull bright hoops":
#  - BEADED orbital rings: thin torus with fused octahedron beads at evenly
#    spaced angles. The beads catch the two plane lights facet-by-facet, so the
#    rings read as machined 3-D tracks instead of flat neon lines.
#  - the flower-of-life rides its own tilted orbital plane THROUGH the core
#    centre (z=0, not parked in front): the opaque core occludes its far half,
#    so it can never blot out the boss, and tilt + precession + spin read as a
#    real 3-D orbit instead of a hat glued to the head.
#  - everything is dimmer (alpha ~0.5, gentle emission) so bloom no longer
#    washes the whole assembly out.
#  - a shared rig yaw turns the entire system as one coherent mechanism.
# S9: SIGIL WEAPON-TELLS — every boss rig's silhouette announces which
# weapon it drops, readable from the floor cam BEFORE the kill (the farmable
# tell). Silhouette first, colour second: ring counts, bead counts, spiral /
# elongation / stretch / hollow-petal variants are all shape differences, and
# the flower is tinted with the weapon's hue (Game.BOSS_WEAPONS) on top.
# Ring spec: [R, tube, beads, bead_r, tilt_deg, aspect_x, stretch?]
# Helix spec: [r0, r1, zamp, beads, bead_r]; "petals": 0 = rim-only flower.
# N8b: "core" names the boss's OWN sacred-geometry centrepiece (built by
# _core_data) that takes the flower-of-life's slot on the rig. Rings keep the
# S9 weapon tell; the core carries the boss identity. Boss<->weapon is 1:1,
# so every boss gets a unique rig silhouette. The fuel glyph (S10) stays
# flower-based on purpose - it is the WEAPON's icon, not the boss's.
const SIGIL_MOTIFS := {
	# twin parallel rings — the twin fangs
	"twin_fang": {"rings": [[1.18, 0.016, 12, 0.075, 63.0, 1.0],
			[1.34, 0.016, 12, 0.075, 63.0, 1.0]], "petals": 6,
			"core": {"type": "golden_spiral"}},
	# one wide ring, EIGHT fat beads — the 8-way burst
	"nova_burst": {"rings": [[1.30, 0.018, 8, 0.115, 63.0, 1.0]], "petals": 7,
			"core": {"type": "metatron"}},
	# elongated concentric ellipses — the lance
	"homing_lance": {"rings": [[1.20, 0.014, 10, 0.06, 45.0, 1.6],
			[0.96, 0.012, 6, 0.05, 45.0, 1.6]], "petals": 6,
			"core": {"type": "hexagram"}},
	# one ring, FIVE chunky beads — the volley
	"hydra_volley": {"rings": [[1.16, 0.020, 5, 0.105, 63.0, 1.0]], "petals": 5,
			"core": {"type": "pentagram"}},
	# three concentric thin rails — the lattice
	"lattice_beam": {"rings": [[1.05, 0.011, 4, 0.05, 63.0, 1.0],
			[1.20, 0.011, 4, 0.05, 63.0, 1.0],
			[1.35, 0.011, 4, 0.05, 63.0, 1.0]], "petals": 6,
			"core": {"type": "cube_cage"}},
	# spiral bead vortex — the refraction
	"prism_spiral": {"helix": [1.02, 1.34, 0.34, 22, 0.055], "petals": 6,
			"core": {"type": "triquetra"}},
	# ring of radially-stretched shards — the chorus
	"shard_chorus": {"rings": [[1.18, 0.012, 8, 0.05, 63.0, 1.0, 2.4]], "petals": 7,
			"core": {"type": "constellation"}},
	# one thin small ring + HOLLOW flower — the void
	"null_void": {"rings": [[0.90, 0.010, 8, 0.045, 63.0, 1.0]], "petals": 0,
			"core": {"type": "hex_frame"}},
}

# One beaded ring added to the rig; returns the MeshInstance3D.
func _sigil_ring(rig: Node3D, R: float, tube: float, beads: int, bead_r: float,
		stretch: float = 1.0) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	r.mesh = _raw_faceted_mesh(_beaded_ring_data(R, tube, beads, bead_r, stretch))
	r.material_override = _sigil_mat()
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(r)
	return r

func _build_sigils(mi: MeshInstance3D, wid: String = "") -> Dictionary:
	var rig := Node3D.new()
	mi.add_child(rig)
	var rings: Array = []
	var tilts: Array = []
	var aspects: Array = []
	var motif: Dictionary = SIGIL_MOTIFS.get(wid, {})
	if motif.is_empty():
		# fallback: the original G3.7b two-ring look (unknown / no weapon id)
		rings.append(_sigil_ring(rig, 1.18, 0.016, 12, 0.075))
		rings.append(_sigil_ring(rig, 1.02, 0.013, 8, 0.06))
		tilts = [1.05, -0.85]
		aspects = [1.0, 1.0]
	elif motif.has("helix"):
		var h: Array = motif["helix"]
		var hx := MeshInstance3D.new()
		hx.mesh = _raw_faceted_mesh(_spiral_beads_data(
				float(h[0]), float(h[1]), float(h[2]), int(h[3]), float(h[4])))
		hx.material_override = _sigil_mat()
		hx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(hx)
		rings.append(hx)
		tilts = [1.05]
		aspects = [1.0]
	else:
		for spec in motif["rings"]:
			var st := float(spec[6]) if spec.size() > 6 else 1.0
			rings.append(_sigil_ring(rig, float(spec[0]), float(spec[1]),
					int(spec[2]), float(spec[3]), st))
			tilts.append(deg_to_rad(float(spec[4])))
			aspects.append(float(spec[5]))
	var fl := MeshInstance3D.new()
	# N8b: the motif's sacred-geometry core takes the flower's slot when it
	# has one; legacy / unknown wids keep the classic rosette fallback.
	if motif.has("core"):
		fl.mesh = _raw_faceted_mesh(_core_data(motif["core"]))
	else:
		fl.mesh = _raw_faceted_mesh(_flower_data(0.8, 0.016, int(motif.get("petals", 6))))
	fl.material_override = _sigil_mat()
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(fl)
	# the weapon hue rides the flower (kept OUT of ring1 so the hp-ramp colour
	# language stays the boss's own; the flower is the weapon tell)
	var wcol: Color = Color(1.0, 0.85, 0.3)
	if Game.BOSS_WEAPONS.has(wid):
		wcol = Game.BOSS_WEAPONS[wid]["color"]
	return {"rig": rig, "rings": rings, "flower": fl,
			"tilts": tilts, "aspects": aspects, "wcol": wcol}

# G3.7b: beaded orbital ring — a thin torus with fused octahedron beads at
# evenly spaced angles. Bead size is scale-agnostic: the solid's verts are
# normalised against their own max length before placement.
# S9: `stretch` pulls each bead out along its own radius (spike/shard look) —
# the shard_chorus tell stretches its beads 2.4x.
func _beaded_ring_data(R: float, tube: float, beads: int, bead_r: float, stretch: float = 1.0) -> Dictionary:
	var d: Dictionary = _torus_data(R, tube, 72, 6)
	var verts: Array = d["verts"]
	var faces: Array = d["faces"]
	var octa: Dictionary = Fx3d.solid_data("octa")
	var om := 0.0
	for v in octa["verts"]:
		om = maxf(om, (v as Vector3).length())
	var bs := bead_r / maxf(om, 0.001)
	for i in beads:
		var ang := TAU * float(i) / float(beads)
		var c := Vector3(cos(ang) * R, sin(ang) * R, 0.0)
		var rad := Vector3(cos(ang), sin(ang), 0.0)
		var base := verts.size()
		for v in octa["verts"]:
			var vv: Vector3 = v as Vector3
			# decompose into radial + perpendicular; stretch the radial part
			var rv := vv.dot(rad)
			verts.append(c + (rad * rv * stretch + (vv - rad * rv)) * bs)
		for f in octa["faces"]:
			faces.append({"idx": [base + int(f["idx"][0]), base + int(f["idx"][1]), base + int(f["idx"][2])]})
	return {"verts": verts, "faces": faces}

# S9: spiral bead string (the prism_spiral tell) — beads marching along a
# helix: the angle winds `turns` times while the radius climbs r0 -> r1 and z
# weaves +-zamp. A string-of-pearls vortex, unmistakable in silhouette.
func _spiral_beads_data(r0: float, r1: float, zamp: float, beads: int, bead_r: float, turns: float = 1.5) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	var octa: Dictionary = Fx3d.solid_data("octa")
	var om := 0.0
	for v in octa["verts"]:
		om = maxf(om, (v as Vector3).length())
	var bs := bead_r / maxf(om, 0.001)
	for i in beads:
		var u := float(i) / float(beads)
		var ang := TAU * turns * u
		var R := lerpf(r0, r1, u)
		var c := Vector3(cos(ang) * R, sin(ang) * R, sin(u * TAU) * zamp)
		var base := verts.size()
		for v in octa["verts"]:
			verts.append(c + (v as Vector3) * bs)
		for f in octa["faces"]:
			faces.append({"idx": [base + int(f["idx"][0]), base + int(f["idx"][1]), base + int(f["idx"][2])]})
	return {"verts": verts, "faces": faces}

# --- N8b: per-boss sigil cores (sacred-geometry centrepieces) ----------------
# The S9 rig told WEAPONS apart with ring counts; N8b gives each BOSS its own
# centrepiece in the flower-of-life's slot. Every builder returns the shared
# {verts, faces} contract in rig units (extent ~<=0.85, like the flower it
# replaces), so _raw_faceted_mesh + _update_sigils drive them unchanged and
# the flower's precession/colour language carries over for free.

# Append one {verts, faces} part into an accumulator (index-offset safety).
func _append_part(verts: Array, faces: Array, part: Dictionary) -> void:
	var base := verts.size()
	for v in part["verts"]:
		verts.append(v)
	for fc in part["faces"]:
		var fi: Array = fc["idx"]
		faces.append({"idx": [base + int(fi[0]), base + int(fi[1]), base + int(fi[2])]})

# Thin box strut between two points (the rod-cage language). 8 verts, 12
# tris; winding is irrelevant (the sigil material is cull-disabled).
func _rod_data(a: Vector3, b: Vector3, r: float) -> Dictionary:
	var d := b - a
	var L := d.length()
	var dn := d / maxf(L, 1e-6)
	var h := Vector3.UP if absf(dn.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var u := dn.cross(h).normalized()
	var v := dn.cross(u).normalized()
	var verts: Array = []
	for k in [0.0, 1.0]:
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				verts.append(a + dn * (L * k) + u * (r * s1) + v * (r * s2))
	# index = k*4 + i*2 + j (s1 = [-1,1][i], s2 = [-1,1][j]); 6 quads
	var faces: Array = []
	for q in [[0, 1, 5, 4], [1, 3, 7, 5], [3, 2, 6, 7], [2, 0, 4, 6], [0, 2, 3, 1], [4, 5, 7, 6]]:
		faces.append({"idx": [q[0], q[1], q[2]]})
		faces.append({"idx": [q[0], q[2], q[3]]})
	return {"verts": verts, "faces": faces}

# One octahedron bead of radius bead_r centred at c (same bead normalisation
# as _beaded_ring_data / _spiral_beads_data: scale against the raw solid).
func _bead_at(c: Vector3, bead_r: float) -> Dictionary:
	var octa: Dictionary = Fx3d.solid_data("octa")
	var om := 0.0
	for v in octa["verts"]:
		om = maxf(om, (v as Vector3).length())
	var bs := bead_r / maxf(om, 0.001)
	var verts: Array = []
	for v in octa["verts"]:
		verts.append(c + (v as Vector3) * bs)
	return {"verts": verts, "faces": octa["faces"]}

# N8b twin-arm golden spiral: bead strings on r(th) = r0 * PHI^(2*th/PI),
# arms offset by TAU/arms. The twin arms are the twin-fang tell grown into
# the centrepiece; equal-dtheta steps give a constant ~14% radial ratio.
func _golden_spiral_data(r0: float, turns: float, beads: int, bead_r: float,
		arms: int = 2) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	var phi := (sqrt(5.0) + 1.0) / 2.0
	for arm in arms:
		var off := TAU * float(arm) / float(arms)
		for i in beads:
			var u := float(i) / float(beads)
			var th := TAU * turns * u + off
			# radius grows on the ARM-PHASE theta, not the offset one: both arms
			# keep the same extent (~0.83) and never pierce the rings
			var R := r0 * pow(phi, 2.0 * TAU * turns * u / PI)
			_append_part(verts, faces,
					_bead_at(Vector3(cos(th) * R, sin(th) * R, 0.0), bead_r))
	return {"verts": verts, "faces": faces}

# N8b Metatron's cube: the 13-circle Fruit-of-Life rosette (centre + two
# hexagonal rings at pr and 2*pr), every circle a real torus - same solid
# language as _flower_data, thirteenfold instead of seven.
func _metatron_data(pr: float, tube: float) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	var centers: Array = [Vector2.ZERO]
	for ring in [1.0, 2.0]:
		for i in 6:
			var a := TAU * float(i) / 6.0
			centers.append(Vector2(cos(a), sin(a)) * (pr * ring))
	for c in centers:
		var td := _torus_data(pr, tube, 24, 6)
		var shifted: Array = []
		for v in td["verts"]:
			shifted.append(Vector3(v.x + c.x, v.y + c.y, v.z))
		_append_part(verts, faces, {"verts": shifted, "faces": td["faces"]})
	return {"verts": verts, "faces": faces}

# N8b rod cage around a regular polygon. `skip` chords join every skip-th
# vertex instead of neighbours (sides=5, skip=2 = pentagram); `phase` rotates
# the frame; optional vertex beads + one optional centre bead.
func _poly_cage_data(R: float, sides: int, rod_r: float, skip: int = 1,
		phase: float = 0.0, beads: int = 0, bead_r: float = 0.0,
		centre_bead := false) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	var pts: Array = []
	for i in sides:
		var a := phase + TAU * float(i) / float(sides)
		pts.append(Vector3(cos(a) * R, sin(a) * R, 0.0))
	for i in sides:
		_append_part(verts, faces, _rod_data(pts[i], pts[(i + skip) % sides], rod_r))
	if beads > 0:
		for p in pts:
			_append_part(verts, faces, _bead_at(p, bead_r))
	if centre_bead:
		_append_part(verts, faces, _bead_at(Vector3.ZERO, bead_r))
	return {"verts": verts, "faces": faces}

# N8b nested cube cages (the lattice tell grown into a frame): 8 corners,
# 12 edges each - edges are corner pairs differing in exactly one axis.
func _cube_cage_data(half: float, rod_r: float) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	var corners: Array = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				corners.append(Vector3(sx, sy, sz) * half)
	for i in corners.size():
		for j in range(i + 1, corners.size()):
			var d: Vector3 = (corners[i] - corners[j]).abs()
			var diffs := 0
			if d.x > 0.001:
				diffs += 1
			if d.y > 0.001:
				diffs += 1
			if d.z > 0.001:
				diffs += 1
			if diffs == 1:
				_append_part(verts, faces, _rod_data(corners[i], corners[j], rod_r))
	return {"verts": verts, "faces": faces}

# N8b triquetra: three interlocked circles (centres at distance pr, 120 deg
# apart - each passes through the origin) + a centre bead. The refraction
# tell grown into a trinity knot.
func _triquetra_data(pr: float, tube: float, bead_r: float) -> Dictionary:
	var verts: Array = []
	var faces: Array = []
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 2.0
		var c := Vector2(cos(a), sin(a)) * pr
		var td := _torus_data(pr, tube, 24, 6)
		var shifted: Array = []
		for v in td["verts"]:
			shifted.append(Vector3(v.x + c.x, v.y + c.y, v.z))
		_append_part(verts, faces, {"verts": shifted, "faces": td["faces"]})
	_append_part(verts, faces, _bead_at(Vector3.ZERO, bead_r))
	return {"verts": verts, "faces": faces}

# N8b the Big Dipper: 7 star beads + rods down the handle and around the
# bowl (chart coords, x right / y up; normalised to `radius` extent). The
# chorus sings seven stars into the void.
const DIPPER_STARS := [
	Vector2(1.00, 0.10), Vector2(0.80, 0.30), Vector2(0.60, 0.44),
	Vector2(0.44, 0.52), Vector2(0.06, 0.58), Vector2(0.10, 0.88),
	Vector2(0.42, 0.80)]
const DIPPER_RODS := [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 3]]

func _constellation_data(stars: Array, rods: Array, radius: float,
		bead_r: float, rod_r: float) -> Dictionary:
	var vmin := Vector2(INF, INF)
	var vmax := Vector2(-INF, -INF)
	for s in stars:
		var sv: Vector2 = s
		vmin.x = minf(vmin.x, sv.x)
		vmin.y = minf(vmin.y, sv.y)
		vmax.x = maxf(vmax.x, sv.x)
		vmax.y = maxf(vmax.y, sv.y)
	var ctr := (vmin + vmax) / 2.0
	var sc := radius / maxf(maxf(vmax.x - vmin.x, vmax.y - vmin.y), 0.001)
	var verts: Array = []
	var faces: Array = []
	var pts: Array = []
	for s in stars:
		var sv: Vector2 = s
		pts.append(Vector3((sv.x - ctr.x) * sc, (sv.y - ctr.y) * sc, 0.0))
	for pr in rods:
		_append_part(verts, faces,
				_rod_data(pts[int(pr[0])], pts[int(pr[1])], rod_r))
	for p in pts:
		_append_part(verts, faces, _bead_at(p, bead_r))
	return {"verts": verts, "faces": faces}

# N8b: build a motif core from its table spec. Unknown / missing type falls
# back to the classic six-petal flower - the same contract as the rig's
# empty-motif path, so a half-written table can never crash a boss spawn.
func _core_data(spec: Dictionary) -> Dictionary:
	match str(spec.get("type", "")):
		"golden_spiral":
			# r0*PHI^(2*th/PI) over 1.25 turns -> extent ~0.83
			return _golden_spiral_data(0.075, 1.25, 18, 0.032, 2)
		"metatron":
			return _metatron_data(0.27, 0.016)
		"hexagram":
			# up triangle + down triangle (60 deg apart), vertex beads
			var t1 := _poly_cage_data(0.80, 3, 0.020, 1, PI / 2.0, 3, 0.05)
			var t2 := _poly_cage_data(0.80, 3, 0.020, 1, PI / 2.0 + PI / 3.0, 3, 0.05)
			return _merge_data(t1, t2)
		"pentagram":
			return _poly_cage_data(0.78, 5, 0.020, 2, PI / 2.0, 5, 0.05)
		"cube_cage":
			return _merge_data(_cube_cage_data(0.72, 0.020), _cube_cage_data(0.40, 0.015))
		"triquetra":
			return _triquetra_data(0.42, 0.016, 0.05)
		"constellation":
			return _constellation_data(DIPPER_STARS, DIPPER_RODS, 0.80, 0.045, 0.014)
		"hex_frame":
			# flat-top hex cage + ONE bead held in the void at centre
			return _merge_data(_poly_cage_data(0.78, 6, 0.020, 1, PI / 6.0),
					_bead_at(Vector3.ZERO, 0.06))
	return _flower_data(0.8, 0.016, 6)

# G3.7: per-frame sigil drive. Spin angles come ACCUMULATED from the boss
# (boss_visual), so the telegraph rate swell can never whip the rings around
# the way t*rate(t) did. Colour/flare/burst mirror the boss's own state.
func _update_sigils(n: Node2D, s: Dictionary) -> void:
	if not n.has_method("boss_visual"):
		return
	var v: Dictionary = n.boss_visual()
	var col: Color = v.get("col", Color(1.0, 0.85, 0.3))
	var glow := float(v.get("glow", 0.0))
	var die := float(v.get("die", 0.0))
	var t := float(Time.get_ticks_msec()) * 0.001
	var burst := 1.0 + die * 0.9
	var rig: Node3D = s["rig"]
	var rings: Array = s["rings"]
	var tilts: Array = s["tilts"]
	var aspects: Array = s["aspects"]
	var fl: MeshInstance3D = s["flower"]
	# the whole assembly turns slowly as ONE mechanism ...
	rig.basis = Basis(Vector3(0.0, 1.0, 0.0), t * 0.06)
	# ... while each ring keeps its motif tilt + accumulated spin. S9: one
	# shared tilt wobble for ALL rings, so the twin_fang parallel pair stays
	# parallel; alternate rings ride s1/s2 so multi-ring motifs counter-rotate.
	var wob := 0.10 * sin(t * 0.21)
	for i in rings.size():
		var r: MeshInstance3D = rings[i]
		var spin: float = float(v.get("s1", 0.0)) if i % 2 == 0 else float(v.get("s2", 0.0))
		r.basis = Basis(Vector3.RIGHT, float(tilts[i]) + wob) * Basis(Vector3(0, 0, 1), spin)
		r.scale = Vector3(float(aspects[i]), 1.0, 1.0) * burst
	# the flower rides its OWN tilted orbital plane through the core centre:
	# the opaque core occludes its far half (never blots out the boss), and the
	# tilt + precession + spin read as a real 3-D orbit, not a stuck-on hat.
	# P4b: the plane now PRECESSES about world Y (t*0.4, ~16 s/revolution) on
	# top of the tilt wobble — the in-plane spin alone was invisible (the
	# pattern is 7-fold symmetric) and the ±0.22 rad wobble alone was too slow
	# to read, so the rig looked static. Constant-rate yaw can't teleport.
	fl.basis = Basis(Vector3.UP, t * 0.4) \
			* Basis(Vector3.RIGHT, 0.62 + 0.3 * sin(t * 0.17)) \
			* Basis(Vector3(0, 0, 1), float(v.get("sf", 0.0)))
	fl.scale = Vector3.ONE * (1.0 + die * 0.4)
	# colour language: first ring = boss colour, the rest = complement, flower
	# = the WEAPON hue (S9 tell). G3.7b: all dimmed — the first pass washed the
	# boss out completely.
	var col2 := Color.from_hsv(fposmod(Fx3d.color_hue(col) + 0.45, 1.0), 0.75, 1.0)
	var wcol: Color = s.get("wcol", Color(1.0, 0.85, 0.3))
	var colf := wcol.lerp(Color.WHITE, 0.3)
	var a := clampf(1.0 - die, 0.0, 1.0)
	for i in rings.size():
		var rc: Color = col if i == 0 else col2
		var m: StandardMaterial3D = rings[i].material_override
		m.albedo_color = Color(rc.r, rc.g, rc.b, (0.55 if i == 0 else 0.45) * a)
		m.emission = rc
		m.emission_energy_multiplier = ((0.3 if i == 0 else 0.25) + glow * 0.9) * a
	var mf: StandardMaterial3D = fl.material_override
	mf.albedo_color = Color(colf.r, colf.g, colf.b, 0.5 * a)
	mf.emission = colf
	mf.emission_energy_multiplier = (0.35 + glow * 1.0) * a

# S10: concatenate two {verts, faces} sigil parts into one mesh payload.
# Face indices offset by the first part's vertex count; an optional basis
# pre-transforms part b (ring tilts bake into the geometry). Sigil parts are
# all built in the same local units, so a merged glyph renders identically to
# a stack of separate MeshInstances - but ONE mesh means ONE draw call.
func _merge_data(a: Dictionary, b: Dictionary, xf := Basis()) -> Dictionary:
	var verts: Array = (a["verts"] as Array).duplicate()
	var base := verts.size()
	var faces: Array = (a["faces"] as Array).duplicate()
	for v in b["verts"]:
		verts.append(xf * (v as Vector3))
	for f in b["faces"]:
		var fi: Array = f["idx"]
		faces.append({"idx": [int(fi[0]) + base, int(fi[1]) + base, int(fi[2]) + base]})
	return {"verts": verts, "faces": faces}

# S10: the fuel-cell sigil glyph - the motif's flower (petal count) with the
# motif's beaded rings fused around it, tilted per the rig layout so the
# silhouette keeps the orbital read at pickup size. Everything scales down by
# FUEL_SIGIL_SCALE from the boss-rig units. Unknown wid falls back to the
# classic six-petal rosette + twin rings (the G3.7b boss look).
const FUEL_SIGIL_SCALE := 0.55
func _fuel_sigil_mesh(wid: String) -> ArrayMesh:
	var motif: Dictionary = SIGIL_MOTIFS.get(wid, {})
	var petals: int = int(motif.get("petals", 6))
	var data := _flower_data(FUEL_SIGIL_SCALE, 0.02, petals)
	if motif.has("helix"):
		var h: Array = motif["helix"]
		data = _merge_data(data, _spiral_beads_data(
				float(h[0]) * FUEL_SIGIL_SCALE, float(h[1]) * FUEL_SIGIL_SCALE,
				float(h[2]) * FUEL_SIGIL_SCALE, int(h[3]), float(h[4]) * FUEL_SIGIL_SCALE))
	else:
		var rings: Array = motif.get("rings", [])
		if rings.is_empty():
			# G3.7b fallback pair, same layout as _build_sigils
			rings = [[1.18, 0.016, 12, 0.075, 63.0, 1.0], [1.02, 0.013, 8, 0.06, 63.0, 1.0]]
		for spec in rings:
			data = _merge_data(data,
					_beaded_ring_data(float(spec[0]) * FUEL_SIGIL_SCALE,
							float(spec[1]) * FUEL_SIGIL_SCALE, int(spec[2]),
							float(spec[3]) * FUEL_SIGIL_SCALE,
							float(spec[6]) if spec.size() > 6 else 1.0),
					Basis(Vector3.RIGHT, deg_to_rad(float(spec[4]))))
	return _raw_faceted_mesh(data)

# ============================================================
# S9: SIGIL-BLOOM LEVEL-CLEAR CEREMONY — when a boss dies the wave does not
# just banner over: a giant sigil rig (flower + twin beaded rings, motif
# petals for the dead boss's weapon) unfolds at the kill site in the weapon's
# hue, spins down and dissolves over CER_DUR. "Dissolve-to-sigil", the parked
# transition idea — same parametric geometry as the boss rigs, so the boss's
# aura language and the level-clear moment are ONE visual family.
# Real-time driven from _process (presentation, not sim).
# ============================================================
const CER_DUR := 1.8
const CER_MAX := 3           # concurrent cap: duo bosses + a fast re-kill
var _ceremonies: Array = []  # {"rig", "mats", "tilt", "ang", "t"}

func sigil_bloom(pos: Vector2, col: Color, wid: String = "",
		 scl := 1.0, dur := CER_DUR, fast := false) -> void:
	if _ceremonies.size() >= CER_MAX:
		return
	var rig := Node3D.new()
	var mats: Array = []
	var motif: Dictionary = SIGIL_MOTIFS.get(wid, {})
	var petals: int = int(motif.get("petals", 6))
	var fl := MeshInstance3D.new()
	fl.mesh = _raw_faceted_mesh(_flower_data(1.0, 0.02, petals))
	var fm := _sigil_mat()
	fl.material_override = fm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(fl)
	mats.append(fm)
	for spec in [[1.15, 0.02, 12, 0.05], [1.32, 0.02, 8, 0.045]]:
		var r := MeshInstance3D.new()
		r.mesh = _raw_faceted_mesh(_beaded_ring_data(
				float(spec[0]), float(spec[1]), int(spec[2]), float(spec[3])))
		var rm := _sigil_mat()
		r.material_override = rm
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(r)
		mats.append(rm)
	add_child(rig)
	var w: Vector3 = arena_to_world(pos)
	rig.global_position = w + Vector3.UP * 1.1
	# leaned back ~58deg so the floor cam reads the mandala face-on
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-58.0))
	rig.basis = tilt
	for m in mats:
		(m as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.0)
		(m as StandardMaterial3D).emission = col
	_ceremonies.append({"rig": rig, "mats": mats, "tilt": tilt, "ang": 0.0,
			"t": 0.0, "scl": scl, "dur": dur, "fast": fast})

# S10: the level-UP moment gets the same dissolve-to-sigil language at pickup
# scale - a small, short bloom at the ship instead of the boss-kill giant.
func levelup_bloom(pos: Vector2, col: Color) -> void:
	# N8a: shrunk 0.45/1.15 -> 0.28/0.8 + flagged fast-fade — the level-up pop
	# was competing with the wave-clear ceremony; it should snap, not bloom.
	sigil_bloom(pos, col, "", 0.28, 0.8, true)

func _sync_ceremonies(delta: float) -> void:
	var i := _ceremonies.size() - 1
	while i >= 0:
		var c: Dictionary = _ceremonies[i]
		var rig: Node3D = c["rig"]
		if not is_instance_valid(rig):
			_ceremonies.remove_at(i)
			i -= 1
			continue
		c["t"] = float(c["t"]) + delta
		var dur := float(c.get("dur", CER_DUR))
		var scl := float(c.get("scl", 1.0))
		var k := clampf(float(c["t"]) / dur, 0.0, 1.0)
		# unfold: fast ease-out scale-up + spin that winds down as it dissolves
		var ease := 1.0 - pow(1.0 - k, 3.0)
		rig.scale = Vector3.ONE * lerpf(0.15, 2.4, ease) * scl
		c["ang"] = float(c["ang"]) + delta * (2.6 - 1.8 * k)
		rig.basis = Basis(Vector3.UP, float(c["ang"])) * (c["tilt"] as Basis)
		# alpha in fast (first 15%), out over the back half — N8a: a flagged
		# small bloom (level-up) starts fading at 30% so it snaps away quicker
		var fs := 0.3 if bool(c.get("fast", false)) else 0.5
		var a := minf(k / 0.15, 1.0) * clampf(1.0 - (k - fs) / (1.0 - fs), 0.0, 1.0)
		for m in c["mats"]:
			var sm: StandardMaterial3D = m
			sm.albedo_color.a = 0.85 * a
			sm.emission_energy_multiplier = 1.4 * a
		if k >= 1.0:
			rig.queue_free()
			_ceremonies.remove_at(i)
		i -= 1

# ============================================================
# N5: SHIP-COLLAPSE singularity death rig — the odd-region death variant.
# The ship crumples into a collapsing black hole, riding the #36 black-hole
# visual language: a pure-dark event-horizon core with two bright violet
# accretion rims that wind up as the hole closes. Real-time driven from
# _process like the ceremonies; when the rig retires it fires `done`
# (main's implosion burst + sound). Standalone root (freed by us).
# ============================================================
const COLLAPSE_DUR := 0.6
var _collapses: Array = []  # {"rig", "core", "rims", "cm", "rmats", "t", "dur", "ang", "done"}

func ship_collapse(pos: Vector2, done: Callable = Callable()) -> void:
	var rig := Node3D.new()
	add_child(rig)
	# event-horizon core: unshaded near-black sphere, fades in fast
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 24
	sm.rings = 16
	core.mesh = sm
	core.scale = Vector3.ONE * 0.55
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.albedo_color = Color(0.01, 0.0, 0.02, 0.0)
	core.material_override = cm
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(core)
	# accretion rims: two violet edge-cage rings (same wire language as the
	# bulwark shield rings), spun fast as the hole closes
	var rv: Array = []
	var re: Array = []
	for i in 48:
		var ra := TAU * float(i) / 48.0
		rv.append(Vector3(cos(ra), sin(ra), 0.0))
		re.append([i, (i + 1) % 48])
	var rims: Array = []
	var rmats: Array = []
	var rcols := [Color(0.75, 0.5, 1.0), Color(0.55, 0.35, 1.0)]
	for i in 2:
		var r := MeshInstance3D.new()
		r.mesh = _edge_cage(rv, re, rcols[i])
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(r)
		rims.append(r)
		rmats.append(r.mesh.surface_get_material(0))
	rig.global_position = arena_to_world(pos) + Vector3.UP * (FLOOR_LIFT + 0.10)
	_collapses.append({"rig": rig, "core": core, "rims": rims, "cm": cm,
				"rmats": rmats, "t": 0.0, "dur": COLLAPSE_DUR, "ang": 0.0,
				"done": done})

func _sync_collapses(delta: float) -> void:
	var i := _collapses.size() - 1
	while i >= 0:
		var c: Dictionary = _collapses[i]
		var rig: Node3D = c["rig"]
		if not is_instance_valid(rig):
			_collapses.remove_at(i)   # world torn down: no implosion, just clean
			i -= 1
			continue
		c["t"] = float(c["t"]) + delta
		var k := clampf(float(c["t"]) / float(c["dur"]), 0.0, 1.0)
		# crumple: the scale falls fast (ease-in) while the rims wind up
		rig.scale = Vector3.ONE * lerpf(0.55, 0.03, pow(k, 1.7))
		c["ang"] = float(c["ang"]) + delta * (5.0 + 40.0 * k)
		var rims: Array = c["rims"]
		(rims[0] as MeshInstance3D).basis = Basis(Vector3.RIGHT, 1.2) * Basis(Vector3.UP, float(c["ang"]))
		(rims[1] as MeshInstance3D).basis = Basis(Vector3.RIGHT, -0.8) * Basis(Vector3.UP, -float(c["ang"]) * 0.7)
		# core fades in over the first ~18%; rims hold bright until the last 30%
		var cm: StandardMaterial3D = c["cm"]
		cm.albedo_color.a = minf(k / 0.18, 1.0) * 0.97
		var ra := 0.9 * clampf(1.0 - maxf(k - 0.7, 0.0) / 0.3, 0.0, 1.0)
		for m in c["rmats"]:
			var rm: StandardMaterial3D = m
			if rm != null:
				rm.emission_energy_multiplier = 1.2 + 1.6 * (0.4 + 0.6 * ra)
		if k >= 1.0:
			var done: Callable = c.get("done", Callable())
			if done.is_valid():
				done.call()
			rig.queue_free()
			_collapses.remove_at(i)
		i -= 1

# P3: bulwark shield-ring rig — two tilted wire rings orbiting the tank. The
# circles are built once (48 segments, radius 1.0 -> normalized to the same
# 2.0-diameter convention as every solid, then scaled per-ring to hug just
# OUTSIDE the dodeca hull). Parented to the proxy so they inherit position +
# scale; each ring precesses on its own tilted plane (_update_shield_rings).
func _build_shield_rings(mi: MeshInstance3D) -> Dictionary:
	var verts: Array = []
	var edges: Array = []
	var N := 48
	for i in N:
		var a := TAU * float(i) / float(N)
		verts.append(Vector3(cos(a), sin(a), 0.0))
		edges.append([i, (i + 1) % N])
	var out := {"rig": mi}
	var cols := [Color(0.55, 0.82, 1.0), Color(0.72, 0.58, 1.0)]
	var scls := [1.45, 1.62]
	for i in 2:
		var r := MeshInstance3D.new()
		r.mesh = _edge_cage(verts, edges, cols[i])
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.scale = Vector3.ONE * scls[i]
		mi.add_child(r)
		out["ring%d" % (i + 1)] = r
	return out

# P3: per-frame shield-ring drive — independent precession + damage flare.
# The rings flare when the bulwark soaks a hit (hit_flash 1 -> 0 decay), so
# damage reads on the tank without touching the 2-D draw path.
func _update_shield_rings(n: Node2D, s: Dictionary) -> void:
	var r1: MeshInstance3D = s["ring1"]
	var r2: MeshInstance3D = s["ring2"]
	if r1 == null or not is_instance_valid(r1) or not is_instance_valid(r2):
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	r1.basis = Basis(Vector3.RIGHT, 1.15 + 0.22 * sin(t * 0.40)) * Basis(Vector3(0, 0, 1), t * 0.55)
	r2.basis = Basis(Vector3.RIGHT, -0.75 + 0.20 * cos(t * 0.31)) * Basis(Vector3(0, 0, 1), -t * 0.38)
	var hitf := 0.0
	if n.get("hit_flash") != null:
		hitf = float(n.get("hit_flash"))
	# _edge_cage bakes its material onto the mesh surface (no material_override)
	var m1 := r1.mesh.surface_get_material(0) as StandardMaterial3D
	var m2 := r2.mesh.surface_get_material(0) as StandardMaterial3D
	if m1 != null:
		m1.emission_energy_multiplier = 1.2 + hitf * 3.0
	if m2 != null:
		m2.emission_energy_multiplier = 1.2 + hitf * 3.0


# --- G4a: pooled 3-D particles -------------------------------------------------
# The 2-D Particle sim stays authoritative (position/vel/life in arena px, all
# spawn sites unchanged); this is purely the draw layer. Dots/trails/sparks pack
# into one additive disc-billboard MultiMesh, shockwave rings into an annulus
# MultiMesh. main hands us its live array once (particle_src); _process packs it
# every frame onto the gameplay plane via arena_to_world, same convention as
# entity proxies. Fades are premultiplied into the instance RGB so the falloff
# is correct under either additive-blend semantics.
var particle_src: Array = []           # main's live particle array (set once)
var _pm_disc: MultiMeshInstance3D
var _pm_ring: MultiMeshInstance3D
const PM_DISC_MAX := 2048
const PM_RING_MAX := 160

# Test seam: ballistic arc lift for floor sparks — peaks mid-life (f=0.5).
# Extracted because the headless renderer discards MultiMeshInstance
# transform readbacks (set_instance_transform -> get_instance_transform
# returns zeros), so headless tests must verify the arc law directly
# instead of reading the pool back.
func particle_arc_lift(frac: float) -> float:
	var tf := 1.0 - clampf(frac, 0.0, 1.0)
	return 4.0 * tf * (1.0 - tf) * 22.0 * FLOOR_S

func _sync_particles() -> void:
	if _pm_disc == null:
		if particle_src.is_empty():
			return
		_ensure_particle_pool()
	var u := FLOOR_S if mode_3d else _px2u
	# P2: on the floor, particle quads lie FLAT on the arena plane - shockwaves
	# are floor rings, bullet trails are floor glow - instead of billboards
	# facing a camera-locked plane. Scales use FLOOR_S so particles match the
	# entities' world size (the old _px2u plane scale shrank them ~3x).
	var flat := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP) if mode_3d else Basis()
	var nd := 0
	var nr := 0
	for p in particle_src:
		if p.life <= 0 or not is_instance_valid(p):
			continue
		var f := clampf(float(p.life) / float(p.max_life), 0.0, 1.0)
		# premultiply the fade into RGB (additive-safe) and keep alpha in sync
		var c := Color(p.col.r * f, p.col.g * f, p.col.b * f, f)
		if p.as_ring:
			if nr >= PM_RING_MAX:
				continue
			# expanding shockwave: same radius law as the old 2-D arc draw
			var r: float = p.size * (1.0 + (1.0 - f) * 5.0)
			var xr := Transform3D(flat, arena_to_world(p.position)
					+ (Vector3.UP if mode_3d else cam.basis.z) * 0.004)
			# annulus band sits at 0.7 of the half-extent -> quad ~ r * 2.857 wide
			xr.basis = xr.basis.scaled(Vector3(r * 2.857 * u, r * 2.857 * u, 1.0))
			_pm_ring.multimesh.set_instance_transform(nr, xr)
			_pm_ring.multimesh.set_instance_color(nr, c)
			nr += 1
			continue
		if nd >= PM_DISC_MAX:
			continue
		var xd := Transform3D()
		if p.as_spark:
			# hit-spark streak: elongated quad along the velocity, head at the
			# particle, tail trailing behind (old 2-D drew a line + bright head)
			var vl: float = p.vel.length()
			# P2: floor-mode sparks ride a ballistic arc - lift peaks mid-life -
			# so kill bursts read as physical debris bouncing off the plane.
			var lift := Vector3.ZERO
			if mode_3d:
				lift = Vector3.UP * particle_arc_lift(f)
			if vl > 0.01:
				var dir: Vector2 = p.vel / vl
				var len_px: float = vl * 0.55 + 1.6
				if mode_3d:
					# streak lies flat on the floor, pointed along the flight dir
					# (x flipped to match the mirrored arena->world floor mapping)
					var d3 := Vector3(-dir.x, 0.0, -dir.y).normalized()
					var side := Vector3.UP.cross(d3).normalized()
					xd.basis = Basis(d3 * (len_px * u), side * (2.4 * u),
							Vector3.UP * u)
					var ctr3 := arena_to_world(p.position) + lift
					ctr3 -= d3 * (len_px * 0.5 * u)
					xd.origin = ctr3 + Vector3.UP * 0.004
				else:
					var xw := (cam.basis * Vector3(-dir.x, dir.y, 0.0)).normalized()
					var pw := (cam.basis * Vector3(dir.y, dir.x, 0.0)).normalized()
					var ctr: Vector2 = p.position + Vector2(-dir.x, -dir.y) * (len_px * 0.5)
					xd.basis = Basis(xw * (len_px * u), pw * (2.4 * u), cam.basis.z)
					xd.origin = arena_to_world(ctr) + cam.basis.z * 0.003
			else:
				xd = Transform3D(flat,
					arena_to_world(p.position) + lift
					+ (Vector3.UP if mode_3d else cam.basis.z) * 0.004)
				xd.basis = xd.basis.scaled(Vector3(2.0 * u, 2.0 * u, 1.0))
		else:
			# dot/trail: soft halo + bright core collapse into one disc sprite
			var r2: float = p.size * (0.4 + f)
			xd = Transform3D(flat, arena_to_world(p.position)
				+ (Vector3.UP if mode_3d else cam.basis.z) * 0.004)
			xd.basis = xd.basis.scaled(Vector3(r2 * 3.0 * u, r2 * 3.0 * u, 1.0))
		_pm_disc.multimesh.set_instance_transform(nd, xd)
		_pm_disc.multimesh.set_instance_color(nd, c)
		nd += 1
	_pm_disc.multimesh.visible_instance_count = nd
	_pm_ring.multimesh.visible_instance_count = nr

func _ensure_particle_pool() -> void:
	if _pm_disc != null and is_instance_valid(_pm_disc):
		return
	var quad := _billboard_quad()
	_pm_disc = _particle_pool(quad, _disc_fade_tex(), PM_DISC_MAX, "PMDisc")
	_pm_ring = _particle_pool(quad, _annulus_tex(), PM_RING_MAX, "PMRing")

func _particle_pool(quad: ArrayMesh, tex: ImageTexture,
		n: int, nm: String) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = n
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi

# Unit quad in the XY plane (faces the camera-locked gameplay plane when its
# basis is cam.basis; particles never rotate out of plane).
func _billboard_quad() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var verts := PackedVector3Array([
		Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0),
		Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0)])
	var norms := PackedVector3Array([
		Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)])
	var uvs := PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

# Soft radial glow with the falloff baked into RGB (alpha left at 1) so the
# additive fade survives either blend semantics.
func _disc_fade_tex() -> ImageTexture:
	var W := 64
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	for y in W:
		var dy := float(y) / float(W - 1) - 0.5
		for x in W:
			var dx := float(x) / float(W - 1) - 0.5
			var d := sqrt(dx * dx + dy * dy) * 2.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a   # tighter core, softer halo (bloom picks the bright centre)
			img.set_pixel(x, y, Color(a, a, a, 1.0))
	return ImageTexture.create_from_image(img)

# Bright thin annulus at 0.7 of the half-extent, soft on both sides.
func _annulus_tex() -> ImageTexture:
	var W := 128
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	for y in W:
		var dy := float(y) / float(W - 1) - 0.5
		for x in W:
			var dx := float(x) / float(W - 1) - 0.5
			var d := sqrt(dx * dx + dy * dy) * 2.0
			var a := clampf(1.0 - abs(d - 0.7) * 5.0, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(a, a, a, 1.0))
	return ImageTexture.create_from_image(img)

