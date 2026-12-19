# Blender headless bake: two new tileable 1K PBR floor skins for wave-game.
# Run: blender --background --python bake_floors.py
import bpy, math, os
import numpy as np

TAU = math.tau
RES = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")
os.makedirs(OUT, exist_ok=True)

# ---------------- node helpers ----------------
def mN(nt, op, a, b=0.0):
    n = nt.nodes.new('ShaderNodeMath'); n.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: nt.links.new(v, n.inputs[i])
    return n.outputs[0]

def comb(nt, x, y, z):
    n = nt.nodes.new('ShaderNodeCombineXYZ')
    for i, v in enumerate((x, y, z)):
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: nt.links.new(v, n.inputs[i])
    return n.outputs[0]

def vecN(nt, op, a, b=(0.0, 0.0, 0.0)):
    n = nt.nodes.new('ShaderNodeVectorMath'); n.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, (tuple, list)) and not hasattr(v, 'is_output'): n.inputs[i].default_value = v
        else: nt.links.new(v, n.inputs[i])
    return n.outputs[0]

_NT = None

def mix(fac, a, b, blend='MIX'):
    nt = _NT
    n = nt.nodes.new('ShaderNodeMix'); n.data_type = 'RGBA'; n.blend_type = blend
    if isinstance(fac, (int, float)): n.inputs[0].default_value = fac
    else: nt.links.new(fac, n.inputs[0])
    for idx, v in ((6, a), (7, b)):
        if isinstance(v, (tuple, list)):
            vv = list(v)
            if len(vv) == 3: vv.append(1.0)
            n.inputs[idx].default_value = vv
        else: nt.links.new(v, n.inputs[idx])
    return n.outputs[2]

def mapr(nt, v, fmin, fmax, tmin=0.0, tmax=1.0, smooth=True):
    n = nt.nodes.new('ShaderNodeMapRange'); n.clamp = True
    if smooth: n.interpolation_type = 'SMOOTHSTEP'
    n.inputs['From Min'].default_value = fmin
    n.inputs['From Max'].default_value = fmax
    n.inputs['To Min'].default_value = tmin
    n.inputs['To Max'].default_value = tmax
    nt.links.new(v, n.inputs['Value'])
    return n.outputs['Result']

def uv_socket(nt):
    n = nt.nodes.new('ShaderNodeUVMap')
    return n.outputs[0]

def angles(nt, uv):
    sep = nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(uv, sep.inputs[0])
    au = mN(nt, 'MULTIPLY', sep.outputs[0], TAU)
    av = mN(nt, 'MULTIPLY', sep.outputs[1], TAU)
    return au, av

def oct_coords(nt, au, av, scale, aniso=(1.0, 1.0, 1.0), phase=(0.0, 0.0)):
    """4-D torus coords -> perfectly tileable in u and v."""
    au2 = mN(nt, 'ADD', au, phase[0]); av2 = mN(nt, 'ADD', av, phase[1])
    cu = mN(nt, 'COSINE', au2); su = mN(nt, 'SINE', au2)
    cv = mN(nt, 'COSINE', av2); sv = mN(nt, 'SINE', av2)
    v = vecN(nt, 'MULTIPLY', comb(nt, cu, su, cv), (scale*aniso[0], scale*aniso[1], scale*aniso[2]))
    w = mN(nt, 'MULTIPLY', sv, scale)
    return v, w

def noise(nt, v, w, detail=4.0, rough=0.5):
    n = nt.nodes.new('ShaderNodeTexNoise')
    n.noise_dimensions = '4D'
    nt.links.new(v, n.inputs['Vector']); nt.links.new(w, n.inputs['W'])
    n.inputs['Scale'].default_value = 1.0
    n.inputs['Detail'].default_value = detail
    n.inputs['Roughness'].default_value = rough
    return n.outputs['Fac']

def fbm(nt, au, av, scale, octs=((1.0, 0.55, (0.0, 0.0)), (2.3, 0.30, (2.1, 1.3)), (5.1, 0.15, (4.7, 2.9))), aniso=(1.0, 1.0, 1.0)):
    acc = None; tot = 0.0
    for mul, wt, ph in octs:
        v, w = oct_coords(nt, au, av, scale*mul, aniso, ph)
        term = mN(nt, 'MULTIPLY', noise(nt, v, w), wt)
        acc = term if acc is None else mN(nt, 'ADD', acc, term)
        tot += wt
    return mN(nt, 'DIVIDE', acc, tot)

def voro(nt, v, w, scale, feature='DISTANCE_TO_EDGE', randomness=1.0):
    n = nt.nodes.new('ShaderNodeTexVoronoi')
    n.voronoi_dimensions = '4D'
    n.feature = feature
    n.inputs['Scale'].default_value = 1.0
    n.inputs['Randomness'].default_value = randomness
    nt.links.new(v, n.inputs['Vector']); nt.links.new(w, n.inputs['W'])
    return n

