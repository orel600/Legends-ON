"""ARI (2.12.2026, MAX: W16 / W18 / W25 steps 1-2): recolour a low-poly creature's texture and kitbash new pieces
fused into its mesh. No credits, local only. Reads the creature FBX (a copy / tools-lab output), writes
out/<tag>/<tag>.fbx (texture embedded), the recoloured texture, renders (before / after) and a result dict.
args: fbx, out, tag, name (new object name), recolor (preset or ""), build (preset)"""
import bpy
import traceback

G = {"bpy": bpy, "args": args, "__name__": "kitbash"}
BODY = r'''
import os, math, colorsys
import numpy as np
import bmesh
from mathutils import Vector, Matrix
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
exec(open("C:/Orel claude/roblox-game/art/char/warrior/anims/anim_tools.py", encoding="utf-8").read())
OUT = args["out"] + "/" + args["tag"]; os.makedirs(OUT, exist_ok=True)
reset(); bpy.ops.import_scene.fbx(filepath=args["fbx"])
ob = mesh_objects()[0]; me = ob.data
tris0 = tri_count([ob])
img = [i for i in bpy.data.images if i.size[0] > 0 and i.name != "Viewer Node"][0]
W, H = img.size
px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)

sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"; sc.display.shading.background_type = "VIEWPORT"
sc.display.shading.background_color = (0.55, 0.57, 0.62); sc.render.resolution_x = sc.render.resolution_y = 360
camd = bpy.data.cameras.new("C"); camd.lens = 50; cam = bpy.data.objects.new("C", camd); sc.collection.objects.link(cam); sc.camera = cam
VIEWS = (("f34", Vector((-0.6, -1, 0.45))), ("side", Vector((-1, 0, 0.12))), ("back", Vector((0.55, 1, 0.5))))
def shoot(kind):
    lo, hi = world_bbox(mesh_objects()); tgt = (lo + hi) / 2; d = max((hi - lo).length, 0.5) * 1.55; out = []
    for tag, v in VIEWS:
        cam.location = tgt + v.normalized() * d; cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = OUT + "/%s_%s_%s.png" % (args["tag"], kind, tag); bpy.ops.render.render(write_still=True)
        out.append(sc.render.filepath)
    return out
before = shoot("before")

# ------------------------------------------------------------------ step 1: recolour (HSV per texel, linear pixels)
def hsv_img(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = np.max(a[..., :3], -1); mn = np.min(a[..., :3], -1); d = mx - mn + 1e-9
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    s = np.where(mx > 1e-6, d / (mx + 1e-9), 0); return h, s, mx
def rgb_img(h, s, v):
    i = np.floor(h * 6).astype(int) % 6; f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    r = np.choose(i, [v, q, p, p, t, v]); g = np.choose(i, [t, v, v, q, p, p]); b = np.choose(i, [p, p, t, v, v, q])
    return np.stack([r, g, b], -1)
PRESETS = {
    # W18 champion: iron body, blood-red dark patches, bone belly, burning red eyes
    "iron_blood": dict(body=(0.60, 0.12, 0.62), dark=(0.99, 0.75, 0.55), light=(0.10, 0.10, 1.00), hot=(0.01, 0.95, 1.15)),
    # W25 brood mother: pale sickly green body, bruised purple patches, pale yellow belly, yellow eyes
    # W21 mender (W2 serpent): soft healing teal body, deep green patches, white belly, bright green eyes
    "mender": dict(body=(0.13, 0.28, 1.45), dark=(0.33, 0.60, 0.80), light=(0.30, 0.30, 1.15), hot=(0.33, 0.90, 1.20)),   # cream-gold healer, green trim
    # W24 bulwark (W6 armored): stone-grey body, bronze patches, pale stone belly, amber eyes
    "bulwark": dict(body=(0.07, 0.55, 1.05), dark=(0.02, 0.65, 0.65), light=(0.08, 0.50, 1.10), hot=(0.10, 0.95, 1.10)),   # bronze plates, rust
    # W27 Ashblade (W10 stone brute): ash-black stone, the rust seams turned to glowing embers
    "ashblade": dict(body=(0.05, 0.12, 0.45), dark=(0.0, 0.20, 0.30), light=(0.05, 0.10, 0.75), hot=(0.08, 1.0, 1.40),
                     sat=(0.06, 0.95, 1.60), sat_hue=(0.0, 0.12)),
    # W28 Cinder Seer (W7 root): charred bark, the moss turned to lava glow
    "seer": dict(body=(0.05, 0.25, 0.50), dark=(0.0, 0.30, 0.35), light=(0.07, 0.30, 0.90), hot=(0.10, 1.0, 1.40),
                 sat=(0.05, 0.95, 1.50), sat_hue=(0.15, 0.45)),        # only the green moss turns to lava
    # W19 stage-2 boss (W10 stone brute): dark red basalt, the rust seams turned red-hot magma
    "magma": dict(body=(0.01, 0.45, 0.55), dark=(0.0, 0.30, 0.25), light=(0.04, 0.25, 0.80), hot=(0.03, 1.0, 1.40),
                  sat=(0.02, 1.0, 1.70), sat_hue=(0.0, 0.12)),
    # stage-2 regulars, recolour only (MAX 2.12): each its own read on its stage-1 cousin's mesh
    "ember": dict(body=(0.06, 0.90, 1.30), dark=(0.0, 0.55, 0.40), light=(0.12, 0.55, 1.40), hot=(0.13, 0.90, 1.50)),      # W11 on W1
    "iron": dict(body=(0.60, 0.18, 0.75), dark=(0.62, 0.30, 0.40), light=(0.58, 0.08, 1.00), hot=(0.0, 0.90, 1.20)),        # W12 on W2
    "dusk": dict(body=(0.78, 0.40, 0.85), dark=(0.80, 0.50, 0.45), light=(0.13, 0.55, 1.10), hot=(0.13, 0.90, 1.30)),       # W13 on W3
    "storm": dict(body=(0.60, 0.65, 1.90), dark=(0.66, 0.70, 1.60), light=(0.52, 0.30, 1.60), hot=(0.50, 0.90, 1.60)),      # W14 on W4
    "juggernaut": dict(body=(0.98, 0.50, 0.70), dark=(0.98, 0.55, 0.40), light=(0.0, 0.40, 0.95), hot=(0.13, 0.90, 1.30)),   # oxblood plates  # W15 on W6
    "crusher": dict(body=(0.08, 0.06, 0.80), dark=(0.05, 0.20, 0.40), light=(0.08, 0.10, 1.05), hot=(0.08, 0.90, 1.20),
                    sat=(0.04, 0.60, 0.75), sat_hue=(0.15, 0.45)),                                                       # W17 on W7
    "sickly": dict(body=(0.24, 0.26, 1.40), dark=(0.80, 0.35, 0.80), light=(0.16, 0.18, 1.10), hot=(0.15, 0.95, 1.15)),
}
recol = args.get("recolor") or ""
if recol:
    P = PRESETS[recol]; h, s, v = hsv_img(px)
    hot = (s > 0.6) & (v > 0.35) & ((h < 0.11) | (h > 0.95))          # orange / red eyes and mouth
    light = (s < 0.28) & (v > 0.38) & ~hot                             # cream belly
    dark = (v < 0.12) & ~hot & ~light                                  # dark spots
    hmin, hmax = P.get("sat_hue", (0.0, 1.0))
    sat = (s > 0.35) & (h >= hmin) & (h <= hmax) & ~hot & ~dark & ~light if "sat" in P else np.zeros_like(hot)
    body = ~(hot | light | dark | sat)
    nh, ns, nv = h.copy(), s.copy(), v.copy()
    groups = [(body, P["body"]), (dark, P["dark"]), (light, P["light"]), (hot, P["hot"])] + ([(sat, P["sat"])] if "sat" in P else [])
    for mask, (th, ts, tv) in groups:
        nh[mask] = th; ns[mask] = np.clip(s[mask] * 0.0 + ts, 0, 1); nv[mask] = np.clip(v[mask] * tv, 0, 1)
    rgb = rgb_img(nh, ns, nv); px[..., :3] = rgb
    img.pixels = px.ravel().tolist(); img.update()
    img.filepath_raw = OUT + "/%s_color.png" % args["tag"]; img.file_format = "PNG"; img.save(); img.pack()

def texel_uv(target):
    """UV of the texel closest to a target linear colour (new pieces sample one flat texel, no layout change)"""
    d = np.sum((px[..., :3] - np.array(target)) ** 2, -1); r, c = np.unravel_index(np.argmin(d), d.shape)
    return ((c + 0.5) / W, (r + 0.5) / H), [round(float(x), 3) for x in px[r, c, :3]]

# ------------------------------------------------------------------ step 2: kitbash helpers (object space, Z up, front -Y)
bm_new = []          # list of (verts, faces, uv)
MW = ob.matrix_world.copy(); MWI = MW.inverted()
def surface_z(x, y, z0=5.0):
    """world-space top surface (the FBX object carries a rotation, so the ray goes through local space)"""
    o_ = MWI @ Vector((x, y, z0)); d_ = (MWI.to_3x3() @ Vector((0, 0, -1))).normalized()
    hit, loc, nrm, idx = ob.ray_cast(o_, d_)
    return (MW @ loc).z if hit else None
def shell_patch(xs, ys, gap, thick, uv, rise=None):
    """a plate conformed over the top surface: grid xs x ys, outer at surface + gap, inner thick below it"""
    rows = []
    for y in ys:
        row = []
        for x in xs:
            z = surface_z(x, y); z = (z if z is not None else 0) + gap + (rise(x, y) if rise else 0)
            row.append(Vector((x, y, z)))
        rows.append(row)
    nx, ny = len(xs), len(ys); V = [p for r in rows for p in r] + [p - Vector((0, 0, thick)) for r in rows for p in r]
    F = []; off = nx * ny
    for j in range(ny - 1):
        for i in range(nx - 1):
            a, b, c, d = j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i
            F.append((a, b, c, d)); F.append((off + a, off + d, off + c, off + b))
    edge = [j * nx for j in range(ny)] + [(ny - 1) * nx + i for i in range(nx)] + \
           [j * nx + nx - 1 for j in range(ny - 1, -1, -1)] + [i for i in range(nx - 1, -1, -1)]
    loop = []
    for k in edge:
        if not loop or loop[-1] != k:
            loop.append(k)
    for k in range(len(loop) - 1):
        a, b = loop[k], loop[k + 1]; F.append((a, off + a, off + b, b))
    bm_new.append((V, F, uv))
def cone(base, tip, r, n, uv, bend=None):
    """a horn / spike: n-sided cone, optionally bent through a mid point"""
    pts = [base, (base + tip) / 2 + (bend or Vector()), tip]; V, F = [], []
    ax = (tip - base).normalized(); u = ax.orthogonal().normalized(); w = ax.cross(u)
    for k, (p, rr) in enumerate(((pts[0], r), (pts[1], r * 0.55))):
        for i in range(n):
            a = 2 * math.pi * i / n; V.append(p + (u * math.cos(a) + w * math.sin(a)) * rr)
    V.append(pts[2]); V.append(base - ax * 0.01); top = len(V) - 2; bot = len(V) - 1
    for i in range(n):
        j = (i + 1) % n
        F.append((i, j, n + j, n + i)); F.append((n + i, n + j, top)); F.append((j, i, bot))
    bm_new.append((V, F, uv))
def blob(c, rad, rings, segs, uv, squash=(1, 1, 1)):
    V, F = [], []
    for i in range(1, rings):
        th = math.pi * i / rings
        for j in range(segs):
            ph = 2 * math.pi * j / segs
            V.append(c + Vector((math.sin(th) * math.cos(ph) * rad * squash[0], math.sin(th) * math.sin(ph) * rad * squash[1], math.cos(th) * rad * squash[2])))
    V.append(c + Vector((0, 0, rad * squash[2]))); V.append(c - Vector((0, 0, rad * squash[2]))); N, S = len(V) - 2, len(V) - 1
    for i in range(rings - 2):
        for j in range(segs):
            k = (j + 1) % segs; F.append((i * segs + j, (i + 1) * segs + j, (i + 1) * segs + k, i * segs + k))
    for j in range(segs):
        k = (j + 1) % segs; F.append((N, j, k)); F.append((S, (rings - 2) * segs + k, (rings - 2) * segs + j))
    bm_new.append((V, F, uv))
def ring(c, R, r, n, m, uv, tilt=(0, 0, 0)):
    Rm = Matrix.Rotation(math.radians(tilt[0]), 3, "X") @ Matrix.Rotation(math.radians(tilt[1]), 3, "Y") @ Matrix.Rotation(math.radians(tilt[2]), 3, "Z")
    V, F = [], []
    for i in range(n):
        a = 2 * math.pi * i / n; cen = Vector((math.cos(a) * R, math.sin(a) * R, 0)); out = cen.normalized()
        for j in range(m):
            b = 2 * math.pi * j / m; V.append(c + Rm @ (cen + out * math.cos(b) * r + Vector((0, 0, math.sin(b) * r))))
    for i in range(n):
        for j in range(m):
            a, b2 = i * m + j, i * m + (j + 1) % m; c2, d = ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j
            F.append((a, b2, c2, d))
    bm_new.append((V, F, uv))

def blade(p0, p1, width, thick, uv, side=Vector((1, 0, 0))):
    """a flat tapered blade from p0 (hilt) to p1 (tip): 2 x 4-vertex sections + tip, closed"""
    ax = (p1 - p0).normalized(); w = (side - ax * side.dot(ax)).normalized(); t = ax.cross(w)
    secs = []
    for f, sw in ((0.0, 1.0), (0.78, 0.9)):
        c = p0 + (p1 - p0) * f
        secs.append([c + w * width * sw / 2, c + t * thick / 2, c - w * width * sw / 2, c - t * thick / 2])
    V = secs[0] + secs[1] + [p1]; F = []
    for i in range(4):
        j = (i + 1) % 4; F.append((i, j, 4 + j, 4 + i)); F.append((4 + i, 4 + j, 8))
    F.append((3, 2, 1, 0))
    bm_new.append((V, F, uv))
def mesh_top(region):
    """the highest vertex (world) among the vertices that pass region(v) - e.g. the head top at the front"""
    best = None
    for v in me.vertices:
        p = MW @ v.co
        if region(p) and (best is None or p.z > best.z):
            best = p
    return best
lo, hi = world_bbox([ob]); size = hi - lo
uvs = {}; c1 = c2 = c3 = None              # build "none" = recolour only
build = args["build"]
if build == "champion":                               # W18: helm + horns + back armour + ridge spikes
    uvs["iron"], c1 = texel_uv((0.08, 0.085, 0.10)); uvs["red"], c2 = texel_uv((0.30, 0.02, 0.02)); uvs["bone"], c3 = texel_uv((0.75, 0.72, 0.62))
    hx = size.x * 0.22
    shell_patch([lo.x * 0.55 + t * hx * 0.0 for t in (0,)] and [-hx, -hx * 0.33, hx * 0.33, hx], [lo.y + size.y * f for f in (0.10, 0.22, 0.34)], 0.018, 0.02, uvs["iron"])   # brow helm
    for sgn in (-1, 1):                                # two big horns sweeping up, out and back
        bx, by = sgn * size.x * 0.20, lo.y + size.y * 0.24; bz = (surface_z(bx, by) or hi.z) + 0.01
        cone(Vector((bx, by, bz)), Vector((sgn * size.x * 0.42, by + size.y * 0.10, bz + size.z * 0.75)), size.x * 0.045, 8,
             uvs["bone"], bend=Vector((sgn * size.x * 0.06, -size.y * 0.04, size.z * 0.12)))
    for k, (y0, y1) in enumerate(((0.40, 0.55), (0.53, 0.68), (0.66, 0.82))):   # three overlapping back plates
        xs = [size.x * f for f in (-0.28, -0.14, 0.0, 0.14, 0.28)]; ys = [lo.y + size.y * f for f in (y0, (y0 + y1) / 2, y1)]
        shell_patch(xs, ys, 0.02 + 0.006 * k, 0.02, uvs["iron"] if k != 1 else uvs["red"],
                    rise=lambda x, y: 0.03 * (1 - (x / (size.x * 0.3)) ** 2))
    for k, f in enumerate((0.45, 0.58, 0.71, 0.84)):     # ridge spikes along the spine
        y = lo.y + size.y * f; z = (surface_z(0, y) or hi.z) + 0.05
        cone(Vector((0, y, z - 0.01)), Vector((0, y + size.y * 0.04, z + size.z * (0.28 - 0.04 * k))), size.x * 0.03, 6, uvs["red"])
elif build == "ashblade":                            # W27: two great blades crossed on the back + a black spiked crown
    uvs["ember"], c1 = texel_uv((1.0, 0.45, 0.08)); uvs["ash"], c2 = texel_uv((0.03, 0.03, 0.03)); uvs["steel"], c3 = texel_uv((0.55, 0.55, 0.58))
    head = mesh_top(lambda p: p.y < lo.y + size.y * 0.40) or Vector((0, lo.y + size.y * 0.2, hi.z))
    back = mesh_top(lambda p: p.y > lo.y + size.y * 0.55) or Vector((0, hi.y - size.y * 0.3, hi.z))
    for sgn in (-1, 1):                               # crossed blades: hilts low on the back, tips up and out over the shoulders
        hilt = Vector((-sgn * size.x * 0.10, back.y + size.y * 0.02, back.z - size.z * 0.18))
        tip = Vector((sgn * size.x * 0.42, back.y + size.y * 0.10, hi.z + size.z * 0.10))
        blade(hilt, tip, size.x * 0.16, size.x * 0.025, uvs["steel"], side=Vector((0, 1, 0)))
        blade(hilt - (tip - hilt).normalized() * size.z * 0.10, hilt, size.x * 0.035, size.x * 0.035, uvs["ember"])   # grip
    for k in range(6):                                # black crown: a ring of spikes on the head, the front one tallest
        a = 2 * math.pi * k / 6 - math.pi / 2; r = size.x * 0.10
        base = head + Vector((math.cos(a) * r, math.sin(a) * r * 0.8, -size.z * 0.01))
        cone(base, base + Vector((math.cos(a) * r * 0.25, math.sin(a) * r * 0.2, size.z * (0.16 if k == 0 else 0.11))), size.x * 0.025, 5, uvs["ash"])
    ring(head + Vector((0, 0, size.z * 0.005)), size.x * 0.10, size.x * 0.012, 12, 4, uvs["ember"])
elif build == "warlord":                            # W19: great shoulder horns + a burning crown of flame spikes
    uvs["horn"], c1 = texel_uv((0.05, 0.03, 0.03)); uvs["flame"], c2 = texel_uv((1.0, 0.25, 0.05)); c3 = None
    head = mesh_top(lambda p: p.y < lo.y + size.y * 0.40) or Vector((0, lo.y + size.y * 0.2, hi.z))
    for sgn in (-1, 1):
        sh = mesh_top(lambda p, s_=sgn: s_ * p.x > size.x * 0.22 and s_ * p.x < size.x * 0.42) or Vector((sgn * size.x * 0.3, 0, hi.z))
        base = sh - Vector((0, 0, size.z * 0.02))
        cone(base, base + Vector((sgn * size.x * 0.20, size.y * 0.12, size.z * 0.38)), size.x * 0.06, 8, uvs["horn"],
             bend=Vector((sgn * size.x * 0.10, -size.y * 0.06, size.z * 0.02)))
    for k in range(5):                               # flame crown: the front spike tallest
        a = 2 * math.pi * k / 5 - math.pi / 2; r = size.x * 0.09
        b0 = head + Vector((math.cos(a) * r, math.sin(a) * r * 0.8, -size.z * 0.01))
        cone(b0, b0 + Vector((0, 0, size.z * (0.17 if k == 0 else 0.12))), size.x * 0.028, 5, uvs["flame"])
    ring(head + Vector((0, 0, size.z * 0.005)), size.x * 0.09, size.x * 0.014, 12, 4, uvs["horn"])
elif build == "seer":                                # W28: a burning orb above the head, a halo ring and three ember shards
    uvs["lava"], c1 = texel_uv((1.0, 0.55, 0.10)); uvs["char"], c2 = texel_uv((0.03, 0.025, 0.02)); c3 = None
    head = mesh_top(lambda p: abs(p.x) < size.x * 0.25) or Vector((0, 0, hi.z))
    orb_c = Vector((0, head.y, hi.z + size.z * 0.07)); orb_r = size.z * 0.07
    blob(orb_c, orb_r, 6, 10, uvs["lava"])
    ring(orb_c, orb_r * 1.7, orb_r * 0.12, 14, 4, uvs["char"], tilt=(75, 0, 0))
    for k in range(3):
        a = 2 * math.pi * k / 3; p = orb_c + Vector((math.cos(a) * orb_r * 2.4, math.sin(a) * orb_r * 2.4, -orb_r * 0.6))
        cone(p, p + Vector((0, 0, orb_r * 1.4)), orb_r * 0.35, 5, uvs["lava"])
elif build == "brood":                               # W25: swollen egg-sac abdomen on the back + egg clusters
    uvs["sac"], c1 = texel_uv((0.35, 0.55, 0.22)); uvs["egg"], c2 = texel_uv((0.85, 0.82, 0.55)); uvs["vein"], c3 = texel_uv((0.20, 0.08, 0.22))
    cy = lo.y + size.y * 0.68; cz = (surface_z(0, cy) or hi.z)
    blob(Vector((0, cy, cz + size.z * 0.02)), size.x * 0.25, 6, 12, uvs["vein"], squash=(1.0, 1.15, 0.70))   # dark sac
    import random; random.seed(25)
    for k in range(7):
        a = 2 * math.pi * k / 7 + 0.3; rr = size.x * 0.21                       # eggs bulging OUT of the sac
        p = Vector((math.cos(a) * rr, cy + math.sin(a) * rr * 1.15, cz + size.z * (0.16 + 0.10 * random.random())))
        blob(p, size.x * (0.085 + 0.02 * random.random()), 4, 7, uvs["egg"])
    for dx, dy in ((0, 0), (0.07, 0.06), (-0.07, -0.05)):
        blob(Vector((size.x * dx, cy + size.y * dy, cz + size.z * 0.36)), size.x * 0.08, 4, 7, uvs["egg"])
elif build == "warden":                              # W16: two shield rings orbiting the core + three small pylons
    uvs["gold"], c1 = texel_uv((0.85, 0.60, 0.12)); uvs["stone"], c2 = texel_uv((0.10, 0.09, 0.08)); c3 = None
    # rings kept INSIDE the core's own width: ModelSwap fits the whole model into BodySize, so a wider model would
    # shrink the warden's body (first try: rings at 0.62 width shrank it 26%; pylons dropped as loose bits)
    cen = (lo + hi) / 2; R = size.x * 0.44
    ring(cen, R, R * 0.07, 16, 4, uvs["gold"], tilt=(70, 0, 20)); ring(cen, R * 0.9, R * 0.06, 16, 4, uvs["gold"], tilt=(-60, 15, -30))

# fuse the new pieces into the creature mesh (one object, one material, UVs = the sampled texels)
bm = bmesh.new(); bm.from_mesh(me); uvl = bm.loops.layers.uv.active
for V, F, uv in bm_new:
    vs = [bm.verts.new(MWI @ v) for v in V]; bm.verts.ensure_lookup_table()      # world -> mesh space
    for f in F:
        try:
            face = bm.faces.new([vs[i] for i in f])
        except ValueError:
            continue
        for l in face.loops:
            l[uvl].uv = uv
bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces][len(me.polygons):])
bm.to_mesh(me); bm.free(); me.update()
for p in me.polygons:
    p.use_smooth = False
ob.name = args["name"]; me.name = args["name"]
tris1 = tri_count([ob])
after = shoot("after")
sheet(before + after, OUT + "/%s_compare.png" % args["tag"], 3)
lo2, hi2 = world_bbox([ob])
path = OUT + "/%s.fbx" % args["tag"]
bpy.ops.export_scene.fbx(filepath=path, use_selection=False, object_types={"MESH"}, apply_scale_options="FBX_SCALE_NONE",
                         mesh_smooth_type="FACE", add_leaf_bones=False, path_mode="COPY", embed_textures=True)
RESULT = {"tris_before": tris0, "tris_after": tris1, "size_before": [round(v, 3) for v in size],
          "size_after": [round(v, 3) for v in (hi2 - lo2)], "fbx": path, "sampled": [c1, c2, c3], "compare": OUT + "/%s_compare.png" % args["tag"]}
'''
try:
    exec(BODY, G); __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-3000:]}
