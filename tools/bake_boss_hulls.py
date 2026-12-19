
# tools/bake_boss_hulls.py — model the 8 boss hulls in Blender, export GLB.
# Run: "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/bake_boss_hulls.py
# Each hull lives inside the unit cube (+-1), Y-up, flat-shaded, no materials
# (the game tints proxies itself). Every boss keeps its 2-D solid DNA:
#   solstice dodeca + sun blades | aegis ico + shield ring | merkaba twin-tetra beams
#   hydra hexa + 3 nozzle heads | titan tetra_down slab + lattice | prism gem-cut octa
#   choir 8-spike star + bell ring | monolith obelisk + void chip
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT = r"C:\wave-game\assets\models\boss"
os.makedirs(OUT, exist_ok=True)
PHI = (1.0 + 5.0 ** 0.5) / 2.0
TAU = math.tau

def new_bm():
    return bmesh.new()

def hull_verts(bm, verts):
    """Convex hull of the given points; drop anything left unlinked."""
    new = [bm.verts.new(Vector(v)) for v in verts]
    bmesh.ops.convex_hull(bm, input=new)
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")

def add_cube(bm, size, matrix):
    bmesh.ops.create_cube(bm, size=size, matrix=matrix, calc_uvs=False)

def add_cone(bm, r1, r2, depth, matrix, seg=4):
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg,
                          radius1=r1, radius2=r2, depth=depth, matrix=matrix,
                          calc_uvs=False)

def add_sphere(bm, r, matrix, subdiv=1):
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r, matrix=matrix,
                               calc_uvs=False)

def m_at(pos, direction=None):
    """Translate, optionally rotating +Z onto direction."""
    m = Matrix.Translation(Vector(pos))
    if direction is not None:
        d = Vector(direction).normalized()
        m = m @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    return m

def add_spike(bm, direction, base, r1, r2, depth, seg=4):
    d = Vector(direction).normalized()
    add_cone(bm, r1, r2, depth, m_at(d * (base + depth * 0.5), d), seg)

def add_beam(bm, p0, p1, w):
    p0, p1 = Vector(p0), Vector(p1)
    mid = (p0 + p1) * 0.5
    axis = p1 - p0
    ln = axis.length
    m = Matrix.Translation(mid) @ Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    add_cube(bm, 1.0, m @ Matrix.Diagonal((w, w, ln, 1.0)))

# ---- shared vertex tables --------------------------------------------------
TET_UP   = [( 1, 1, 1), ( 1,-1,-1), (-1, 1,-1), (-1,-1, 1)]
TET_DOWN = [( 1,-1, 1), ( 1, 1,-1), (-1,-1,-1), (-1, 1, 1)]
OCTA     = [(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)]
ICO = [(0, sy, PHI*sz) for sy in (1,-1) for sz in (1,-1)] + \
      [(PHI*sx, 0, sy) for sx in (1,-1) for sy in (1,-1)] + \
      [(sx, PHI, sy) for sx in (1,-1) for sy in (1,-1)]
DOCA = [(sx, sy, sz) for sx in (1,-1) for sy in (1,-1) for sz in (1,-1)] + \
       [(0, sy/PHI, sz*PHI) for sy in (1,-1) for sz in (1,-1)] + \
       [(sx/PHI, sy*PHI, 0) for sx in (1,-1) for sy in (1,-1)] + \
       [(sx*PHI, 0, sy/PHI) for sx in (1,-1) for sy in (1,-1)]

def scale_verts(verts, s):
    return [(v[0]*s, v[1]*s, v[2]*s) for v in verts]

def export(bm, name, scale=1.0):
    # Normalize extent: cages/sigils were tuned for the old +-1 procedural
    # solids, so every hull must fill the same box or it reads as debris.
    if scale != 1.0:
        bm.transform(Matrix.Scale(scale, 4))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB",
                              use_selection=True)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print("HULL %-9s tris=%-5d -> %s" % (name, tris, path))

# ---- 1. SOLSTICE (boss): dodeca core + 6 sun blades ------------------------
bm = new_bm()
hull_verts(bm, scale_verts(DOCA, 0.60))
for ax in [(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)]:
    add_spike(bm, ax, 0.50, 0.24, 0.015, 0.72)
export(bm, "boss", 0.82)   # blades reached +-1.22

# ---- 2. AEGIS: ico core + pentagonal shield ring + studs -------------------
bm = new_bm()
hull_verts(bm, scale_verts(ICO, 0.56))
# 20-vertex star annulus (alternating radii), extruded in Y -> shield ring
rin, rout_a, rout_b, th = 0.66, 1.00, 0.86, 0.09
ring, ring_in = [], []          # BMVerts, top loop
for i in range(20):
    a = TAU * i / 20.0
    r = rout_a if i % 2 == 0 else rout_b
    ring.append(bm.verts.new((math.cos(a) * r, th * 0.5, math.sin(a) * r)))
for i in range(20):
    a = TAU * i / 20.0
    ring_in.append(bm.verts.new((math.cos(a) * rin, th * 0.5, math.sin(a) * rin)))
