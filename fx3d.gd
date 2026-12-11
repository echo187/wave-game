@tool
class_name Fx3d
extends RefCounted
# Shared 3D-projected sacred-geometry helpers (drawn onto any CanvasItem).
# Gives the ship, enemies and backdrop one consistent "hologram" 3D look.

static func rot3(v: Vector3, ax: float, ay: float, az: float) -> Vector3:
	var cz := cos(az)
	var sz := sin(az)
	var x1 := v.x * cz - v.y * sz
	var y1 := v.x * sz + v.y * cz
	var cy := cos(ay)
	var sy := sin(ay)
	var x2 := x1 * cy + y1 * sy
	var z2 := -x1 * sy + y1 * cy
	var cx := cos(ax)
	var sx := sin(ax)
	var y3 := y1 * cx - z2 * sx
	var z3 := y1 * sx + z2 * cx
	return Vector3(x2, y3, z3)

static func _tetra_verts(down: bool) -> Array:
	if down:
		return [Vector3(1, -1, 1), Vector3(1, 1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, 1)]
	return [Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)]

static func _edges() -> Array:
	return [[0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3]]

# --- Depth-aware rendering core ---------------------------------------------
# Projecting keeps z so edges/faces can be shaded by depth and sorted far->near.

# G0.4 single source of truth for scene lighting: every shaded path below (tetra/
# merkaba, dart, sierp, chroma) reads this one vector, and the background agrees —
# the sun sits at 0.86 * WIDTH (background.gd _draw_sun), so the key light comes
# from the upper-right, camera side.
static var LIGHT_DIR := Vector3(0.4, -0.65, -0.65).normalized()  # upper-right, camera side
static var _face_cache := {}

static func _project_full(verts: Array, ax: float, ay: float, az: float, center: Vector2, size: float, persp: float) -> Array:
	var out := []
	for v in verts:
		var rv := rot3(v, ax, ay, az)
		var z := rv.z
		var p: Vector2
		if persp <= 0.0:
			# orthographic: rigid rotation, no perspective warp (no paper-flip)
			p = center + Vector2(rv.x, rv.y) * size
		else:
			# clamp the denominator: a tumbling vertex reaching z ~= -persp used to
			# divide by ~0 and spike off-screen (powerup "rotation spike" bug)
			var s := 1.0 / maxf(z + persp, 0.4)
			p = center + Vector2(rv.x, rv.y) * s * size
		out.append({"p": p, "z": z})
	return out

# Generic convex-polyhedron face extraction (cached per vertex set).
# Returns [{idx: Array[int], n: Vector3 (outward), c: Vector3 (centroid)}, ...]
static func _face_data(verts: Array) -> Array:
	var key := "%d|%s|%s" % [verts.size(), str(verts[0]), str(verts[verts.size() - 1])]
	if _face_cache.has(key):
		return _face_cache[key]
	var n := verts.size()
	var adj: Array = []
	for i in n:
		adj.append([])
	var min_d := INF
	for i in n:
		for j in range(i + 1, n):
			var d: float = (verts[i] as Vector3).distance_to(verts[j] as Vector3)
			if d < min_d:
				min_d = d
	for i in n:
		for j in range(i + 1, n):
			var d: float = (verts[i] as Vector3).distance_to(verts[j] as Vector3)
			if absf(d - min_d) < 0.05:
				adj[i].append(j)
				adj[j].append(i)
	# Each vertex's neighbors form a ring; consecutive pairs define face corners.
	var groups := {}
	for i in n:
		var a := (verts[i] as Vector3).normalized()
		var helper := Vector3(1.0, 0.0, 0.0) if absf(a.x) < 0.9 else Vector3(0.0, 1.0, 0.0)
		var u := a.cross(helper).normalized()
		var w := a.cross(u)
		var neigh := []
		for j in adj[i]:
			var dv: Vector3 = (verts[j] as Vector3) - (verts[i] as Vector3)
			neigh.append({"ang": atan2(dv.dot(w), dv.dot(u)), "j": int(j)})
		neigh.sort_custom(func(p, q): return float(p["ang"]) < float(q["ang"]))
		var m := neigh.size()
		for k in m:
			var j2: int = int(neigh[k]["j"])
			var l2: int = int(neigh[(k + 1) % m]["j"])
			var nn := ((verts[j2] as Vector3) - (verts[i] as Vector3)).cross((verts[l2] as Vector3) - (verts[i] as Vector3)).normalized()
			var fc := ((verts[i] as Vector3) + (verts[j2] as Vector3) + (verts[l2] as Vector3)) / 3.0
			if nn.dot(fc) < 0.0:
				nn = -nn
			var fkey := "%d_%d_%d" % [int(nn.x * 100.0), int(nn.y * 100.0), int(nn.z * 100.0)]
			if not groups.has(fkey):
				groups[fkey] = {"verts": {}, "n": nn}
			groups[fkey]["verts"][i] = true
			groups[fkey]["verts"][j2] = true
			groups[fkey]["verts"][l2] = true
	var out := []
	for fkey in groups:
		var g: Dictionary = groups[fkey]
		var nrm: Vector3 = g["n"]
		var vs: Array = (g["verts"] as Dictionary).keys()
		var cvec := Vector3.ZERO
		for i in vs:
			cvec += verts[i] as Vector3
		cvec /= float(vs.size())
		var helper2 := Vector3(1.0, 0.0, 0.0) if absf(nrm.x) < 0.9 else Vector3(0.0, 1.0, 0.0)
		var u2 := nrm.cross(helper2).normalized()
		var w2 := nrm.cross(u2)
		var order := []
		for i in vs:
			var dv: Vector3 = (verts[i] as Vector3) - cvec
			order.append({"ang": atan2(dv.dot(w2), dv.dot(u2)), "i": int(i)})
		order.sort_custom(func(p, q): return float(p["ang"]) < float(q["ang"]))
		var idx := []
		for o in order:
			idx.append(int(o["i"]))
		out.append({"idx": idx, "n": nrm, "c": cvec})
	_face_cache[key] = out
	return out

