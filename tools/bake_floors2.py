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

# ---------------- themes (floors2: three more families, v2 chunkier) ----------------
def obsidian_gold(nt):
    """Black volcanic glass slabs with bold molten-gold kintsugi veins."""
    uv = uv_socket(nt)
    au, av = angles(nt, uv)
    mott = fbm(nt, au, av, 1.2)
    sheen = fbm(nt, au, av, 4.0, octs=((1.0, 1.0, (0.0, 0.0)),))
    v, w = oct_coords(nt, au, av, 1.15)
    vor = voro(nt, v, w, 1.15, feature='DISTANCE_TO_EDGE', randomness=1.0)
    dist = vor.outputs['Distance']
    core = mapr(nt, dist, 0.0, 0.014, 1.0, 0.0)
    halo = mapr(nt, dist, 0.0, 0.075, 1.0, 0.0)
    alb = mix(mott, (0.018, 0.022, 0.032), (0.050, 0.056, 0.074))
    alb = mix(mN(nt, 'MULTIPLY', sheen, 0.12), alb, (0.10, 0.11, 0.14))
    alb = mix(mN(nt, 'MULTIPLY', halo, 0.35), alb, (0.42, 0.26, 0.08))
    alb = mix(core, alb, (1.00, 0.76, 0.40))
    hgt = mN(nt, 'SUBTRACT', 1.0, mN(nt, 'MULTIPLY', core, 0.5))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.14))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', sheen, 0.5), 0.05))
    rgh = mN(nt, 'ADD', 0.16, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.14))
    rgh = mN(nt, 'ADD', rgh, mN(nt, 'MULTIPLY', core, 0.30))
    return alb, hgt, rgh

def desert_crack(nt):
    """Sun-baked sandstone plates, few bold cracks, strong tonal drift."""
    uv = uv_socket(nt)
    au, av = angles(nt, uv)
    mott = fbm(nt, au, av, 1.0)
    patch = fbm(nt, au, av, 2.2, octs=((1.0, 0.8, (1.3, 2.1)),))
    grain = fbm(nt, au, av, 22.0, octs=((1.0, 1.0, (0.0, 0.0)),))
    v1, w1 = oct_coords(nt, au, av, 1.0)
    d1 = voro(nt, v1, w1, 1.0, feature='DISTANCE_TO_EDGE', randomness=1.0).outputs['Distance']
    v2, w2 = oct_coords(nt, au, av, 2.3, phase=(3.1, 1.7))
    d2 = voro(nt, v2, w2, 2.3, feature='DISTANCE_TO_EDGE', randomness=1.0).outputs['Distance']
    # secondary web only where the patch mask allows (broken, not a full net)
    mask = mapr(nt, patch, 0.52, 0.62)
    web = mN(nt, 'MULTIPLY', mapr(nt, d2, 0.0, 0.008, 1.0, 0.0), mask)
    crack = mN(nt, 'MAXIMUM', mapr(nt, d1, 0.0, 0.011, 1.0, 0.0), mN(nt, 'MULTIPLY', web, 0.8))
    lip = mN(nt, 'MULTIPLY', mapr(nt, d1, 0.0, 0.05, 1.0, 0.0), 0.30)
    alb = mix(mott, (0.46, 0.36, 0.25), (0.72, 0.60, 0.43))
    alb = mix(mN(nt, 'MULTIPLY', patch, 0.35), alb, (0.36, 0.27, 0.19))
    alb = mix(mN(nt, 'MULTIPLY', grain, 0.14), alb, (0.80, 0.72, 0.56))
    alb = mix(mN(nt, 'MULTIPLY', lip, 0.55), alb, (0.34, 0.25, 0.17))
    alb = mix(crack, alb, (0.14, 0.10, 0.07))
    hgt = mN(nt, 'SUBTRACT', 1.0, mN(nt, 'MULTIPLY', crack, 0.85))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.18))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', grain, 0.5), 0.05))
    rgh = mN(nt, 'ADD', 0.72, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.20))
    rgh = mN(nt, 'ADD', rgh, mN(nt, 'MULTIPLY', crack, 0.12))
    return alb, hgt, rgh

