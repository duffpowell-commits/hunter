# Builds assets/models/cain_v5.glb: Cain's human guise (v5 design) on the SHARED 65-bone skeleton.
# HUNTER-RIG-001 prototype, Dec 3 2026. Free tooling only: Blender 4.2 LTS, headless, no add-ons
# beyond the bundled glTF IO. Run from the repo root:
#   blender -b -P tools/blender/build_cain_v5.py -- assets/models/cain_v5.glb
# Provenance (assets/models/SOURCES.md):
#   - Skeleton and body base: Quaternius UAL1 "Standard" mannequin (CC0), already in this repo.
#     The body is decimated, the head removed, and the outfit pushed out into real geometry.
#   - Head, face, ears, eyes, teeth, hair, collar, cuffs, hem, zip edges, sleeve pocket and sneaker
#     soles: modelled here from numbers in this file (original work, no reference mesh, no scans,
#     no generated images). Matches the approved v5 text description: dark wavy hair, amber eyes,
#     worn brown bomber over a grey tee, dark jeans, scuffed sneakers.
# Output: one mesh, one material, vertex colour red = outfit zone / 15 (cain_rig.gd reads it),
# shape keys "strained" and "grin" (neutral = basis), skinned to the unchanged armature, no clips.
# Coordinates below are glTF/Godot space (metres, +Y up, +Z his front, +X his left), T-pose.
import bpy, bmesh, math, sys, random
from mathutils import Vector
from mathutils.kdtree import KDTree

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/cain_v5.glb"
SRC = "assets/models/ual1_standard.glb"
BODY_TRIS = 1440                      # decimated body budget (the whole model must stay < 5000; was 1650 before the Dec 5 lids + brows)

# Zones: must match cain_rig.gd Zone.
SKIN, HAIR, JACKET, RIB, TEE, JEANS, SNEAKER, SOLE, ZIP, EYE, MOUTH, TEETH, BROW, PUPIL, LIP, SCLERA = range(16)
ZONE_RGB = {SKIN: (0.71, 0.56, 0.47), HAIR: (0.17, 0.13, 0.10), JACKET: (0.29, 0.21, 0.16),
    RIB: (0.19, 0.14, 0.12), TEE: (0.37, 0.35, 0.33), JEANS: (0.20, 0.22, 0.26), SNEAKER: (0.40, 0.33, 0.29),
    SOLE: (0.67, 0.64, 0.56), ZIP: (0.63, 0.49, 0.24), EYE: (1.0, 0.66, 0.2), MOUTH: (0.12, 0.03, 0.04),
    TEETH: (0.88, 0.84, 0.74), BROW: (0.13, 0.10, 0.08), PUPIL: (0.02, 0.02, 0.02), LIP: (0.62, 0.44, 0.40),
    SCLERA: (0.86, 0.82, 0.74)}


def B(p):            # glTF -> Blender
    return Vector((p[0], -p[2], p[1]))


def G(v):            # Blender -> glTF
    return Vector((v.x, v.z, -v.y))


