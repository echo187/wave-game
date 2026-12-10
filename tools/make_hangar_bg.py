# Generates assets/nebulae/hangar.png - the retro hangar bay where the player
# ship sits DOCKED. Composition (1280x720): one-point perspective bay with the
# vanishing point right-of-centre so the LEFT WALL reads as a wall; that wall
# carries a big multi-pane VIEWPORT WINDOW (stars + nebula glow inside); the
# floor on the right holds a docking cradle with clamp arms, hazard chevrons
# and a wireframe sierpinski ship docked above it; the back wall has the split
# hangar door with status lamps and chevrons; ceiling/floor light strips recede
# in dashes; CRT scanlines + grain + vignette finish it.
# Re-run:  python tools/make_hangar_bg.py
import numpy as np
from PIL import Image, ImageDraw

W, H = 1280, 720
img = np.zeros((H, W, 3), np.float32)
rng = np.random.default_rng(11)

STEEL = np.array([0.55, 0.68, 0.85], np.float32)
TEAL = np.array([0.35, 0.95, 1.00], np.float32)
AMBER = np.array([1.00, 0.72, 0.25], np.float32)

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

# --- base: dark steel-blue interior, brighter toward the bay end ---
img[..., 0] = 0.034 + 0.020 * (1 - yy / H)
img[..., 1] = 0.046 + 0.032 * (1 - yy / H)
img[..., 2] = 0.064 + 0.052 * (1 - yy / H)

# vanishing point right-of-centre so the left wall dominates
VPX, VPY = W * 0.60, H * 0.44
bx0, bx1, by0, by1 = W * 0.42, W * 0.78, H * 0.22, H * 0.72   # back wall rect

def seg(p0, p1, col, amt):
    """simple anti-aliased-ish line via dense additive sampling"""
    x0, y0 = p0
    x1, y1 = p1
    n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 2
    t = np.linspace(0, 1, n)
    xs = np.round(x0 + (x1 - x0) * t).astype(int)
    ys = np.round(y0 + (y1 - y0) * t).astype(int)
    ok = (xs >= 0) & (xs < W) & (ys >= 0) & (ys < H)
    img[ys[ok], xs[ok]] += col * amt

def fill_poly(pts, col, amt):
    global img
    m = Image.new('L', (W, H), 0)
    ImageDraw.Draw(m).polygon([(float(a), float(b)) for a, b in pts], fill=255)
    m = np.asarray(m, np.float32) / 255.0
    img += (m * amt)[..., None] * col

# soft teal ambient glow around the far door
dg = np.sqrt(((xx - (bx0 + bx1) / 2) / 520.0) ** 2 + ((yy - VPY) / 330.0) ** 2)
glow = np.clip(1.0 - dg, 0, 1) ** 2.2
img += (glow * 0.020)[..., None] * np.array([1.0, 4.0, 6.0], np.float32) * 0.01
img[..., 1] += glow * 0.095
img[..., 2] += glow * 0.135

# ---------------------------------------------------------------- back wall
bw = ((xx >= bx0) & (xx <= bx1) & (yy >= by0) & (yy <= by1)).astype(np.float32)
img += (bw * 0.014)[..., None] * STEEL

# --- split hangar door ---
dx0, dx1 = bx0 + 40, bx1 - 40
dy0, dy1 = by0 + 26, by1 - 10
door = ((xx >= dx0) & (xx <= dx1) & (yy >= dy0) & (yy <= dy1)).astype(np.float32)
dy_ = (yy - dy0) / (dy1 - dy0)
img += (door * (0.070 + 0.040 * (1 - dy_)))[..., None] * np.array([0.45, 0.62, 0.85], np.float32)
for k in range(1, 6):
    ry_ = dy0 + (dy1 - dy0) * k / 6.0
    seg((dx0, ry_), (dx1, ry_), STEEL, 0.05)
sxm = (dx0 + dx1) / 2.0
seam = np.exp(-((xx - sxm) ** 2) / 3.0) * door
img += (seam * 0.5)[..., None] * TEAL
seg((dx0, dy0), (dx1, dy0), STEEL, 0.30)
seg((dx0, dy1), (dx1, dy1), STEEL, 0.30)
seg((dx0, dy0), (dx0, dy1), STEEL, 0.30)
seg((dx1, dy0), (dx1, dy1), STEEL, 0.30)