# Core face fill: items = [{idx: Array[int], z: float, shade: float}], already culled.
# Far->near order, Lambert-lit, depth fade; alpha scales with col.a.
static func _faces_fill(c: CanvasItem, items: Array, proj: Array, zmin: float, zr: float, col: Color, face_alpha: float, depth: float) -> void:
	if face_alpha <= 0.0 or col.a <= 0.0:
		return
	items.sort_custom(func(p, q): return float(p["z"]) > float(q["z"]))
	for it in items:
		var pts := PackedVector2Array()
		for i in it["idx"]:
			pts.append(proj[int(i)]["p"])
		# skip near-degenerate (edge-on) projections: earcut can't triangulate them
		var area := 0.0
		for i in pts.size():
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[(i + 1) % pts.size()]
			area += p0.x * p1.y - p1.x * p0.y
		if absf(area) * 0.5 < 2.0:
			continue
		var d := clampf((float(it["z"]) - zmin) / zr, 0.0, 1.0)
		var fc := col * (0.10 + 0.90 * float(it["shade"]))
		fc.a = face_alpha * col.a * (lerpf(0.40, 1.0, d) if depth > 0.0 else 1.0)
		c.draw_colored_polygon(pts, fc)

# Cull + shade a face list under an (ax, ay, az) rotation, then fill.
static func _faces_rot(c: CanvasItem, faces: Array, proj: Array, zmin: float, zr: float, ax: float, ay: float, az: float, col: Color, persp: float, face_alpha: float, depth: float) -> void:
	var items := []
	for f in faces:
		var rn: Vector3 = rot3(f["n"], ax, ay, az)
		var rc: Vector3 = rot3(f["c"], ax, ay, az)
		var back := false
		if persp <= 0.0:
			back = rn.z >= 0.0  # ortho: camera at -Z, face visible when normal points toward it
		else:
			back = rn.dot(rc + Vector3(0.0, 0.0, persp)) >= 0.0  # perspective (camera at z = -persp)
		if back:
			continue
		items.append({"idx": f["idx"], "z": rc.z, "shade": maxf(0.0, rn.dot(LIGHT_DIR))})
	_faces_fill(c, items, proj, zmin, zr, col, face_alpha, depth)

# Shaded faces for a regular solid (faces auto-extracted + cached).
static func _faces_pass(c: CanvasItem, verts: Array, proj: Array, zmin: float, zr: float, ax: float, ay: float, az: float, col: Color, persp: float, face_alpha: float, depth: float) -> void:
	_faces_rot(c, _face_data(verts), proj, zmin, zr, ax, ay, az, col, persp, face_alpha, depth)

# Core edge renderer: explicit edge list, far->near, depth width + brightness, node dots.
static func _edges_draw(c: CanvasItem, proj: Array, zmin: float, zr: float, edges: Array, col: Color, width: float, glow: float, depth: float) -> void:
	var order := []
	for e in edges:
		var z := (float(proj[e[0]]["z"]) + float(proj[e[1]]["z"])) * 0.5
		order.append({"e": e, "z": z})
	order.sort_custom(func(p, q): return float(p["z"]) > float(q["z"]))
	for it in order:
		var e: Array = it["e"]
		var a: Vector2 = proj[e[0]]["p"]
		var b: Vector2 = proj[e[1]]["p"]
		var d := clampf((float(it["z"]) - zmin) / zr, 0.0, 1.0)
		var w := width * lerpf(0.55, 1.5, d) if depth > 0.0 else width
		var ec := col
		if depth > 0.0:
			ec = ec.lerp(Color.BLACK, 0.40 * (1.0 - d)).lerp(Color.WHITE, 0.30 * d)
		if glow > 0.0:
			var g := ec
			g.a = glow * (lerpf(0.45, 1.0, d) if depth > 0.0 else 1.0)
			c.draw_line(a, b, g, w + 4.0)
		c.draw_line(a, b, ec, w)
	# hologram node dots at vertices (near = bigger/brighter)
	if depth > 0.0:
		var seen := {}
		for e in edges:
			for i in [int(e[0]), int(e[1])]:
				if seen.has(i):
					continue
				seen[i] = true
				var p: Vector2 = proj[i]["p"]
				var d := clampf((float(proj[i]["z"]) - zmin) / zr, 0.0, 1.0)
				var dc := col.lerp(Color.WHITE, 0.5 * d)
				dc.a = (0.30 + 0.55 * d) * col.a
				c.draw_circle(p, 1.0 + 1.6 * d, dc)

# Wireframe edges for a regular solid: auto edges + depth cues + node dots.
static func _edges_pass(c: CanvasItem, verts: Array, proj: Array, zmin: float, zr: float, col: Color, width: float, glow: float, depth: float) -> void:
	_edges_draw(c, proj, zmin, zr, _edges_of(verts), col, width, glow, depth)

# One solid: shaded faces under a depth-sorted wireframe.
static func _draw_solid(c: CanvasItem, verts: Array, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float, face_alpha: float, depth: float) -> void:
	var proj := _project_full(verts, ax, ay, az, center, size, persp)
	var zmin := INF
	var zmax := -INF
	for p in proj:
		zmin = minf(zmin, float(p["z"]))
		zmax = maxf(zmax, float(p["z"]))
	var zr := maxf(zmax - zmin, 0.001)
	_faces_pass(c, verts, proj, zmin, zr, ax, ay, az, col, persp, face_alpha, depth)
	_edges_pass(c, verts, proj, zmin, zr, col, width, glow, depth)

# One tetrahedron (up or down) projected to 2D with shaded faces + depth-sorted glow.
static func tetra(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, down: bool = false, persp: float = 2.6, face_alpha: float = 0.24, depth: float = 1.0) -> void:
	_draw_solid(c, _tetra_verts(down), center, size, ax, ay, az, col, width, glow, persp, face_alpha, depth)

# Merkaba = two interpenetrating tetrahedra (the game's signature shape).
static func merkaba(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, colA: Color, colB: Color, width: float, glow: float, persp: float = 2.6, face_alpha: float = 0.24, depth: float = 1.0) -> void:
	_draw_solid(c, _tetra_verts(false), center, size, ax, ay, az, colA, width, glow, persp, face_alpha, depth)
	_draw_solid(c, _tetra_verts(true), center, size, ax, ay, az, colB, width, glow * 0.8, persp, face_alpha * 0.8, depth)

# --- 3D dart (ship): elongated octahedron, nose +Y, 4 swept wings, tail -Y ---
# Not a regular solid, so edges/faces are explicit. Rotation = pitch, roll, yaw.

static var _dart := {}