def brick_face(nt, uv, bw, bh, mortar, offset=0.0):
    """1.0 on panel faces, 0.0 in mortar grooves (native-tileable brick)."""
    n = nt.nodes.new('ShaderNodeTexBrick')
    nt.links.new(uv, n.inputs['Vector'])
    n.inputs['Scale'].default_value = 1.0
    n.inputs['Brick Width'].default_value = bw
    n.inputs['Row Height'].default_value = bh
    n.inputs['Mortar Size'].default_value = mortar
    n.inputs['Mortar Smooth'].default_value = 0.05
    n.offset = offset
    n.offset_frequency = 2
    n.inputs['Color1'].default_value = (1, 1, 1, 1)
    n.inputs['Color2'].default_value = (1, 1, 1, 1)
    n.inputs['Mortar'].default_value = (0, 0, 0, 1)
    return n.outputs['Color']

# ---------------- themes ----------------
def sacred_tile(nt):
    uv = uv_socket(nt)
    au, av = angles(nt, uv)
    face = brick_face(nt, uv, 0.5, 0.5, 0.018, 0.0)
    groove = mN(nt, 'SUBTRACT', 1.0, face)
    mott = fbm(nt, au, av, 2.2)
    grain = fbm(nt, au, av, 24.0, octs=((1.0, 1.0, (0.0, 0.0)),))
    v, w = oct_coords(nt, au, av, 2.0)
    vor = voro(nt, v, w, 2.0, feature='DISTANCE_TO_EDGE')
    dist = vor.outputs['Distance']
    glow = mapr(nt, dist, 0.0, 0.030, 1.0, 0.0)
    halo = mapr(nt, dist, 0.0, 0.110, 1.0, 0.0)
    alb = mix(mott, (0.055, 0.065, 0.085), (0.130, 0.145, 0.170))
    alb = mix(mN(nt, 'MULTIPLY', groove, 0.9), alb, (0.018, 0.022, 0.032))
    alb = mix(mN(nt, 'MULTIPLY', halo, 0.22), alb, (0.10, 0.22, 0.30))
    alb = mix(glow, alb, (0.55, 0.88, 1.00))
    hgt = mN(nt, 'SUBTRACT', 1.0, mN(nt, 'MULTIPLY', groove, 0.9))
    hgt = mN(nt, 'SUBTRACT', hgt, mN(nt, 'MULTIPLY', glow, 0.35))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.10))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', grain, 0.5), 0.03))
    rgh = mN(nt, 'ADD', 0.60, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.30))
    rgh = mN(nt, 'SUBTRACT', rgh, mN(nt, 'MULTIPLY', glow, 0.35))
    rgh = mN(nt, 'ADD', rgh, mN(nt, 'MULTIPLY', groove, 0.20))
    return alb, hgt, rgh