# status lamps along the door head
lamp_cols = [(1, 0.3, 0.3), (1, 0.7, 0.2), (0.3, 1, 0.4), (1, 0.7, 0.2), (0.3, 1, 0.4), (1, 0.3, 0.3)]
for k, lc in enumerate(lamp_cols):
    lx = dx0 + (dx1 - dx0) * (k + 0.5) / len(lamp_cols)
    fill_poly([(lx - 3, dy0 + 4), (lx + 3, dy0 + 4), (lx + 3, dy0 + 10), (lx - 3, dy0 + 10)],
              np.array(lc, np.float32), 0.9)
    halo = np.exp(-(((xx - lx) ** 2) / 60.0 + ((yy - dy0 - 7) ** 2) / 30.0))
    img += halo[..., None] * np.array(lc, np.float32) * 0.10

# hazard chevrons under the door
chy0, chy1 = dy1 + 6, min(dy1 + 26, H - 4)
chband = ((xx >= dx0) & (xx <= dx1) & (yy >= chy0) & (yy <= chy1)).astype(np.float32)
chev = (((xx + (yy - chy0) * 1.2) % 36) < 18).astype(np.float32)
img += (chband * chev * 0.16)[..., None] * AMBER

# ------------------------------------------------------------ wall edges
# structural frames: nested rectangles from screen border to the back wall,
# eased so spacing compresses toward the vanishing point (depth cue)
def lerp_pt(t, front, back):
    e = ease(t)
    return (front[0] + (back[0] - front[0]) * e, front[1] + (back[1] - front[1]) * e)

def ease(t):
    return t ** 1.55

FRONT = [(-170, -90), (W + 170, -90), (W + 170, H + 90), (-170, H + 90)]  # near frame (off-screen)
BACK = [(bx0, by0), (bx1, by0), (bx1, by1), (bx0, by1)]
N_FRAMES = 7
for i in range(N_FRAMES):
    t = 0.06 + 0.94 * (i / (N_FRAMES - 1.0)) ** 1.0
    corners = [lerp_pt(t, FRONT[k], BACK[k]) for k in range(4)]
    fall = 0.30 + 0.70 * (1 - t)  # nearer frames brighter
    for k in range(4):
        a = corners[k]
        b = corners[(k + 1) % 4]
        seg(a, b, STEEL, 0.16 * fall)
    # dashed teal ceiling strip on the top edge, amber floor strip on the bottom
    tx0, ty0 = corners[0]
    tx1, ty1 = corners[1]
    span = tx1 - tx0
    n_dash = max(6, int(span / 46))
    for d in range(n_dash):
        if d % 2:
            continue
        da = tx0 + span * d / n_dash
        db = tx0 + span * (d + 0.62) / n_dash
        seg((da, ty0), (db, ty0), TEAL, 0.55 * fall)
    fx0, fy0 = corners[3]
    fx1, fy1 = corners[2]
    fspan = fx1 - fx0
    n_dash = max(6, int(fspan / 52))
    for d in range(n_dash):
        if d % 2:
            continue
        da = fx0 + fspan * d / n_dash
        db = fx0 + fspan * (d + 0.6) / n_dash
        seg((da, fy0), (db, fy0), AMBER, 0.30 * fall)

# corner depth lines (floor/ceiling diagonals to the back wall corners)
for fk, bk in ((0, 0), (3, 3)):
    seg(FRONT[fk], BACK[bk], STEEL, 0.10)
seg(FRONT[1], BACK[1], STEEL, 0.08)
seg(FRONT[2], BACK[2], STEEL, 0.08)
def wall_pt(t, v, lin=False):
    # interpolate along the left edge of frame(t) between its top and bottom corners
    e = t if lin else ease(t)
    xt = FRONT[0][0] + (BACK[0][0] - FRONT[0][0]) * e
    yt_top = FRONT[0][1] + (BACK[0][1] - FRONT[0][1]) * e
    yt_bot = FRONT[3][1] + (BACK[3][1] - FRONT[3][1]) * e
    return (xt, yt_top + (yt_bot - yt_top) * v)