static func _dart_data() -> Dictionary:
	if not _dart.is_empty():
		return _dart
	var verts := [
		Vector3(0.0, 1.15, 0.0),     # 0 nose
		Vector3(0.0, -1.35, 0.0),    # 1 tail
		Vector3(0.72, -0.42, 0.0),   # 2 wing
		Vector3(0.0, -0.42, 0.72),   # 3 wing
		Vector3(-0.72, -0.42, 0.0),  # 4 wing
		Vector3(0.0, -0.42, -0.72),  # 5 wing
	]
	var edges := []
	for i in [2, 3, 4, 5]:
		edges.append([0, i])
		edges.append([1, i])
	edges.append([2, 3])
	edges.append([3, 4])
	edges.append([4, 5])
	edges.append([5, 2])
	var faces := []
	var ring := [2, 3, 4, 5]
	for k in 4:
		var a: int = ring[k]
		var b: int = ring[(k + 1) % 4]
		var va: Vector3 = verts[a]
		var vb: Vector3 = verts[b]
		var vn: Vector3 = verts[0]
		var vt: Vector3 = verts[1]
		var n1 := (vb - va).cross(vn - va).normalized()
		var c1: Vector3 = (va + vb + vn) / 3.0
		if n1.dot(c1) < 0.0:
			n1 = -n1
		var n2 := (vb - va).cross(vt - va).normalized()
		var c2: Vector3 = (va + vb + vt) / 3.0
		if n2.dot(c2) < 0.0:
			n2 = -n2
		faces.append({"idx": [0, a, b], "n": n1, "c": c1})
		faces.append({"idx": [a, b, 1], "n": n2, "c": c2})
	_dart = {"verts": verts, "edges": edges, "faces": faces}
	return _dart

# v' = Rz(yaw) * Ry(roll) * Rx(pitch) * v — pitch first, then roll, then yaw.
static func _rot(v: Vector3, pitch: float, roll: float, yaw: float) -> Vector3:
	var cx := cos(pitch)
	var sx := sin(pitch)
	var y1 := v.y * cx - v.z * sx
	var z1 := v.y * sx + v.z * cx
	var cy := cos(roll)
	var sy := sin(roll)
	var x2 := v.x * cy + z1 * sy
	var z2 := -v.x * sy + z1 * cy
	var cz := cos(yaw)
	var sz := sin(yaw)
	return Vector3(x2 * cz - y1 * sz, x2 * sz + y1 * cz, z2)

# Project a dart-local point to screen (cockpit / engine placement).
static func dart_proj(v: Vector3, yaw: float, roll: float, pitch: float, center: Vector2, size: float, persp: float) -> Vector2:
	var rv := _rot(v, pitch, roll, yaw)
	var z := maxf(rv.z + persp, 0.4)
	return center + Vector2(rv.x, rv.y) * (size / z)

# The 3D dart ship: shaded faces + depth-sorted wireframe + node dots.
static func dart(c: CanvasItem, center: Vector2, size: float, yaw: float, roll: float, pitch: float, col: Color, width: float, glow: float, persp: float = 2.4, face_alpha: float = 0.30, depth: float = 1.0) -> void:
	var data := _dart_data()
	var verts: Array = data["verts"]
	var proj := []
	for v in verts:
		var rv := _rot(v, pitch, roll, yaw)
		var z := rv.z + persp
		proj.append({"p": center + Vector2(rv.x, rv.y) * (size / z), "z": rv.z})
	var zmin := INF
	var zmax := -INF
	for p in proj:
		zmin = minf(zmin, float(p["z"]))
		zmax = maxf(zmax, float(p["z"]))
	var zr := maxf(zmax - zmin, 0.001)
	var items := []
	for f in data["faces"]:
		var rn: Vector3 = _rot(f["n"], pitch, roll, yaw)
		var rc: Vector3 = _rot(f["c"], pitch, roll, yaw)
		if rn.dot(rc + Vector3(0.0, 0.0, persp)) >= 0.0:
			continue  # backface (camera sits at z = -persp)
		items.append({"idx": f["idx"], "z": rc.z, "shade": maxf(0.0, rn.dot(LIGHT_DIR))})
	_faces_fill(c, items, proj, zmin, zr, col, face_alpha, depth)
	_edges_draw(c, proj, zmin, zr, data["edges"], col, width, glow, depth)

# --- 3D Sierpinski pyramid (Sierpinski tetrahedron) ---
# A tetrahedron whose 4 corner sub-tetrahedra recurse; the classic fractal pyramid.
# Rendered orthographic (rigid, no perspective warp) with shaded faces + fractal edges.

static var _sierp_cache := {}

static func _sierp_recurse(tet: Array, depth: int, out: Array) -> void:
	if depth == 0:
		out.append(tet)
		return
	var a: Vector3 = tet[0]
	var b: Vector3 = tet[1]
	var c: Vector3 = tet[2]
	var d: Vector3 = tet[3]
	var ab := (a + b) * 0.5
	var ac := (a + c) * 0.5
	var ad := (a + d) * 0.5
	var bc := (b + c) * 0.5
	var bd := (b + d) * 0.5
	var cd := (c + d) * 0.5
	_sierp_recurse([a, ab, ac, ad], depth - 1, out)
	_sierp_recurse([b, ab, bc, bd], depth - 1, out)
	_sierp_recurse([c, ac, bc, cd], depth - 1, out)
	_sierp_recurse([d, ad, bd, cd], depth - 1, out)

static func sierp_tets(depth: int) -> Array:
	var tets := []
	_sierp_recurse(_sierp_base_tets(), depth, tets)
	return tets

static func _sierp_base_tets() -> Array:
	# ONE tetrad (4 Vector3 corners), NOT a list of tetrads: _sierp_recurse
	# indexes tet[0..3] as Vector3s. The old [[...]] nesting made tet[0] an
	# Array -> "Cannot assign Array to Vector3" -> null ship mesh -> invisible
	# player (the 2-D draw is gated off by has_entity, so nothing rendered).
	var r := 2.0 * sqrt(2.0) / 3.0
	var rb := sqrt(6.0) / 3.0
	return [
		Vector3(0.0, 1.0, 0.0),
		Vector3(r, -1.0 / 3.0, 0.0),
		Vector3(-r / 2.0, -1.0 / 3.0, rb),
		Vector3(-r / 2.0, -1.0 / 3.0, -rb),
	]