def verdant_marble(nt):
    """Dark green polished marble: few wide pale veins + thin gold threads."""
    uv = uv_socket(nt)
    au, av = angles(nt, uv)
    mott = fbm(nt, au, av, 1.0, octs=((1.0, 0.8, (0.0, 0.0)), (2.1, 0.2, (1.4, 0.6))))
    # classic marble: sin phase meandered by noise -> thin controllable veins.
    # phase wraps in TAU so the pattern tiles.
    w1 = mN(nt, 'SUBTRACT', fbm(nt, au, av, 1.4, octs=((1.0, 1.0, (0.0, 0.0)),)), 0.5)
    w2 = mN(nt, 'SUBTRACT', fbm(nt, au, av, 2.8, octs=((1.0, 1.0, (2.6, 1.1)),)), 0.5)
    # integer TAU multipliers keep u AND v perfectly periodic
    ph_m = mN(nt, 'ADD', mN(nt, 'ADD', mN(nt, 'MULTIPLY', au, TAU * 1.0),
            mN(nt, 'MULTIPLY', av, TAU * 2.0)), mN(nt, 'MULTIPLY', w1, TAU * 1.2))
    ph_m2 = mN(nt, 'ADD', mN(nt, 'ADD', mN(nt, 'MULTIPLY', au, TAU * 3.0),
            mN(nt, 'MULTIPLY', av, TAU * 1.0)), mN(nt, 'MULTIPLY', w2, TAU * 1.5))
    ph_g = mN(nt, 'ADD', mN(nt, 'ADD', mN(nt, 'MULTIPLY', au, TAU * 2.0),
            mN(nt, 'MULTIPLY', av, TAU * 5.0)), mN(nt, 'MULTIPLY', w2, TAU * 1.8))
    s_m = mN(nt, 'ABSOLUTE', mN(nt, 'SINE', ph_m))
    s_m2 = mN(nt, 'ABSOLUTE', mN(nt, 'SINE', ph_m2))
    s_g = mN(nt, 'ABSOLUTE', mN(nt, 'SINE', ph_g))
    # cluster masks: leave patches of solid stone between vein families
    cl1 = mapr(nt, fbm(nt, au, av, 1.1, octs=((1.0, 1.0, (0.7, 2.3)),)), 0.36, 0.60)
    cl2 = mapr(nt, fbm(nt, au, av, 1.3, octs=((1.0, 1.0, (3.9, 0.4)),)), 0.40, 0.64)
    band_m = mapr(nt, s_m, 0.26, 0.04, 0.0, 1.0)
    band_m = mN(nt, 'MULTIPLY', mN(nt, 'MULTIPLY', band_m, band_m), cl1)
    band_m2 = mapr(nt, s_m2, 0.16, 0.03, 0.0, 1.0)
    band_m2 = mN(nt, 'MULTIPLY', mN(nt, 'MULTIPLY', band_m2, band_m2), cl2)
    band_m = mN(nt, 'MAXIMUM', band_m, mN(nt, 'MULTIPLY', band_m2, 0.55))
    band_g = mapr(nt, s_g, 0.14, 0.025, 0.0, 1.0)
    band_g = mN(nt, 'MULTIPLY', mN(nt, 'MULTIPLY', band_g, band_g), cl1)
    alb = mix(mott, (0.030, 0.055, 0.048), (0.075, 0.110, 0.096))
    alb = mix(mN(nt, 'MULTIPLY', band_g, 0.55), alb, (0.55, 0.44, 0.20))
    alb = mix(mN(nt, 'MULTIPLY', band_m, 0.85), alb, (0.72, 0.80, 0.76))
    hgt = mN(nt, 'ADD', 1.0, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.10))
    hgt = mN(nt, 'ADD', hgt, mN(nt, 'MULTIPLY', band_m, 0.10))
    rgh = mN(nt, 'ADD', 0.24, mN(nt, 'MULTIPLY', mN(nt, 'SUBTRACT', mott, 0.5), 0.16))
    rgh = mN(nt, 'SUBTRACT', rgh, mN(nt, 'MULTIPLY', band_m, 0.10))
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
    for name, builder in (('obsidian_gold', obsidian_gold), ('desert_crack', desert_crack), ('verdant_marble', verdant_marble)):
        img_alb, img_rgh, img_hgt, img_nor = bake_theme(name, builder)
        save_jpg(img_alb, os.path.join(OUT, name + '_diff_1k.jpg'))
        save_jpg(img_rgh, os.path.join(OUT, name + '_rough_1k.jpg'))
        save_jpg(img_nor, os.path.join(OUT, name + '_nor_gl_1k.jpg'))
        save_jpg(img_hgt, os.path.join(OUT, name + '_height_dbg.jpg'))
        save_preview(name, img_alb)

main()