# ---------------------------------------------------- left wall shading
# fake ambient occlusion: the near wall is darker, brighter toward the bay end,
# plus a faint vertical panel gradient so the surface reads as a wall
wl = [wall_pt(0.0, 0.0), wall_pt(0.0, 1.0), wall_pt(1.0, 1.0), wall_pt(1.0, 0.0)]
wm = Image.new('L', (W, H), 0)
ImageDraw.Draw(wm).polygon([(float(a), float(b)) for a, b in wl], fill=255)
wm = np.asarray(wm, np.float32) / 255.0
# depth ramp along x: brighter toward the back wall (VPX side)
depth = np.clip((xx - wl[0][0]) / (bx0 - wl[0][0]), 0, 1) ** 1.2
img += (wm * depth * 0.030)[..., None] * np.array([0.55, 0.75, 1.0], np.float32)
# vertical falloff so the wall corners stay darker
vfall = 1.0 - 0.55 * np.abs(yy / H - 0.5) * 2.0
img += (wm * depth * vfall * 0.02)[..., None] * np.array([0.4, 0.6, 0.9], np.float32)

# ---------------------------------------------------- left wall viewport window
# Window sits on the left wall between two depth slices, drawn as a quad.
# Wall surface point at depth t and vertical fraction v:

wA = wall_pt(0.34, 0.14, True)
wB = wall_pt(0.72, 0.20, True)
wC = wall_pt(0.72, 0.62, True)
wD = wall_pt(0.34, 0.56, True)
# window recess: dark space fill
fill_poly([wA, wB, wC, wD], np.array([0.010, 0.016, 0.045], np.float32), 1.0)
# faint nebula glow inside the window
m = Image.new('L', (W, H), 0)
ImageDraw.Draw(m).polygon([(float(a), float(b)) for a, b in (wA, wB, wC, wD)], fill=255)
m = np.asarray(m, np.float32) / 255.0
neb = np.exp(-(((xx - W * 0.10) / 260.0) ** 2 + ((yy - H * 0.40) / 200.0) ** 2))
img += (m * neb * 0.10)[..., None] * np.array([0.6, 0.35, 0.9], np.float32)
# stars inside the window
for _ in range(220):
    sxr = rng.uniform(min(wA[0], wD[0]), max(wB[0], wC[0]))
    syr = rng.uniform(min(wA[1], wB[1]), max(wC[1], wD[1]))
    xi, yi = int(sxr), int(syr)
    if 0 <= xi < W and 0 <= yi < H and m[yi, xi] > 0.5:
        b = rng.uniform(0.25, 0.95)
        img[yi, xi] += np.array([b * 0.85, b * 0.9, b])
# window frame + mullions
seg(wA, wB, STEEL, 0.35)
seg(wB, wC, STEEL, 0.35)
seg(wC, wD, STEEL, 0.35)
seg(wD, wA, STEEL, 0.35)
for k in (1, 2):
    f = k / 3.0
    pA = (wA[0] + (wD[0] - wA[0]) * f, wA[1] + (wD[1] - wA[1]) * f)
    pB = (wB[0] + (wC[0] - wB[0]) * f, wB[1] + (wC[1] - wB[1]) * f)
    seg(pA, pB, STEEL, 0.28)
seg(((wA[0] + wD[0]) / 2, (wA[1] + wD[1]) / 2), ((wB[0] + wC[0]) / 2, (wB[1] + wC[1]) / 2), STEEL, 0.28)

# ------------------------------------------------------ docking cradle (floor)
# Cradle platform on the right side of the floor, ship docked above it.
ccx, ccy = W * 0.66, H * 0.80          # cradle centre on the floor
cw, ch = 300.0, 64.0                    # platform size
plat = [(ccx - cw / 2, ccy), (ccx + cw / 2, ccy),
        (ccx + cw / 2 + 34, ccy + ch * 0.55), (ccx - cw / 2 - 34, ccy + ch * 0.55)]
fill_poly(plat, np.array([0.10, 0.14, 0.22], np.float32), 0.9)
for k in range(4):
    a = plat[k]
    b = plat[(k + 1) % 4]
    seg(a, b, STEEL, 0.30)