static func _sierp_tetra(depth: int) -> Dictionary:
	if _sierp_cache.has(depth):
		return _sierp_cache[depth]
	# vertex-up regular tetrahedron (circumradius 1): apex at top, triangular base below
	var r := 2.0 * sqrt(2.0) / 3.0   # base radius
	var rb := sqrt(6.0) / 3.0       # base z offset
	var base := [
		Vector3(0.0, 1.0, 0.0),
		Vector3(r, -1.0 / 3.0, 0.0),
		Vector3(-r / 2.0, -1.0 / 3.0, rb),
		Vector3(-r / 2.0, -1.0 / 3.0, -rb),
	]
	var tets := []
	_sierp_recurse(base, depth, tets)
	# dedupe vertices (dyadic coords -> exact string keys)
	var verts: Array = []
	var vmap := {}
	for tet in tets:
		for v in tet:
			var key := str(v)
			if not vmap.has(key):
				vmap[key] = verts.size()
				verts.append(v)
	# unique edges across all sub-tetrahedra
	var edges: Array = []
	var eset := {}
	var pairs := [[0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3]]
	for tet in tets:
		var idx4 := []
		for v in tet:
			idx4.append(vmap[str(v)])
		for pr in pairs:
			var a: int = idx4[pr[0]]
			var b: int = idx4[pr[1]]
			var ek := "%d_%d" % [mini(a, b), maxi(a, b)]
			if not eset.has(ek):
				eset[ek] = true
				edges.append([a, b])
	# 4 big faces of the base tetrahedron (shaded for volume).
	# NOTE: base vertices are NOT at global indices 0-3 (sub-tet vertices are
	# interleaved), so resolve their real indices from the dedupe map.
	var faces: Array = []
	var base_idx := []
	for bv in base:
		base_idx.append(vmap[str(bv)])
	var face_idx := [
		[base_idx[0], base_idx[1], base_idx[2]],
		[base_idx[0], base_idx[1], base_idx[3]],
		[base_idx[0], base_idx[2], base_idx[3]],
		[base_idx[1], base_idx[2], base_idx[3]],
	]
	for fi in face_idx:
		var va: Vector3 = verts[int(fi[0])]
		var vb: Vector3 = verts[int(fi[1])]
		var vc: Vector3 = verts[int(fi[2])]
		var n := (vb - va).cross(vc - va).normalized()
		var cen := (va + vb + vc) / 3.0
		if n.dot(cen) < 0.0:
			n = -n
		faces.append({"idx": fi, "n": n, "c": cen})
	# tag each lattice edge with the big face whose plane it lies on (-1 =
	# interior skeleton edge), so the fractal lines can be tinted per-face.
	# Shared base edges take the first matching face.
	for e in edges:
		var va2: Vector3 = verts[int(e[0])]
		var vb2: Vector3 = verts[int(e[1])]
		var owner := -1
		for fi in faces.size():
			var n: Vector3 = faces[fi]["n"]
			var p0: Vector3 = verts[int(face_idx[fi][0])]
			if absf(n.dot(va2 - p0)) < 1e-6 and absf(n.dot(vb2 - p0)) < 1e-6:
				owner = fi
				break
		e.append(owner)
	var out := {"verts": verts, "edges": edges, "faces": faces}
	_sierp_cache[depth] = out
	return out

# Clean rigid rotation about the vertical (Y) axis — a proper turntable.
# (rot3's axis labels do not map to real 3D axes; this one does.)
static func _rotY(v: Vector3, th: float) -> Vector3:
	var c := cos(th)
	var s := sin(th)
	return Vector3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)

# Rigid rotation about the X axis. Used to tilt the pyramid toward the camera
# so 3 faces are visible at once (a flat front view only shows ~1 face).
static func _rotX(v: Vector3, th: float) -> Vector3:
	var c := cos(th)
	var s := sin(th)
	return Vector3(v.x, v.y * c - v.z * s, v.y * s + v.z * c)

# The Sierpinski pyramid ship: apex points along `facing`, slow spin about its
# own long axis (the apex stays locked to facing). Orthographic, never flattens.
# `hue` (0..1) is the base hue; each of the 4 faces is offset by hue_step so the
# solid reads as a chroma gradient. Cycle `hue` over time for a colour transition.
static func sierp(c: CanvasItem, center: Vector2, size: float, spin: float, facing: float, hue: float, sat: float, val: float, width: float, glow: float, face_alpha: float = 0.6, hue_step: float = 0.11, depth: int = 2) -> void:
	var data := _sierp_tetra(depth)
	var verts: Array = data["verts"]
	var faces: Array = data["faces"]
	var edges: Array = data["edges"]
	var th := spin
	# tilt toward the camera so 3 faces show at once (rigid, no distortion);
	# the apex stays on the facing line, just pulled slightly back in depth
	var tilt := -0.62
	# 2D screen rotation that maps the local +Y apex onto the facing direction
	var phi := facing - PI / 2.0
	var cp := cos(phi)
	var sp := sin(phi)
	# spin about the apex axis + tilt + orthographic project + orient to facing
	var rp: Array = []
	var zmin := INF
	var zmax := -INF
	for v in verts:
		var rv: Vector3 = _rotX(_rotY(v, th), tilt)
		var sx := rv.x * cp - rv.y * sp
		var sy := rv.x * sp + rv.y * cp
		rp.append({"p": center + Vector2(sx, sy) * size, "z": rv.z})
		zmin = minf(zmin, rv.z)
		zmax = maxf(zmax, rv.z)
	var zr := maxf(zmax - zmin, 0.001)
	# shaded front faces, each with its own hue (chroma) + Lambert depth
	if face_alpha > 0.0:
		var items: Array = []
		var fi := 0
		for f in faces:
			var rn: Vector3 = _rotX(_rotY(f["n"], th), tilt)
			if rn.z < 0.0:
				items.append({"idx": f["idx"], "shade": maxf(0.0, rn.dot(LIGHT_DIR)), "hue": fposmod(hue + float(fi) * hue_step, 1.0)})
			fi += 1
		items.sort_custom(func(p, q): return float(p["shade"]) < float(q["shade"]))
		for it in items:
			var pts := PackedVector2Array()
			for i in it["idx"]:
				pts.append(rp[int(i)]["p"])
			var fv := val * (0.35 + 0.65 * float(it["shade"]))
			var fc := Color.from_hsv(float(it["hue"]), sat, fv)
			fc.a = face_alpha
			c.draw_colored_polygon(pts, fc)
	# depth-sorted edges (near = brighter + thicker); each edge takes the hue
	# of the face it lies on, so the whole solid reads as distinct colored faces
	var order: Array = []
	for e in edges:
		var z := (float(rp[int(e[0])]["z"]) + float(rp[int(e[1])]["z"])) * 0.5
		order.append({"e": e, "z": z})
	order.sort_custom(func(p, q): return float(p["z"]) > float(q["z"]))
	for it in order:
		var e: Array = it["e"]
		var a: Vector2 = rp[int(e[0])]["p"]
		var b: Vector2 = rp[int(e[1])]["p"]
		var d := clampf((float(it["z"]) - zmin) / zr, 0.0, 1.0)
		var owner := int(it["e"][2])
		var eh := hue if owner < 0 else fposmod(hue + float(owner) * hue_step, 1.0)
		var esat := sat * 0.2 if owner < 0 else sat * 0.5
		var ec := Color.from_hsv(eh, esat, 0.5).lerp(Color.BLACK, 0.30 * (1.0 - d)).lerp(Color.WHITE, 0.08 * d)
		var w := width * lerpf(0.6, 1.3, d)
		if glow > 0.0:
			var g := ec
			g.a = glow * lerpf(0.55, 1.0, d)
			c.draw_line(a, b, g, w + 4.0)
		c.draw_line(a, b, ec, w)