low = [bm.verts.new((v.co.x, -th * 0.5, v.co.z)) for v in ring + ring_in]
for i in range(20):             # top face + bottom + outer/inner walls
    j = (i + 1) % 20
    bm.faces.new([ring_in[i], ring[i], ring[j], ring_in[j]])
    bm.faces.new([low[i], low[j], low[20 + j], low[20 + i]])
    bm.faces.new([ring[i], low[i], low[j], ring[j]])
    bm.faces.new([ring_in[j], low[20 + j], low[20 + i], ring_in[i]])
for i in range(10):  # studs on the outer peaks
    a = TAU * (2 * i) / 20.0
    add_sphere(bm, 0.055, m_at((math.cos(a) * 0.93, 0.0, math.sin(a) * 0.93)))
export(bm, "aegis")

# ---- 3. MERKABA: twin tetra edge beams + core ------------------------------
bm = new_bm()
for tv in (TET_UP, TET_DOWN):
    vs = [Vector(scale_verts([v], 0.80)[0]) for v in tv]
    for i in range(4):
        for j in range(i + 1, 4):
            add_beam(bm, vs[i], vs[j], 0.065)
    for v in vs:
        add_cube(bm, 0.11, m_at(v))
hull_verts(bm, scale_verts(OCTA, 0.16))
export(bm, "merkaba", 1.12)  # beams at +-0.88 -> fill the cage box

# ---- 4. HYDRA: hexa core + 3 nozzle heads ----------------------------------
# Core fills the cage box like the old plain hexa did; the counter-stubs read
# as dark rubble at gameplay scale, so they're gone.
bm = new_bm()
hull_verts(bm, scale_verts([(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),
                            (1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)], 0.60))
for d in [(0,1,0),(1,0,0),(0,0,-1)]:                       # the three heads
    add_cone(bm, 0.19, 0.12, 0.46, m_at(Vector(d) * 0.72, d), 8)
    add_sphere(bm, 0.13, m_at(Vector(d) * 0.97))
export(bm, "hydra", 0.90)

# ---- 5. TITAN: chunky inverted-tetra slab + lattice beams ------------------
bm = new_bm()
tv = [(v[0]*0.85, v[1]*0.85, v[2]*0.68) for v in TET_DOWN]  # slab: flattened z
hull_verts(bm, tv)
vs = [Vector(v) for v in tv]
for i in range(4):
    for j in range(i + 1, 4):
        add_beam(bm, vs[i], vs[j], 0.12)
for i in range(4):                                          # corner caps
    add_cube(bm, 0.18, m_at(vs[i]))
# girdle: triangle connecting the 3 top-edge midpoints (y = -0.72 level)
top = [vs[i] for i in range(4) if vs[i].y > 0]
if len(top) == 3:
    mids = [(top[0] + top[1]) * 0.5, (top[1] + top[2]) * 0.5, (top[2] + top[0]) * 0.5]
    for i in range(3):
        add_beam(bm, mids[i], mids[(i + 1) % 3], 0.055)
export(bm, "titan", 1.06)

# ---- 6. PRISM: gem-cut octahedron ------------------------------------------
bm = new_bm()
gv = []
for sx in (1,-1):
    for sz in (1,-1):
        gv.append((sx*0.30, 0.72, sz*0.30))                # table
        gv.append((sx*0.98, 0.06, sz*0.98))                # girdle upper
        gv.append((sx*0.72, -0.22, sz*0.72))               # girdle lower
gv.append((0.0, -0.95, 0.0))                               # culet
hull_verts(bm, gv)
export(bm, "prism")

# ---- 7. CHOIR: 8-spike star + bell ring ------------------------------------
bm = new_bm()
hull_verts(bm, scale_verts([(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),
                            (1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)], 0.40))
for sx in (1,-1):
    for sy in (1,-1):
        for sz in (1,-1):
            add_spike(bm, (sx,sy,sz), 0.30, 0.15, 0.012, 0.85)
for i in range(6):                                          # choir bells
    a = TAU * i / 6.0
    add_sphere(bm, 0.105, m_at((math.cos(a)*0.88, 0.0, math.sin(a)*0.88)))
export(bm, "choir", 0.87)   # spikes reached ~1.15

# ---- 8. MONOLITH: obelisk + detached void chip -----------------------------
bm = new_bm()
mv = [(-0.50,-1.00,-0.16), (-0.50,-1.00,0.16), (0.50,-1.00,-0.16), (0.50,-1.00,0.16),
      (-0.36, 0.10,-0.13), (-0.36, 0.10,0.13), (0.36, 0.10,-0.13), (0.36, 0.10,0.13),
      (0.05, 1.00, 0.0)]
hull_verts(bm, mv)
chip = [(0.62,-0.55,0.30),(0.86,-0.38,0.30),(0.66,-0.30,0.48),(0.70,-0.62,0.46)]
hull_verts(bm, chip)
export(bm, "monolith")

print("DONE 8 hulls ->", OUT)