def titan_grid(nt):
    uv = uv_socket(nt)
    au, av = angles(nt, uv)
    face = brick_face(nt, uv, 0.5, 0.25, 0.014, 0.5)
    groove = mN(nt, 'SUBTRACT', 1.0, face)
    tone = fbm(nt, au, av, 1.4, octs=((1.0, 1.0, (0.0, 0.0)),))
    streak = fbm(nt, au, av, 3.0, octs=((1.0, 0.7, (0.0, 0.0)), (2.7, 0.3, (3.3, 1.1))), aniso=(1.0, 9.0, 1.0))
    scr = mapr(nt, fbm(nt, au, av, 5.0, octs=((1.0, 1.0, (1.7, 0.4)),), aniso=(1.0, 12.0, 1.0)), 0.60, 0.66)
    alb = mix(tone, (0.26, 0.28, 0.32), (0.42, 0.44, 0.48))
    alb = mix(mN(nt, 'MULTIPLY', streak, 0.30), alb, alb, blend='MULTIPLY')
    alb = mix(mN(nt, 'MULTIPLY', streak, 0.10), alb, (0.55, 0.57, 0.62))
    alb = mix(groove, alb, (0.09, 0.10, 0.12))
    alb = mix(mN(nt, 'MULTIPLY', scr, 0.6), alb, (0.60, 0.62, 0.66))
    hgt = mN(nt, 'SUBTRACT', 1.0, groove)
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', streak, 0.5), 0.08))
    hgt = mN(nt, 'SUBTRACT', hgt, mN(nt, 'MULTIPLY', scr, 0.12))
    rgh = mN(nt, 'ADD', 0.42, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', streak, 0.5), 0.35))
    rgh = mN(nt, 'ADD', rgh, mN(nt, 'MULTIPLY', groove, 0.22))
    rgh = mN(nt, 'SUBTRACT', rgh, mN(nt, 'MULTIPLY', scr, 0.10))
    return alb, hgt, rgh

# ---------------- bake pipeline ----------------
def new_img(name, colorspace, float_buf=True):
    img = bpy.data.images.new(name, RES, RES, alpha=False, float_buffer=float_buf)
    img.colorspace_settings.name = colorspace
    return img

def bake_theme(name, builder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    scene.render.bake.margin = 4
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'
    bpy.ops.mesh.primitive_plane_add(size=2)
    ob = bpy.context.active_object
    mat = bpy.data.materials.new(name)
    ob.data.materials.append(mat)
    nt = mat.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    global _NT
    _NT = nt
    alb, hgt, rgh = builder(nt)
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    emis = nt.nodes.new('ShaderNodeEmission')

    img_alb = new_img(name + '_alb', 'sRGB')
    img_rgh = new_img(name + '_rgh', 'Non-Color')
    img_hgt = new_img(name + '_hgt', 'Non-Color')
    img_nor = new_img(name + '_nor', 'Non-Color')

    tex_node = nt.nodes.new('ShaderNodeTexImage')

    def bake_into(img, socket, btype):
        tex_node.image = img
        nt.nodes.active = tex_node
        # wire emission color
        for l in list(emis.inputs['Color'].links): nt.links.remove(l)
        nt.links.new(socket, emis.inputs['Color'])
        for l in list(out.inputs['Surface'].links): nt.links.remove(l)
        nt.links.new(emis.outputs[0], out.inputs['Surface'])
        bpy.ops.object.bake(type=btype)
        print('baked', name, btype, img.name)

    bake_into(img_alb, alb, 'EMIT')
    bake_into(img_rgh, rgh, 'EMIT')
    bake_into(img_hgt, hgt, 'EMIT')
    # normal: bump from baked height, read through a Principled BSDF
    # (the NORMAL bake reads the shading normal of the active BSDF closure)
    bmp = nt.nodes.new('ShaderNodeBump')
    bmp.inputs['Strength'].default_value = 0.6
    bmp.inputs['Distance'].default_value = 0.35
    ht = nt.nodes.new('ShaderNodeTexImage'); ht.image = img_hgt
    nt.links.new(ht.outputs['Color'], bmp.inputs['Height'])
    pr = nt.nodes.new('ShaderNodeBsdfPrincipled')
    nt.links.new(bmp.outputs['Normal'], pr.inputs['Normal'])
    for l in list(out.inputs['Surface'].links): nt.links.remove(l)
    nt.links.new(pr.outputs[0], out.inputs['Surface'])
    tex_node.image = img_nor
    nt.nodes.active = tex_node
    bpy.ops.object.bake(type='NORMAL')
    print('baked', name, 'NORMAL')
    return img_alb, img_rgh, img_hgt, img_nor

def save_jpg(img, path, quality=95):
    sc = bpy.context.scene
    sc.render.image_settings.file_format = 'JPEG'
    sc.render.image_settings.color_mode = 'RGB'
    sc.render.image_settings.quality = quality
    img.save_render(filepath=path, scene=sc)
    print('saved', path)

def save_preview(name, img_alb):
    px = np.array(img_alb.pixels[:]).reshape(RES, RES, 4)
    tiled = np.tile(px[:, :, :3], (3, 3, 1))
    prev = bpy.data.images.new(name + '_prev', RES*3, RES*3, alpha=False, float_buffer=True)
    prev.colorspace_settings.name = 'sRGB'
    flat = np.ones((RES*3, RES*3, 4), dtype=np.float32)
    flat[:, :, :3] = tiled
    prev.pixels = flat.ravel().tolist()
    sc = bpy.context.scene
    sc.render.image_settings.file_format = 'PNG'
    prev.save_render(filepath=os.path.join(OUT, 'preview_' + name + '.png'), scene=sc)
    # seam metric: wrap-around difference
    d_u = np.abs(px[0, :, :3] - px[-1, :, :3]).mean()
    d_v = np.abs(px[:, 0, :3] - px[:, -1, :3]).mean()
    print('SEAM', name, 'u=%.4f v=%.4f' % (d_u, d_v))

def main():
    for name, builder in (('sacred_tile', sacred_tile), ('titan_grid', titan_grid)):
        img_alb, img_rgh, img_hgt, img_nor = bake_theme(name, builder)
        save_jpg(img_alb, os.path.join(OUT, name + '_diff_1k.jpg'))
        save_jpg(img_rgh, os.path.join(OUT, name + '_rough_1k.jpg'))
        save_jpg(img_nor, os.path.join(OUT, name + '_nor_gl_1k.jpg'))
        save_jpg(img_hgt, os.path.join(OUT, name + '_height_dbg.jpg'))
        save_preview(name, img_alb)

main()