# --- General chroma solid + sacred-geometry halo (shared by all enemies/bosses) ---
# RGB -> hue (0..1). Godot 4's Color has from_hsv() but no to_hsv(), so derive it.
static func color_hue(col: Color) -> float:
	var r := col.r
	var g := col.g
	var b := col.b
	var mx := maxf(maxf(r, g), b)
	var mn := minf(minf(r, g), b)
	var d := mx - mn
	if d < 0.0001:
		return 0.0
	var h: float
	if mx == r:
		h = fposmod((g - b) / d, 6.0)
	elif mx == g:
		h = (b - r) / d + 2.0
	else:
		h = (r - g) / d + 4.0
	return h / 6.0

# RGB -> saturation (0..1).
static func color_sat(col: Color) -> float:
	var mx := maxf(maxf(col.r, col.g), col.b)
	if mx < 0.0001:
		return 0.0
	return (mx - minf(minf(col.r, col.g), col.b)) / mx

# Cache of {verts, faces, edges} per named convex solid.
static var _solid_cache := {}

static func solid_data(name: String) -> Dictionary:
	if _solid_cache.has(name):
		return _solid_cache[name]
	var v: Array
	match name:
		"tetra":
			v = _tetra_verts(false)
		"tetra_down":
			v = _tetra_verts(true)
		"octa":
			v = _verts_octa()
		"ico":
			v = _verts_ico()
		"dodeca":
			v = _verts_dodeca()
		"hexa":
			v = _verts_hexa()
		_:
			return {"verts": [], "faces": [], "edges": []}
	var d := {"verts": v, "faces": _face_data(v), "edges": _edges_of(v)}
	_solid_cache[name] = d
	return d

# General chroma solid: clean rigid turntable + tilt (orthographic, no paper-flip),
# each face a distinct hue (chroma gradient), lattice tinted per face, bold faces
# under a subtle wireframe. Same visual language as the ship's Sierpinski pyramid.
static func chroma(c: CanvasItem, center: Vector2, size: float, spin: float, tilt: float, hue: float, sat: float, val: float, width: float, glow: float, face_alpha: float, verts: Array, faces: Array, edges: Array) -> void:
	var th := spin
	var rp: Array = []
	var zmin := INF
	var zmax := -INF
	for v in verts:
		var rv: Vector3 = _rotX(_rotY(v, th), tilt)
		rp.append({"p": center + Vector2(rv.x, rv.y) * size, "z": rv.z})
		zmin = minf(zmin, rv.z)
		zmax = maxf(zmax, rv.z)
	var zr := maxf(zmax - zmin, 0.001)
	var nf := float(faces.size())
	var hue_step := 1.0 / maxf(nf, 1.0)
	# edge -> face owner (first face containing both endpoints) for per-face tint
	var owner: Array = []
	for e in edges:
		var ea: int = int(e[0])
		var eb: int = int(e[1])
		var own := -1
		for fi in faces.size():
			var idx: Array = faces[fi]["idx"]
			if idx.has(ea) and idx.has(eb):
				own = fi
				break
		owner.append(own)
	# shaded front faces, each with its own hue (chroma) + Lambert depth
	if face_alpha > 0.0:
		var items: Array = []
		var fi := 0
		for f in faces:
			var rn: Vector3 = _rotX(_rotY(f["n"], th), tilt)
			if rn.z < 0.0:
				items.append({"idx": f["idx"], "shade": maxf(0.0, rn.dot(LIGHT_DIR)), "hue": fposmod(hue + float(fi) * hue_step, 1.0)})
			fi += 1
		items.sort_custom(func(p, q): return float(p["shade"]) < float(q["shade"]))
		for it in items:
			var pts := PackedVector2Array()
			for i in it["idx"]:
				pts.append(rp[int(i)]["p"])
			var fv := val * (0.35 + 0.65 * float(it["shade"]))
			var fc := Color.from_hsv(float(it["hue"]), sat, fv)
			fc.a = face_alpha
			c.draw_colored_polygon(pts, fc)
	# depth-sorted edges (near = brighter + thicker), tinted to the face they lie on
	var order: Array = []
	for i in edges.size():
		var e: Array = edges[i]
		var z := (float(rp[int(e[0])]["z"]) + float(rp[int(e[1])]["z"])) * 0.5
		order.append({"i": i, "z": z})
	order.sort_custom(func(p, q): return float(p["z"]) > float(q["z"]))
	for it in order:
		var i: int = int(it["i"])
		var e: Array = edges[i]
		var a: Vector2 = rp[int(e[0])]["p"]
		var b: Vector2 = rp[int(e[1])]["p"]
		var d := clampf((float(it["z"]) - zmin) / zr, 0.0, 1.0)
		var own: int = int(owner[i])
		var eh := hue if own < 0 else fposmod(hue + float(own) * hue_step, 1.0)
		var esat := sat * 0.2 if own < 0 else sat * 0.5
		var ec := Color.from_hsv(eh, esat, 0.5).lerp(Color.BLACK, 0.30 * (1.0 - d)).lerp(Color.WHITE, 0.08 * d)
		var w := width * lerpf(0.6, 1.3, d)
		if glow > 0.0:
			var g := ec
			g.a = glow * lerpf(0.55, 1.0, d)
			c.draw_line(a, b, g, w + 4.0)
		c.draw_line(a, b, ec, w)