def ss(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def gauss(d, s):
    return math.exp(-(d * d) / (2 * s * s))


# ------------------------------------------------------------------ import the shared mannequin
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = bpy.data.objects["Armature"]
src = bpy.data.objects["Mannequin"]
for o in list(bpy.data.objects):
    if o not in (arm, src):
        bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
arm.animation_data_clear()
GROUPS = [g.name for g in src.vertex_groups]


def dominant(v, obj):
    g = max(v.groups, key=lambda g: g.weight)
    return obj.vertex_groups[g.group].name


def zone_of(p, bone):
    """Same rules as cain_rig.gd zone_of (the jacket/tee/jeans split on the bind pose)."""
    ax = abs(p.x)
    if bone.startswith(("hand", "index", "middle", "ring", "pinky", "thumb")):
        return SKIN
    if bone in ("Head", "neck_01"):
        return RIB if p.y < 1.475 else SKIN
    if bone.startswith("lowerarm"):
        return RIB if ax > 0.665 else JACKET
    if bone.startswith(("foot", "ball")):
        return SOLE if p.y < 0.035 else SNEAKER
    if bone.startswith(("thigh", "calf")):
        return JEANS
    if bone == "pelvis":
        if p.y > 0.965 and p.z > 0.0 and ax < 0.10:
            return TEE
        return RIB if p.y > 0.975 else JEANS
    if p.z > 0.02 and 0.98 < p.y < 1.46:
        if ax < 0.075:
            return TEE
        if ax < 0.088:
            return ZIP
    if bone == "spine_01" and p.y < 1.035:
        return RIB
    return JACKET


# Original body points by bone, for fitting rings around limbs (cuffs, collar, hem).
ORIG = [(G(v.co), dominant(v, src)) for v in src.data.vertices]


def ring_fit(sel):
    pts = [p for p, b in ORIG if sel(p, b)]
    c = sum(pts, Vector()) / len(pts)
    return c, pts

# ------------------------------------------------------------------ body: headless, decimated, outfit pushed out
body = src.copy()
body.data = src.data.copy()
body.name = "CainBody"
bpy.context.collection.objects.link(body)
bm = bmesh.new()
bm.from_mesh(body.data)
dl = bm.verts.layers.deform.active
names = {i: g.name for i, g in enumerate(body.vertex_groups)}
kill = [v for v in bm.verts if names[max(v[dl].items(), key=lambda kv: kv[1])[0]] == "Head"]
bmesh.ops.delete(bm, geom=kill, context="VERTS")
bm.to_mesh(body.data)
bm.free()
body.data.calc_loop_triangles()
dec = body.modifiers.new("dec", "DECIMATE")
dec.ratio = BODY_TRIS / max(1, len(body.data.loop_triangles))
bpy.context.view_layer.objects.active = body
for o in bpy.context.selected_objects:
    o.select_set(False)
body.select_set(True)
bpy.ops.object.modifier_apply(modifier="dec")
# Push the outfit off the body: the bomber has bulk, ribbed bands stand proud, the tee sits behind
# the open jacket, sneakers are chunky with a sole lip. Real geometry, not only colour.
PUSH = {JACKET: 0.020, RIB: 0.026, TEE: -0.004, ZIP: 0.026, JEANS: 0.006, SNEAKER: 0.014, SOLE: 0.020, SKIN: 0.0}
me = body.data
for v in me.vertices:
    p = G(v.co)
    b = dominant(v, body)
    z = zone_of(p, b)
    n = G(v.normal)
    d = PUSH.get(z, 0.0)
    if z == JACKET and b.startswith(("upperarm", "lowerarm")):
        d = 0.016 + 0.006 * gauss(abs(p.x) - 0.47, 0.04)        # sleeve bunches at the elbow
    if z == JACKET and b.startswith("spine"):
        d += 0.008 * gauss(p.y - 1.25, 0.08)                    # puffed bomber body
    if z == SOLE:
        n = Vector((n.x, 0.0, n.z)).normalized() if Vector((n.x, n.z)).length > 0.2 else n
    v.co = B(p + n * d)
body["zones"] = [zone_of(G(v.co), dominant(v, body)) for v in me.vertices]
for poly in me.polygons:
    poly.use_smooth = True

# ------------------------------------------------------------------ helpers to build parts
parts = []          # (name, bmesh, zone per vertex, explicit weights or None)


def new_part(name):
    bmx = bmesh.new()
    parts.append([name, bmx, [], None])
    return parts[-1]


def add_v(part, p, zone):
    v = part[1].verts.new(B(p))
    part[2].append(zone)
    return v


def grid_faces(part, rows, flip=False, close=True):
    """rows: list of vertex lists (same length). Quads between neighbouring rows, wrapped if close."""
    bmx = part[1]
    for r in range(len(rows) - 1):
        a, b = rows[r], rows[r + 1]
        n = len(a)
        for i in range(n if close else n - 1):
            j = (i + 1) % n
            q = [a[i], a[j], b[j], b[i]]
            if flip:
                q.reverse()
            try:
                bmx.faces.new(q)
            except ValueError:
                pass


def band(part, centre, axis, rx, rz, y0, y1, zone, segs=14, gap=0.0, rows=3, bulge=0.0):
    """A ribbed band around an axis ('y' torso/neck, 'x' arm). gap = radians left open at the front."""
    rws = []
    for r in range(rows):
        t = r / (rows - 1)
        h = y0 + (y1 - y0) * t
        k = 1.0 + bulge * math.sin(math.pi * t)
        row = []
        for s in range(segs + (1 if gap > 0 else 0)):
            if gap > 0:
                a = gap / 2 + (2 * math.pi - gap) * s / segs
            else:
                a = 2 * math.pi * s / segs
            if axis == "y":
                p = Vector((centre.x + math.sin(a) * rx * k, h, centre.z + math.cos(a) * rz * k))
            else:
                p = Vector((h, centre.y + math.sin(a) * rx * k, centre.z + math.cos(a) * rz * k))
            row.append(add_v(part, p, zone))
        rws.append(row)
    grid_faces(part, rws, flip=(axis == "x" and centre.x < 0) ^ (axis == "y"), close=(gap == 0))
    return rws


def radii(pts, c, axis):
    if axis == "y":
        return max(abs(p.x - c.x) for p in pts), max(abs(p.z - c.z) for p in pts)
    return max(abs(p.y - c.y) for p in pts), max(abs(p.z - c.z) for p in pts)

# Collar: a stand-up ribbed collar, open at the front where the jacket opens.
c, pts = ring_fit(lambda p, b: b in ("neck_01", "spine_03") and 1.44 < p.y < 1.50)
rx, rz = radii(pts, c, "y")
col = new_part("collar")
band(col, c, "y", rx * 0.80 + 0.03, rz * 0.80 + 0.03, 1.455, 1.535, RIB, segs=16, gap=0.9, rows=3, bulge=0.05)
# Hem band: the bomber's ribbed waist, open at the front.
c, pts = ring_fit(lambda p, b: b in ("spine_01", "pelvis") and 1.00 < p.y < 1.05)
rx, rz = radii(pts, c, "y")
hem = new_part("hem")
band(hem, c, "y", rx + 0.03, rz + 0.03, 0.985, 1.045, RIB, segs=16, gap=0.55, rows=3, bulge=0.06)
# Cuffs: ribbed bands at both wrists.
for sx in (1, -1):
    c, pts = ring_fit(lambda p, b, sx=sx: b.startswith("lowerarm") and p.x * sx > 0.64 and p.x * sx < 0.70)
    ry, rz = radii(pts, c, "x")
    cuff = new_part("cuff")
    band(cuff, c, "x", ry + 0.026, rz + 0.026, 0.655 * sx, 0.715 * sx, RIB, segs=10, rows=3, bulge=0.08)
# Sleeve pocket (bomber utility pocket) on his left upper arm, plus a zip pull on each edge.
pk = new_part("pocket")
pc = Vector((0.30, 1.47, -0.01))
c, pts = ring_fit(lambda p, b: b == "upperarm_l" and 0.28 < p.x < 0.32)
top = max(p.y for p in pts) + 0.022
box = [Vector((pc.x + dx, top + dy, pc.z + dz)) for dx in (-0.04, 0.04) for dy in (-0.012, 0.012) for dz in (-0.045, 0.045)]
vs = [add_v(pk, p, RIB if p.y > top else JACKET) for p in box]
for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
    pk[1].faces.new([vs[i] for i in q])
for sx in (1, -1):
    zp = new_part("zip_pull")
    q = [add_v(zp, Vector((sx * 0.083 + dx, 1.43 + dy, 0.135)), ZIP) for dx, dy in ((-0.007, 0), (0.007, 0), (0.007, -0.03), (-0.007, -0.03))]
    zp[1].faces.new(q if sx > 0 else list(reversed(q)))

# ------------------------------------------------------------------ head: lathe + facial features
HC = Vector((0.0, 1.69, 0.0))
# Vertical samples (y), dense across the face, with the four collapsed mouth rows.
MOUTH_Y = 1.628
YS = [1.515, 1.54, 1.565, 1.585, 1.598, 1.608, 1.617, MOUTH_Y + 0.0045, MOUTH_Y + 0.0015, MOUTH_Y - 0.0015,
      MOUTH_Y - 0.0045, 1.638, 1.648, 1.66, 1.672, 1.684, 1.696, 1.706, 1.716, 1.727, 1.74, 1.756, 1.775,
      1.795, 1.812, 1.826]
MOUTH_ROWS = (7, 8, 9, 10)
NU = 30
US = []
for i in range(NU):
    s = -1 + 2 * i / NU                     # -1..1 around, 0 = front; denser at the front
    US.append(math.copysign(abs(s) ** 1.25, s) * math.pi)


def head_radius(y):
    """Half-width (x) and half-depth (z) of the head at height y: neck, jaw, cheek, cranium."""
    if y < 1.585:
        k = ss(1.515, 1.585, y)
        return 0.052 + 0.012 * k, 0.055 + 0.02 * k
    w = 0.069 + 0.009 * ss(1.585, 1.66, y) + 0.006 * ss(1.66, 1.74, y)
    d = 0.078 + 0.020 * ss(1.585, 1.70, y)
    top = ss(1.75, 1.83, y)
    w *= math.sqrt(max(0.0, 1 - top * top * 0.92))
    d *= math.sqrt(max(0.0, 1 - top * top * 0.85))
    return max(w, 0.006), max(d, 0.008)


def face_bump(u, y):
    """Outward offset (m) for features on the front of the head. u: angle (0 front)."""
    f = 0.0
    front = gauss(u, 0.9)
    f += 0.030 * gauss(u, 0.12) * ss(1.645, 1.70, y) * (1 - ss(1.708, 1.722, y))          # nose bridge + tip (Dec 5: firmer bridge)
    f += 0.012 * gauss(u, 0.22) * gauss(y - 1.652, 0.01)                                  # nose wings
    f += 0.013 * gauss(abs(u) - 0.42, 0.30) * gauss(y - 1.722, 0.009)                     # brow ridge (Dec 5: heavier)
    f -= 0.015 * gauss(abs(u) - 0.42, 0.17) * gauss(y - 1.704, 0.012)                     # eye sockets
    f += 0.009 * gauss(abs(u) - 0.85, 0.25) * gauss(y - 1.672, 0.018)                     # cheekbones
    f += 0.008 * gauss(u, 0.35) * gauss(y - 1.637, 0.006)                                  # upper lip
    f += 0.006 * gauss(u, 0.33) * gauss(y - 1.618, 0.006)                                  # lower lip
    f += 0.010 * gauss(u, 0.30) * gauss(y - 1.588, 0.012)                                  # chin
    f += 0.004 * gauss(abs(u) - 1.2, 0.3) * gauss(y - 1.595, 0.02)                         # jaw angle
    return f * front


def head_point(u, y):
    rx, rz = head_radius(y)
    if y < 1.60:
        # Under the jaw the front tucks in to the neck: a real chin and jawline, not a long face.
        k = ss(1.545, 1.60, y)
        if math.cos(u) > 0:
            rz = rz * (0.62 + 0.38 * k) + 0.0 * k
        rx *= 0.82 + 0.18 * k
    p = Vector((math.sin(u) * rx, y, math.cos(u) * rz))
    out = Vector((math.sin(u), 0.0, math.cos(u))).normalized()
    p += out * face_bump(u, y)
    return p + Vector((HC.x, 0.0, HC.z - 0.008))


head = new_part("head")
hrows = []
heads = []
for yi, y in enumerate(YS):
    row = []
    for u in US:
        p = head_point(u, y)
        z = SKIN
        mouth_w = 0.40
        if yi in MOUTH_ROWS and abs(u) < mouth_w:
            z = TEETH if yi in (8, 9) else MOUTH
            p.z -= 0.004 * gauss(u, 0.3)
        elif (yi in (6, 11)) and abs(u) < 0.30:
            z = LIP
        row.append(add_v(head, p, z))
        heads.append((len(head[2]) - 1, u, y, yi))
    hrows.append(row)
grid_faces(head, hrows)
cap = add_v(head, Vector((HC.x, YS[-1] + 0.006, HC.z - 0.02)), SKIN)
for i in range(NU):
    head[1].faces.new([hrows[-1][i], hrows[-1][(i + 1) % NU], cap])
HEAD_TOP = YS[-1]

# Expression shape keys as offsets per head vertex (glTF space).
def expr_offsets(kind, pts=None):
    out = {}
    for idx, u, y, yi in (heads if pts is None else pts):
        d = Vector()
        au = abs(u)
        side = 1 if u >= 0 else -1
        if kind == "grin":
            # Too-wide grin: corners pulled up and back far toward the cheeks, lips part over teeth.
            mouth = gauss(y - MOUTH_Y, 0.02) * ss(0.95, 0.15, au)
            corner = gauss(au - 0.5, 0.2) * gauss(y - MOUTH_Y, 0.02)
            d += Vector((side * 0.016, 0.020, -0.012)) * corner
            open_ = ss(0.62, 0.0, au)
            if yi in (6, 7):
                d.y += 0.009 * open_
            if yi == 8:
                d.y += 0.006 * open_
                d.z += 0.003 * open_
            if yi == 9:
                d.y -= 0.004 * open_
                d.z += 0.003 * open_
            if yi in (10, 11):
                d.y -= 0.008 * open_
            d += Vector((side * 0.003, 0.005, 0.002)) * gauss(au - 0.85, 0.25) * gauss(y - 1.668, 0.02)   # cheeks bunch up
            d.y += 0.002 * gauss(au - 0.42, 0.25) * gauss(y - 1.695, 0.008)                               # lower lids squint
            d *= 1.0 if mouth > 0 or True else 0.0
        else:  # strained
            # Brows down and in, a furrow between them, lips pressed thin, corners down, jaw set.
            d += Vector((-side * 0.006, -0.009, 0.004)) * gauss(au - 0.3, 0.2) * gauss(y - 1.728, 0.012)
            d.z -= 0.004 * gauss(u, 0.1) * gauss(y - 1.722, 0.01)
            d.y += 0.004 * gauss(au - 0.42, 0.2) * gauss(y - 1.694, 0.006)                              # squint
            d.y -= 0.007 * gauss(au - 0.45, 0.14) * gauss(y - MOUTH_Y, 0.012)
            d.z -= 0.003 * gauss(u, 0.3) * gauss(y - MOUTH_Y, 0.006)                                   # lips pressed in
            if yi in (9, 10, 11):
                d.y += 0.0012 * ss(0.5, 0.0, au)
            d.x += side * 0.0035 * gauss(au - 1.25, 0.3) * gauss(y - 1.60, 0.02)                       # jaw clench
            d.x += side * 0.002 * gauss(au - 0.2, 0.08) * gauss(y - 1.652, 0.008)                       # nostrils flare
        out[idx] = d
    return out

# Ears: small flattened shells on the sides.
for sx in (1, -1):
    ear = new_part("ear")
    c0 = Vector((sx * 0.083, 1.685, -0.01))
    ring = []
    for k in range(8):
        a = 2 * math.pi * k / 8
        ring.append(add_v(ear, c0 + Vector((sx * 0.012 * (1 + 0.3 * math.cos(a)), 0.027 * math.cos(a), 0.016 * math.sin(a) - 0.004)), SKIN))
    mid = add_v(ear, c0 + Vector((sx * 0.004, 0, -0.002)), SKIN)
    for k in range(8):
        f = [ring[k], ring[(k + 1) % 8], mid]
        ear[1].faces.new(f if sx > 0 else list(reversed(f)))

# Eyes: amber eyeballs in the sockets, black pupil on the front.
EYE_C = 0.034
for sx in (1, -1):
    eye = new_part("eye")
    ec = Vector((sx * EYE_C, 1.704, head_radius(1.704)[1] - 0.0205))
    r = 0.0112
    # Pole points straight ahead: pupil at the pole, amber iris ring, then the white.
    rings = []
    for j, (th, z) in enumerate(((0.36, PUPIL), (0.70, EYE), (1.05, EYE), (1.45, SCLERA), (2.2, SCLERA))):
        ring = []
        for k in range(10):
            ph = 2 * math.pi * k / 10
            p = ec + Vector((math.sin(th) * math.cos(ph) * r, math.sin(th) * math.sin(ph) * r * 0.85, math.cos(th) * r))
            ring.append(add_v(eye, p, z))
        rings.append(ring)
    front = add_v(eye, ec + Vector((0, 0, r)), PUPIL)
    back = add_v(eye, ec + Vector((0, 0, -r)), SCLERA)
    grid_faces(eye, rings)
    for k in range(10):
        eye[1].faces.new([rings[0][k], rings[0][(k + 1) % 10], front])
        eye[1].faces.new([rings[-1][(k + 1) % 10], rings[-1][k], back])

# Lids and brows (Dec 5 refinement, Gemini review: eyes read googly, brows smeared). Upper and lower
# lids are skin shells just outside the eyeball, so the iris sits under a lid line instead of a full
# white ring; a dark lash line on the upper lid edge. Brows are thin raised wedges, not painted bands.
lid_pts = []
brow_pts = []


def _uy(p):
    return math.atan2(p.x - HC.x, p.z - (HC.z - 0.008)), p.y


def lid_shell(part, ec, r, y0, y1, rows, edge_zone, amax=1.75):
    """Rows of a spherical shell around the eye centre ec, between heights y0 and y1 (relative)."""
    out = []
    for i in range(rows):
        t = i / (rows - 1)
        yy = y0 + (y1 - y0) * t
        s = math.sqrt(max(0.0, r * r - yy * yy))
        row = []
        for k in range(9):
            a = -amax + 2 * amax * k / 8
            p = ec + Vector((math.sin(a) * s, yy, math.cos(a) * s))
            v = add_v(part, p, edge_zone if i == 0 else SKIN)
            lid_pts.append((len(part[2]) - 1, *_uy(p), -1))
            row.append(v)
        out.append(row)
    grid_faces(part, out, close=False)


for sx in (1, -1):
    ec = Vector((sx * EYE_C, 1.704, head_radius(1.704)[1] - 0.0205))
    rl = 0.0112 * 1.12
    up = new_part("lid")
    lid_shell(up, ec + Vector((0, 0.0006, 0)), rl, 0.30 * rl, 0.98 * rl, 4, BROW)   # upper lid, lash line on its edge
    lo = new_part("lid")
    lid_shell(lo, ec, rl * 0.98, -0.55 * rl, -0.97 * rl, 3, SKIN, amax=1.6)          # lower lid

for sx in (1, -1):
    br = new_part("brow")
    rows = []
    for k in range(7):
        t = k / 6
        x = sx * (0.012 + 0.046 * t)
        y = 1.724 + 0.0055 * math.sin(math.pi * min(1.0, t * 1.25)) - 0.003 * t          # arched, tail drops
        u = math.asin(max(-1.0, min(1.0, x / head_radius(y)[0])))
        base = head_point(u, y)
        n = Vector((math.sin(u), 0.0, math.cos(u))).normalized()
        w = 0.0042 * (1.15 - 0.55 * t)                                                    # thick head, thin tail
        ring = [base + n * 0.0012 + Vector((0, -w, 0)), base + n * 0.0032, base + n * 0.0012 + Vector((0, w, 0)), base - n * 0.002]
        row = []
        for q in ring:
            row.append(add_v(br, q, BROW))
            brow_pts.append((len(br[2]) - 1, *_uy(q), -1))
        rows.append(row)
    grid_faces(br, rows)

# ------------------------------------------------------------------ hair: dark, wavy, swept back
random.seed(5)
hair = new_part("hair")
# A cap shell over the scalp (above the hairline), lumpy so it reads as hair, not a helmet.
cap_rows = []
for y in [1.70, 1.725, 1.75, 1.775, 1.80, 1.82, 1.836]:
    row = []
    for i in range(18):
        u = -math.pi + 2 * math.pi * i / 18
        front = math.cos(u)
        line = 1.738 + 0.006 * math.sin(u * 7.0) + 0.012 * ss(0.3, 1.0, abs(math.sin(u)))   # wavy hairline
        line -= 0.07 * ss(0.2, -0.8, front)                               # low at the back/nape
        yy = max(y, line) if front > 0.2 else y - 0.09 * ss(0.2, -0.9, front)
        rx, rz = head_radius(min(yy, 1.82))
        lump = 0.012 + 0.006 * math.sin(i * 2.3 + y * 90)
        p = Vector((math.sin(u) * (rx + lump), yy + 0.004, math.cos(u) * (rz + lump) - 0.008))
        row.append(add_v(hair, p, HAIR))
    cap_rows.append(row)
grid_faces(hair, cap_rows, flip=True)
tip = add_v(hair, Vector((0, 1.85, -0.03)), HAIR)
for i in range(18):
    hair[1].faces.new([cap_rows[-1][(i + 1) % 18], cap_rows[-1][i], tip])
# Wavy locks: tapered ribbons with a little thickness, swept back and to the side; a loose fringe.
locks = new_part("locks")


def lock(root, dirv, length, width, waves, curl):
    segs = 5
    pts = []
    side = dirv.cross(Vector((0, 1, 0)))
    if side.length < 0.1:
        side = Vector((1, 0, 0))
    side.normalize()
    p = root.copy()
    d = dirv.normalized()
    for k in range(segs + 1):
        t = k / segs
        wv = side * math.sin(t * math.pi * waves) * 0.012 * t
        pts.append(p + wv)
        d = (d + Vector((0, -0.18, -0.05)) * curl).normalized()
        p = p + d * (length / segs)
    rows = []
    for k, q in enumerate(pts):
        w = width * (1 - (k / segs) ** 1.4) + 0.002
        nrm = side.cross(d).normalized()
        rows.append([add_v(locks, q - side * w, HAIR), add_v(locks, q + nrm * w * 0.45, HAIR),
                     add_v(locks, q + side * w, HAIR), add_v(locks, q - nrm * w * 0.25, HAIR)])
    grid_faces(locks, rows)          # a closed, flattened tube: solid from every side

for i in range(22):
    u = -math.pi * 0.95 + 1.9 * math.pi * i / 21 + random.uniform(-0.1, 0.1)
    up = random.uniform(0.45, 0.85)
    out = Vector((math.sin(u) * (1 - up * 0.5), up, math.cos(u) * (1 - up * 0.5))).normalized()
    if math.cos(u) > 0.55:
        continue
    root = Vector((0, 1.72, -0.01)) + Vector((out.x * 0.085, out.y * 0.10, out.z * 0.10))
    flow = Vector((math.sin(u) * 0.5, -0.35, -0.9))
    lock(root, flow, random.uniform(0.07, 0.11), random.uniform(0.016, 0.022), random.uniform(1.0, 2.0), 0.6)
for i, (x, z) in enumerate(((-0.05, 0.06), (-0.02, 0.075), (0.015, 0.075), (0.045, 0.06))):
    lock(Vector((x, 1.81, z - 0.03)), Vector((0.7, 0.15, 0.6)), 0.065, 0.024, 1.2, 1.6)   # fringe falls and sweeps to his left
for i in range(8):
    u = -0.9 + 1.8 * i / 7
    lock(Vector((math.sin(u) * 0.05, 1.835, math.cos(u) * 0.03 - 0.01)), Vector((math.sin(u) * 0.4, 0.3, -1.0)),
         random.uniform(0.09, 0.12), 0.026, random.uniform(1.0, 1.8), 1.0)                       # waves over the crown

# ------------------------------------------------------------------ join into one skinned mesh
def orient_out(bmx, per_island, centre=None):
    """Outward faces everywhere. Closed islands (hair locks): Blender's recalc. Open shells (head,
    collar, cuffs, eyes...): flip the whole part if most faces point toward its centre."""
    if per_island:
        bmesh.ops.recalc_face_normals(bmx, faces=bmx.faces[:])
        return
    bmx.normal_update()
    c = centre if centre is not None else sum((v.co for v in bmx.verts), Vector()) / max(1, len(bmx.verts))
    score = sum((f.normal.dot(f.calc_center_median() - c)) * f.calc_area() for f in bmx.faces)
    if score < 0:
        bmesh.ops.reverse_faces(bmx, faces=bmx.faces[:])


lid_seen = []
EYE_CENTRES = [Vector((sx * EYE_C, 1.704, head_radius(1.704)[1] - 0.0205)) for sx in (1, 1, -1, -1)]


def part_mesh(part):
    name, bmx, zones, _ = part
    me = bpy.data.meshes.new(name)
    centre = B(HC) if name == "ear" else (B(EYE_CENTRES[len(lid_seen)]) if name == "lid" else None)
    orient_out(bmx, name in ("locks", "brow"), centre)
    if name == "lid":
        lid_seen.append(1)
    for f in bmx.faces:
        f.smooth = True
    bmx.normal_update()
    bmx.to_mesh(me)
    bmx.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob["zones"] = zones
    return ob

objs = [part_mesh(p) for p in parts]
HEAD_PARTS = ("head", "ear", "eye", "hair", "locks", "lid", "brow")
for ob in objs:
    for gname in GROUPS:
        ob.vertex_groups.new(name=gname)
    base = ob.name.split(".")[0]
    if base in HEAD_PARTS:
        hg = ob.vertex_groups["Head"]
        ng = ob.vertex_groups["neck_01"]
        for v in ob.data.vertices:
            y = G(v.co).y
            wn = 1.0 - ss(1.545, 1.60, y)
            if wn < 0.999:
                hg.add([v.index], 1.0 - wn, "REPLACE")
            if wn > 0.001:
                ng.add([v.index], wn, "REPLACE")
    else:
        dt = ob.modifiers.new("dt", "DATA_TRANSFER")
        dt.object = src
        dt.use_vert_data = True
        dt.data_types_verts = {"VGROUP_WEIGHTS"}
        dt.vert_mapping = "POLYINTERP_NEAREST"
        dt.layers_vgroup_select_src = "ALL"
        dt.layers_vgroup_select_dst = "NAME"
        bpy.context.view_layer.objects.active = ob
        for o in bpy.context.selected_objects:
            o.select_set(False)
        ob.select_set(True)
        bpy.ops.object.modifier_apply(modifier="dt")

# Shape keys live on the head; add them before joining so they carry over.
head_ob = [o for o in objs if o.name == "head"][0]
head_ob.shape_key_add(name="Basis")
for kname in ("strained", "grin"):
    kb = head_ob.shape_key_add(name=kname, from_mix=False)
    offs = expr_offsets(kname)
    for idx, d in offs.items():
        kb.data[idx].co = head_ob.data.vertices[idx].co + B(d)

# Lids and brows follow the same expressions (offsets by their face position; keys join by name).
_pts = {"lid": lid_pts, "brow": brow_pts}
_base = {"lid": 0, "brow": 0}
for ob in objs:
    base = ob.name.split(".")[0]
    if base not in _pts:
        continue
    n = len(ob.data.vertices)
    sub = [(i, u, y, yi) for (i0, u, y, yi), i in zip(_pts[base][_base[base]:_base[base] + n], range(n))]
    _base[base] += n
    ob.shape_key_add(name="Basis")
    for kname in ("strained", "grin"):
        kb = ob.shape_key_add(name=kname, from_mix=False)
        for idx, d in expr_offsets(kname, sub).items():
            kb.data[idx].co = ob.data.vertices[idx].co + B(d)

# Zones -> one colour attribute (red = zone / 15, green/blue = zone colour for previews) on every part, then join.
for ob in [body] + objs:
    zones = list(ob["zones"])
    ca = ob.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, z in enumerate(zones):
        r, g, b = ZONE_RGB[z]
        ca.data[i].color = (z / 15.0, g, b, 1.0)     # red = zone code (the exporter drops alpha)
    ob.data.color_attributes.active_color = ca
    ob.data.color_attributes.render_color_index = ob.data.color_attributes.active_color_index

mat = bpy.data.materials.new("M_Cain")
mat.use_nodes = True
nt = mat.node_tree
bsdf = nt.nodes["Principled BSDF"]
vc = nt.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Col"
nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
for ob in [body] + objs:
    ob.data.materials.clear()
    ob.data.materials.append(mat)

for o in bpy.context.selected_objects:
    o.select_set(False)
for ob in objs:
    ob.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = head_ob     # keeps the shape keys
bpy.ops.object.join()
cain = bpy.context.view_layer.objects.active
cain.name = "Cain"
cain.data.name = "Cain"
for m in list(cain.modifiers):
    cain.modifiers.remove(m)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.quads_convert_to_tris()
bpy.ops.object.mode_set(mode="OBJECT")
# Weight cleanup: max 4 influences, normalised (glTF skinning).
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
cain.parent = arm
cain.matrix_parent_inverse.identity()
am = cain.modifiers.new("Armature", "ARMATURE")
am.object = arm
bpy.data.objects.remove(src)
cain.data.calc_loop_triangles()
print("CAIN TRIS", len(cain.data.loop_triangles), "VERTS", len(cain.data.vertices),
      "KEYS", [k.name for k in cain.data.shape_keys.key_blocks])

for o in bpy.context.selected_objects:
    o.select_set(False)
cain.select_set(True)
arm.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False,
    export_skins=True, export_morph=True, export_morph_normal=False, export_vertex_color="ACTIVE",
    export_all_vertex_colors=False, export_yup=True, export_apply=False, export_materials="EXPORT")
print("CAIN EXPORTED", OUT)