# hazard chevron ring around the cradle on the floor
hz = ((xx >= ccx - cw / 2 - 70) & (xx <= ccx + cw / 2 + 70) &
      (yy >= ccy - 14) & (yy <= ccy + 6)).astype(np.float32)
chev2 = (((xx) % 30) < 15).astype(np.float32)
img += (hz * chev2 * 0.14)[..., None] * AMBER
# clamp arms rising from the platform toward the ship
for sgn in (-1, 1):
    ax = ccx + sgn * (cw / 2 - 30)
    seg((ax, ccy), (ax - sgn * 14, ccy - 88), STEEL, 0.45)
    seg((ax - sgn * 14, ccy - 88), (ax + sgn * 26, ccy - 118), STEEL, 0.45)
    fill_poly([(ax - sgn * 20, ccy - 122), (ax + sgn * 30, ccy - 122),
               (ax + sgn * 30, ccy - 110), (ax - sgn * 20, ccy - 110)], TEAL, 0.5)
# landing lights on the platform corners
for sgn in (-1, 1):
    lx = ccx + sgn * (cw / 2 + 16)
    halo = np.exp(-(((xx - lx) ** 2) / 90.0 + ((yy - (ccy + 10)) ** 2) / 40.0))
    img += halo[..., None] * AMBER * 0.22

# ------------------------------------------------- the docked ship (wireframe)
# sierpinski-tetrahedron style: an equilateral triangle with the classic
# centre-removed lattice, plus a small hex core and engine glow beneath.
scx, scy = W * 0.66, H * 0.50     # ship centre (hovering over the cradle)
side = 210.0
def tri_pts(cx_, cy_, s_):
    hgt = s_ * np.sqrt(3) / 2
    return [(cx_, cy_ - hgt * 0.62), (cx_ - s_ / 2, cy_ + hgt * 0.38), (cx_ + s_ / 2, cy_ + hgt * 0.38)]

def sierp(p0, p1, p2, depth):
    if depth == 0:
        seg(p0, p1, TEAL, 0.55)
        seg(p1, p2, TEAL, 0.55)
        seg(p2, p0, TEAL, 0.55)
        return
    m01 = ((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)
    m12 = ((p1[0] + p2[0]) / 2, (p1[1] + p2[1]) / 2)
    m20 = ((p2[0] + p0[0]) / 2, (p2[1] + p0[1]) / 2)
    sierp(p0, m01, m20, depth - 1)
    sierp(m01, p1, m12, depth - 1)
    sierp(m20, m12, p2, depth - 1)

T = tri_pts(scx, scy, side)
sierp(T[0], T[1], T[2], 3)
# outer hull glow
hull = tri_pts(scx, scy, side + 26)
sierp(hull[0], hull[1], hull[2], 1)
# hull bloom: soft teal halo around the ship
shipmask = np.exp(-(((xx - scx) / 190.0) ** 2 + ((yy - scy) / 170.0) ** 2))
img += (shipmask * 0.05)[..., None] * TEAL
# engine glow under the ship (docked: gentle idle shimmer)
eng = np.exp(-(((xx - scx) / 46.0) ** 2 + ((yy - (scy + 120)) / 22.0) ** 2))
img += (eng * 0.5)[..., None] * TEAL
# docking shadow on the platform
shd = np.exp(-(((xx - ccx) / 150.0) ** 2 + ((yy - ccy) / 16.0) ** 2))
img -= (shd * 0.05)[..., None] * STEEL

# ------------------------------------------------------------- retro finish
scan = 1.0 - 0.060 * ((yy.astype(np.int32) % 3) == 0)
img *= scan[..., None]
img += rng.normal(0.0, 0.005, img.shape).astype(np.float32)
v = ((xx - W / 2) / (W * 0.62)) ** 2 + ((yy - H / 2) / (H * 0.62)) ** 2
vig = np.clip(1.0 - v * 0.42, 0.5, 1.0)
img *= vig[..., None]

out = np.zeros((H, W, 4), np.uint8)
out[..., :3] = (np.clip(img, 0, 1) * 255).astype(np.uint8)
out[..., 3] = 255
Image.fromarray(out, 'RGBA').save('assets/nebulae/hangar.png')
print('wrote assets/nebulae/hangar.png')