# 3D sacred-geometry halo: an armillary-sphere of golden-ratio rings (each tilted in
# 3D and rotating in space) + a golden spiral that coils in 3D. Orthographic, so
# the shapes keep their geometry while sweeping through depth. Translucent by design
# (it's a background aura); `charge` (0..1) brightens + expands + fires a shockwave
# so a boss reads as "charging" during its telegraph.
static func halo(c: CanvasItem, center: Vector2, radius: float, hue: float, sat: float, val: float, spin: float, arms: int = 3, charge: float = 0.0) -> void:
	var PHI := 1.6180339887
	var q := clampf(charge, 0.0, 1.0)
	var base_a := 0.5 + 0.5 * q
	var r_scale := 1.0 + 0.12 * q
	# golden-ratio rings, each tilted at a different 3D angle (armillary sphere)
	var ring_r := [radius * r_scale, radius * r_scale / PHI, radius * r_scale / (PHI * PHI)]
	var ring_tilt := [0.5, 1.35, 2.2]
	var ring_a := [0.26, 0.18, 0.13]
	for i in ring_r.size():
		var rr: float = ring_r[i]
		var tilt: float = ring_tilt[i]
		var pts := PackedVector2Array()
		for k in 97:
			var a := float(k) / 96.0 * TAU
			var p := Vector3(cos(a) * rr, sin(a) * rr, 0.0)
			var rp := _rotX(p, tilt)
			rp = _rotY(rp, spin * (1.0 + 0.3 * float(i)))
			pts.append(center + Vector2(rp.x, rp.y))
		var glow := Color.from_hsv(hue, sat, val)
		glow.a = ring_a[i] * base_a * 0.5
		c.draw_polyline(pts, glow, 4.0)
		var core := Color.from_hsv(hue, sat * 0.8, minf(1.0, val * 1.1))
		core.a = ring_a[i] * base_a
		c.draw_polyline(pts, core, 1.4)
	# golden-spiral arms that coil in 3D (radius + depth both evolve), projected ortho
	var turns := 1.15
	var steps := 96
	for arm in arms:
		var base_ang := spin + float(arm) * TAU / float(arms)
		var pts := PackedVector2Array()
		for k in steps + 1:
			var f := float(k) / float(steps)
			var theta := f * turns * TAU
			var rr := radius * r_scale * pow(PHI, -2.0 * theta / PI)
			var ang := base_ang + theta
			var p := Vector3(cos(ang) * rr, sin(ang) * rr, sin(f * 3.14159) * radius * 0.22)
			p = _rotX(p, 0.6)
			p = _rotY(p, spin)
			pts.append(center + Vector2(p.x, p.y))
		var glow := Color.from_hsv(hue, sat, val)
		glow.a = 0.24 * base_a
		c.draw_polyline(pts, glow, 4.0)
		var core := Color.from_hsv(hue, sat * 0.7, minf(1.0, val * 1.2))
		core.a = 0.42 * base_a
		c.draw_polyline(pts, core, 1.4)
	# charge shockwave: an expanding, fading ring while a boss is charging
	if charge > 0.02:
		var sw := radius * (1.0 + 0.9 * charge)
		var sc := Color.from_hsv(hue, sat, 1.0)
		sc.a = 0.35 * charge
		c.draw_arc(center, sw, 0.0, TAU, 96, sc, 2.5)

# Translucent 3D bubble shield (player only): a near-sphere dodecahedron shell with
# a glassy rim — faint in the middle, brighter at the edges (fresnel-ish), slow rigid
# spin. Drawn behind the ship. `pulse` (0..1) brightens it (shield active / hit).
static func bubble(c: CanvasItem, center: Vector2, size: float, hue: float, sat: float, val: float, spin: float, pulse: float = 0.0) -> void:
	var d := solid_data("dodeca")
	var verts: Array = d["verts"]
	var faces: Array = d["faces"]
	var edges: Array = d["edges"]
	var th := spin
	var tilt := 0.35
	var rp: Array = []
	for v in verts:
		var rv: Vector3 = _rotX(_rotY(v, th), tilt)
		rp.append({"p": center + Vector2(rv.x, rv.y) * size})
	# translucent front faces; rim (edge-on) faces read brighter than center-facing
	var items: Array = []
	for f in faces:
		var rn: Vector3 = _rotX(_rotY(f["n"], th), tilt)
		if rn.z < 0.0:
			items.append({"idx": f["idx"], "facing": -rn.z})
	items.sort_custom(func(p, q): return float(p["facing"]) < float(q["facing"]))
	for it in items:
		var pts := PackedVector2Array()
		for i in it["idx"]:
			pts.append(rp[int(i)]["p"])
		var facing: float = float(it["facing"])
		var fc := Color.from_hsv(hue, sat * 0.55, minf(1.0, val * (0.75 + 0.25 * facing)))
		fc.a = 0.04 + 0.14 * (1.0 - facing) + 0.12 * pulse
		c.draw_colored_polygon(pts, fc)
	# faint structural edges (the geodesic pattern of the bubble)
	for e in edges:
		var a: Vector2 = rp[int(e[0])]["p"]
		var b: Vector2 = rp[int(e[1])]["p"]
		var ec := Color.from_hsv(hue, sat * 0.5, minf(1.0, val * 1.1))
		ec.a = 0.08 + 0.15 * pulse
		c.draw_line(a, b, ec, 1.0)

# Star nova: chroma dodecahedron core + 12 bright spikes (the stellated look).
static func star_chroma(c: CanvasItem, center: Vector2, size: float, spin: float, tilt: float, hue: float, sat: float, val: float, width: float, glow: float, face_alpha: float) -> void:
	var d := solid_data("dodeca")
	chroma(c, center, size, spin, tilt, hue, sat, val, width, glow, face_alpha, d["verts"], d["faces"], d["edges"])
	var th := spin
	var faces: Array = d["faces"]
	var nf := float(faces.size())
	var hue_step := 1.0 / maxf(nf, 1.0)
	for fi in faces.size():
		var f: Dictionary = faces[fi]
		var cen: Vector3 = _rotX(_rotY(f["c"], th), tilt)
		var tip: Vector3 = _rotX(_rotY((f["c"] as Vector3).normalized() * 1.35, th), tilt)
		var base_p := center + Vector2(cen.x, cen.y) * size
		var tip_p := center + Vector2(tip.x, tip.y) * size
		var col := Color.from_hsv(fposmod(hue + float(fi) * hue_step, 1.0), sat, 1.0)
		col.a = 0.7
		c.draw_line(base_p, tip_p, col, width + 0.5)
		var dot := col
		dot.a = 0.9
		c.draw_circle(tip_p, 1.5, dot)

# --- Platonic solids + a stellated star (for the new enemy types) ---

static func _verts_octa() -> Array:
	return [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0),
		Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]

# G4.1: the hexahedron (cube) — the skitter's solid identity; the first
# six-faced solid in the library.
static func _verts_hexa() -> Array:
	return [Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(1, -1, -1),
		Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(-1, -1, -1)]

static func _verts_ico() -> Array:
	var phi := 1.618034
	var v := []
	for sy in [1.0, -1.0]:
		for sp in [phi, -phi]:
			v.append(Vector3(0, sy, sp))
	for sx in [1.0, -1.0]:
		for sp in [phi, -phi]:
			v.append(Vector3(sx, sp, 0))
	for sp in [phi, -phi]:
		for sz in [1.0, -1.0]:
			v.append(Vector3(sp, 0, sz))
	return v

static func _verts_dodeca() -> Array:
	var phi := 1.618034
	var ip := 1.0 / phi
	var v := []
	for a in [1.0, -1.0]:
		for b in [1.0, -1.0]:
			for c in [1.0, -1.0]:
				v.append(Vector3(a, b, c))
	for a in [1.0, -1.0]:
		for b in [1.0, -1.0]:
			v.append(Vector3(0, a * ip, b * phi))
			v.append(Vector3(a * ip, b * phi, 0))
			v.append(Vector3(a * phi, 0, b * ip))
	return v

# Edges = all vertex pairs at the solid's minimum distance (works for any of these).
static func _edges_of(verts: Array) -> Array:
	var min_d := INF
	for i in verts.size():
		for j in range(i + 1, verts.size()):
			var d: float = (verts[i] as Vector3).distance_to(verts[j])
			if d < min_d:
				min_d = d
	var out := []
	for i in verts.size():
		for j in range(i + 1, verts.size()):
			var d: float = (verts[i] as Vector3).distance_to(verts[j])
			if absf(d - min_d) < 0.05:
				out.append([i, j])
	return out

static func poly(c: CanvasItem, verts: Array, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float = 2.6, face_alpha: float = 0.24, depth: float = 1.0) -> void:
	_draw_solid(c, verts, center, size, ax, ay, az, col, width, glow, persp, face_alpha, depth)

static func octa(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float = 2.6, face_alpha: float = 0.24, depth: float = 1.0) -> void:
	poly(c, _verts_octa(), center, size, ax, ay, az, col, width, glow, persp, face_alpha, depth)

static func ico(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float = 2.6, face_alpha: float = 0.24, depth: float = 1.0) -> void:
	poly(c, _verts_ico(), center, size, ax, ay, az, col, width, glow, persp, face_alpha, depth)

static func dodeca(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float = 2.6, face_alpha: float = 0.24, depth: float = 1.0) -> void:
	poly(c, _verts_dodeca(), center, size, ax, ay, az, col, width, glow, persp, face_alpha, depth)

# --- True small stellated dodecahedron (spikes at the 12 face centers) ---
static var _stellated := {}

static func _stellated_data() -> Dictionary:
	if not _stellated.is_empty():
		return _stellated
	var dverts := _verts_dodeca()
	var faces := _face_data(dverts)
	var verts: Array = dverts.duplicate()
	var frame := _edges_of(dverts)
	var spike_edges := []
	var spike_faces := []
	for i in faces.size():
		var f: Dictionary = faces[i]
		var tip: Vector3 = (f["c"] as Vector3).normalized() * 2.4
		verts.append(tip)
		var ti := verts.size() - 1
		var idx: Array = f["idx"]
		for k in idx.size():
			var a: int = idx[k]
			var b: int = idx[(k + 1) % idx.size()]
			spike_edges.append([a, ti])
			var tc := ((verts[a] as Vector3) + (verts[b] as Vector3) + (verts[ti] as Vector3)) / 3.0
			spike_faces.append({"idx": [a, b, ti], "n": f["n"], "c": tc})
	_stellated = {"verts": verts, "frame": frame, "spike_edges": spike_edges, "spike_faces": spike_faces}
	return _stellated

# Small stellated dodecahedron: shaded spike faces + faint dodeca frame + bright spikes.
static func stellated(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float = 3.2, face_alpha: float = 0.30, depth: float = 1.0) -> void:
	var data := _stellated_data()
	var verts: Array = data["verts"]
	var proj := _project_full(verts, ax, ay, az, center, size, persp)
	var zmin := INF
	var zmax := -INF
	for p in proj:
		zmin = minf(zmin, float(p["z"]))
		zmax = maxf(zmax, float(p["z"]))
	var zr := maxf(zmax - zmin, 0.001)
	_faces_rot(c, data["spike_faces"], proj, zmin, zr, ax, ay, az, col, persp, face_alpha, depth)
	var frame := col
	frame.a = 0.30
	_edges_draw(c, proj, zmin, zr, data["frame"], frame, 1.0, 0.0, depth)
	_edges_draw(c, proj, zmin, zr, data["spike_edges"], col, width, glow, depth)

# (legacy name) — now a true small stellated dodecahedron.
static func star(c: CanvasItem, center: Vector2, size: float, ax: float, ay: float, az: float, col: Color, width: float, glow: float, persp: float = 3.2, face_alpha: float = 0.30, depth: float = 1.0) -> void:
	stellated(c, center, size, ax, ay, az, col, width, glow, maxf(persp, 3.2), maxf(face_alpha, 0.25), depth)


# --- Sacred-geometry rings (G1.6) ------------------------------------------
# Star rings, hexagrams, pentagrams and the flower-of-life rosette, drawn as
# glow + core polyline passes so they sit with the chroma style. Bosses wear
# these as outer sigil rings; spin is radians, alpha scales the whole sigil.
enum Sacred { STAR = 0, HEXAGRAM, PENTAGRAM, FLOWER }

# 3-D sigil rings (G2 batch): every ring is built as closed 3-D loops on the
# XY plane, then tilted about the X axis and perspective-projected. Segments
# are depth-sorted back-to-front and shaded by depth (far = dim/thin, near =
# bright/thick), so the sigils read as tilted orbital geometry around the
# boss instead of flat screen-plane circles. `tilt` (radians) is appended last
# so existing call sites keep working; per-pattern offsets give each ring its
# own plane so the stack looks genuinely three-dimensional.
static func _ring_proj(v: Vector3, center: Vector2, persp: float, tilt: float) -> Dictionary:
	var sy := sin(tilt)
	var cy := cos(tilt)
	var z2 := -v.y * sy # bottom of the ring tilts toward the camera
	var s := persp / maxf(z2 + persp, persp * 0.25)
	return {"p": center + Vector2(v.x, v.y * cy) * s, "z": z2}

static func sacred_ring(c: CanvasItem, center: Vector2, radius: float, spin: float, col: Color, pattern: int, width: float = 1.4, alpha: float = 1.0, points: int = 12, tilt: float = 1.0) -> void:
	if alpha <= 0.01 or radius <= 0.5:
		return
	var a := clampf(alpha, 0.0, 1.0)
	# each pattern sits on its own tilted plane
	var t_off := 0.0
	match pattern:
		Sacred.HEXAGRAM:
			t_off = 0.34
		Sacred.PENTAGRAM:
			t_off = -0.30
		Sacred.FLOWER:
			t_off = 0.52
	var tl := clampf(tilt + t_off, 0.30, 1.45)
	var persp := radius * 2.2
	# --- build closed 3-D loops (local z = 0, radius applied) ---
	var loops: Array = []
	match pattern:
		Sacred.STAR:
			var n := maxi(4, points) * 2
			var lp := PackedVector3Array()
			for i in n:
				var ang := spin + TAU * float(i) / float(n)
				var rr := radius if i % 2 == 0 else radius * 0.82
				lp.append(Vector3(cos(ang) * rr, sin(ang) * rr, 0.0))
			loops.append(lp)
		Sacred.HEXAGRAM:
			for k in 2:
				var lp := PackedVector3Array()
				for i in 3:
					var ang := spin + TAU * float(i) / 3.0 + float(k) * PI / 3.0
					lp.append(Vector3(cos(ang) * radius, sin(ang) * radius, 0.0))
				loops.append(lp)
		Sacred.PENTAGRAM:
			var lp := PackedVector3Array()
			for i in [0, 2, 4, 1, 3, 0]:
				var ang := spin + TAU * float(i) / 5.0
				lp.append(Vector3(cos(ang) * radius, sin(ang) * radius, 0.0))
			loops.append(lp)
		Sacred.FLOWER:
			# Flower of Life: centre circle + six petals (radius r/2, centres
			# one r/2 out) inside a bounding rim — the classic 7+1 rosette.
			var pr := radius * 0.5
			for i in 7:
				var cx := 0.0
				var cy2 := 0.0
				if i > 0:
					var ang := spin + TAU * float(i - 1) / 6.0
					cx = cos(ang) * pr
					cy2 = sin(ang) * pr
				var lp := PackedVector3Array()
				for k in 17:
					var a2 := TAU * float(k) / 16.0
					lp.append(Vector3(cx + cos(a2) * pr, cy2 + sin(a2) * pr, 0.0))
				loops.append(lp)
			var rim := PackedVector3Array()
			for k in 33:
				var a3 := TAU * float(k) / 32.0
				rim.append(Vector3(cos(a3) * radius, sin(a3) * radius, 0.0))
			loops.append(rim)
	# --- project + segment + depth-sort ---
	var segs: Array = []
	for lp in loops:
		var n: int = lp.size()
		if n < 2:
			continue
		var proj: Array = []
		for v in lp:
			proj.append(_ring_proj(v, center, persp, tl))
		for i in n:
			var s0: Dictionary = proj[i]
			var s1: Dictionary = proj[(i + 1) % n]
			segs.append({"p0": s0["p"], "p1": s1["p"], "z": (float(s0["z"]) + float(s1["z"])) * 0.5})
	segs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["z"]) > float(y["z"]))
	var zspan := maxf(radius * sin(tl), 0.001)
	for sg in segs:
		# near = 1 when the segment is tilted toward the camera
		var near := clampf((zspan - float(sg["z"])) / (2.0 * zspan), 0.0, 1.0)
		var gc := col
		gc.a = (0.10 + 0.12 * near) * a
		var mc := col
		mc.a = (0.38 + 0.52 * near) * a
		var gw := width + 2.6 + 2.0 * near
		var cw := maxf(width * (0.65 + 0.5 * near), 0.7)
		if pattern == Sacred.FLOWER:
			gw *= 0.85
			cw *= 0.85
		c.draw_line(sg["p0"], sg["p1"], gc, gw)
		c.draw_line(sg["p0"], sg["p1"], mc, cw)


# --- Orbit ring (6d): chroma orbital ring with per-segment hue stepping,
# Y-axis precession and optional star modulation. The ring is built in UNIT
# space (radius applied at projection) so `persp` lives in the same unit
# space as dart_proj: near segments (v.z toward the camera at +persp) scale
# >1, far ones <1. Segments are built as pairs, then depth-sorted back-to-
# front so sorting never chords across the ring. hue steps ~0.18 around the
# loop (chroma band); `points` > 2 adds a star-toothed radius modulation.
static func orbit_ring(c: CanvasItem, center: Vector2, radius: float, spin: float,
		tilt: float, hue: float, sat: float, val: float, width: float, glow: float,
		segments: int = 48, points: int = 0, persp: float = 2.8) -> void:
	if radius <= 0.5 or glow <= 0.01:
		return
	var pts: Array = []
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var r := 1.0
		if points > 2:
			r = lerpf(0.82, 1.0, 0.5 + 0.5 * cos(float(points) * a * 0.5))
		var v := Vector3(cos(a) * r, 0.0, sin(a) * r)   # unit ring in the XZ plane
		v = _rotX(v, tilt)
		var cy := cos(spin)
		var sy := sin(spin)
		v = Vector3(v.x * cy - v.z * sy, v.y, v.x * sy + v.z * cy)   # precess about Y
		pts.append({"p": center + Vector2(v.x, v.y) * radius * (persp / maxf(persp - v.z, 0.4)), "z": v.z})
	var segs: Array = []
	for i in segments:
		var A: Dictionary = pts[i]
		var B: Dictionary = pts[(i + 1) % segments]
		segs.append({"p0": A["p"], "p1": B["p"], "z": (float(A["z"]) + float(B["z"])) * 0.5, "i": i})
	segs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["z"]) < float(y["z"]))
	for sg in segs:
		# depth cue: unit z in [-1, 1] -> 0 = far, 1 = near
		var d := clampf(0.5 + float(sg["z"]) * 0.5, 0.0, 1.0)
		var h := fposmod(hue + float(sg["i"]) / float(segments) * 0.18, 1.0)
		var gc := Color.from_hsv(h, sat, val)
		gc.a = glow * (0.30 + 0.55 * d)
		c.draw_line(sg["p0"], sg["p1"], gc, width + 2.2 * d + 1.4)
		var mc := gc
		mc.a = glow * (0.55 + 0.45 * d)
		c.draw_line(sg["p0"], sg["p1"], mc, maxf(width * (0.6 + 0.4 * d), 0.7))


# --- Depth staging (G1.1) ---------------------------------------------------
# Maps world-space y to a depth factor: entities near the horizon read far
# (small + hazy), entities near the bottom edge read close to camera (big +
# crisp). Returns Vector2(scale, haze_alpha). Shares Background.HORIZON_FRAC
# so entities stage on the same ground plane the perspective floor draws.
static func stage(y: float) -> Vector2:
	var hz := float(Game.HEIGHT) * Background.HORIZON_FRAC
	var n := clampf((y - hz) / maxf(float(Game.HEIGHT) - hz, 1.0), -0.25, 1.0)
	return Vector2(0.92 + 0.2 * n, 1.0 - 0.28 * clampf(-n, 0.0, 1.0))
