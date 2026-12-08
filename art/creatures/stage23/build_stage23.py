"""Stage 2-3 arena creatures W11-W28 + W5Half (Nir 5.12 ask; thread "Build arena stage 2-3 monster models", 8.12.2026).

Each slot is its stage-1 cousin's approved Tripo mesh (assets/creatures/*.fbx), made into its own creature:
  1. decimate to the slot's phone budget (collapse keeps the UVs),
  2. recolour the cousin's texture per texel in HSV (body / dark patches / cream belly / hot eyes / saturated accents),
  3. kitbash new pieces (horns, plates, shields, barrels, sacs...) that change the SILHOUETTE, so each slot reads
     at a glance on a phone and its role shows (the shield spitter has a shield, the mortar a barrel),
  4. re-lay the texture: the cousin's atlas keeps the left 80 %, each new piece gets its own cell in the right strip,
  5. bake ambient occlusion over the whole joined mesh (Cycles) and multiply it into the colour (the W10 benchmark's
     "color_ao" look), so plates and horns sit IN the body instead of floating flat,
  6. export a path-clean FBX (texture embedded, same axis settings as process_tripo.py), the colour PNG and proofs.

Runs headless in the cloud or on the PC, no credits:  python build_stage23.py <repo> <out> [slot ...]
(needs the `bpy` module: pip install bpy). Front = Blender -Y, Z up, metres; Studio import as the stage-1 FBXs.
"""
import json
import math
import os
import random
import sys

import bpy  # noqa: I001 (bpy must load before bmesh / mathutils)
import bmesh
import numpy as np
from mathutils import Matrix, Vector

REPO, OUT = sys.argv[1], sys.argv[2]
ONLY = set(sys.argv[3:])
SRC = os.path.join(REPO, "assets", "creatures")
TEX = 1024                       # output atlas size
SPLIT = 0.80                     # the cousin's atlas keeps u in [0, SPLIT]
COLS, ROWS = 4, 8                # piece cells in the right strip

# ----------------------------------------------------------------------------------------------- scene helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mesh_objects():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def world_bbox(obs):
    pts = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi


def tri_count(obs):
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs)


def select_only(obs, active=None):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or obs[0]


# ----------------------------------------------------------------------------------------------- recolour (HSV)
def hsv_img(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = np.max(a[..., :3], -1); mn = np.min(a[..., :3], -1); d = mx - mn + 1e-9
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    s = np.where(mx > 1e-6, d / (mx + 1e-9), 0)
    return h, s, mx


def rgb_img(h, s, v):
    i = np.floor(h * 6).astype(int) % 6; f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    r = np.choose(i, [v, q, p, p, t, v]); g = np.choose(i, [t, v, v, q, p, p]); b = np.choose(i, [p, p, t, v, v, q])
    return np.stack([r, g, b], -1)


def recolour(px, P):
    """P: body / dark / light / hot (+ sat with sat_hue) = (hue, saturation, value multiplier). Keeps the texel's
    own brightness variation (value is multiplied), so the Tripo paint detail survives the new palette."""
    if not P:
        return px
    h, s, v = hsv_img(px)
    hot = (s > 0.6) & (v > 0.35) & ((h < 0.11) | (h > 0.95))
    light = (s < 0.28) & (v > 0.38) & ~hot
    dark = (v < 0.12) & ~hot & ~light
    hmin, hmax = P.get("sat_hue", (0.0, 1.0))
    sat = (s > 0.35) & (h >= hmin) & (h <= hmax) & ~hot & ~dark & ~light if "sat" in P else np.zeros_like(hot)
    body = ~(hot | light | dark | sat)
    nh, ns, nv = h.copy(), s.copy(), v.copy()
    groups = [(body, P["body"]), (dark, P["dark"]), (light, P["light"]), (hot, P["hot"])]
    if "sat" in P:
        groups.append((sat, P["sat"]))
    for mask, (th, ts, tv) in groups:
        nh[mask] = th; ns[mask] = ts; nv[mask] = np.clip(v[mask] * tv, 0, 1)
    out = px.copy(); out[..., :3] = rgb_img(nh, ns, nv)
    return out


# hue, saturation, value-multiplier per texel group (sRGB-encoded pixel values, as Blender stores 8-bit PNGs)
PRESETS = {
    "ember": dict(body=(0.04, 0.88, 1.25), dark=(0.0, 0.70, 0.35), light=(0.11, 0.60, 1.35), hot=(0.13, 0.90, 1.50)),
    "iron": dict(body=(0.60, 0.28, 0.80), dark=(0.62, 0.30, 0.42), light=(0.58, 0.08, 1.00), hot=(0.0, 0.90, 1.25)),
    "dusk": dict(body=(0.78, 0.42, 0.85), dark=(0.80, 0.50, 0.45), light=(0.13, 0.55, 1.10), hot=(0.13, 0.90, 1.30)),
    "storm": dict(body=(0.60, 0.62, 1.70), dark=(0.66, 0.70, 1.40), light=(0.52, 0.30, 1.60), hot=(0.50, 0.90, 1.60)),
    "juggernaut": dict(body=(0.98, 0.52, 0.70), dark=(0.98, 0.55, 0.40), light=(0.0, 0.35, 0.95), hot=(0.13, 0.90, 1.30)),
    "warden": dict(body=(0.10, 0.22, 2.2), dark=(0.09, 0.30, 2.6), light=(0.12, 0.12, 1.30), hot=(0.12, 0.95, 1.40)),
    "crusher": dict(body=(0.08, 0.07, 0.80), dark=(0.05, 0.20, 0.40), light=(0.08, 0.10, 1.05), hot=(0.08, 0.90, 1.20),
                    sat=(0.04, 0.60, 0.75), sat_hue=(0.15, 0.45)),
    "iron_blood": dict(body=(0.60, 0.12, 0.62), dark=(0.99, 0.75, 0.55), light=(0.10, 0.10, 1.00), hot=(0.01, 0.95, 1.15)),
    "magma": dict(body=(0.01, 0.45, 0.55), dark=(0.0, 0.30, 0.25), light=(0.04, 0.25, 0.80), hot=(0.03, 1.0, 1.40),
                  sat=(0.02, 1.0, 1.70), sat_hue=(0.0, 0.12)),
    "bomb": dict(body=(0.02, 0.35, 0.45), dark=(0.0, 0.20, 0.25), light=(0.08, 0.80, 1.40), hot=(0.12, 1.0, 1.60)),
    "mender": dict(body=(0.13, 0.28, 1.45), dark=(0.33, 0.60, 0.80), light=(0.30, 0.30, 1.15), hot=(0.33, 0.90, 1.20)),
    "shade": dict(body=(0.76, 0.45, 0.42), dark=(0.75, 0.60, 0.20), light=(0.80, 0.35, 0.80), hot=(0.83, 0.85, 1.50)),
    "siege": dict(body=(0.12, 0.35, 0.95), dark=(0.45, 0.45, 0.45), light=(0.12, 0.20, 1.15), hot=(0.08, 0.95, 1.40)),
    "bulwark": dict(body=(0.07, 0.55, 1.05), dark=(0.02, 0.65, 0.65), light=(0.08, 0.50, 1.10), hot=(0.10, 0.95, 1.10)),
    "sickly": dict(body=(0.24, 0.26, 1.40), dark=(0.80, 0.35, 0.80), light=(0.16, 0.18, 1.10), hot=(0.15, 0.95, 1.15)),
    "brood": dict(body=(0.28, 0.45, 1.10), dark=(0.82, 0.40, 0.55), light=(0.18, 0.25, 1.15), hot=(0.15, 0.95, 1.30)),
    "ashblade": dict(body=(0.05, 0.12, 0.45), dark=(0.0, 0.20, 0.30), light=(0.05, 0.10, 0.75), hot=(0.08, 1.0, 1.40),
                     sat=(0.06, 0.95, 1.60), sat_hue=(0.0, 0.12)),
    "seer": dict(body=(0.05, 0.25, 0.50), dark=(0.0, 0.30, 0.35), light=(0.07, 0.30, 0.90), hot=(0.10, 1.0, 1.40),
                 sat=(0.05, 0.95, 1.50), sat_hue=(0.15, 0.45)),
    "half": dict(body=(0.55, 0.30, 1.15), dark=(0.60, 0.45, 0.50), light=(0.55, 0.12, 1.15), hot=(0.50, 0.90, 1.40)),
}

# piece colours (sRGB 0-1); "glow" colours are painted bright with a hot centre
COL = {
    "flame": (1.0, 0.42, 0.06), "flamehot": (1.0, 0.80, 0.25), "char": (0.10, 0.07, 0.06), "iron": (0.36, 0.38, 0.42),
    "ironDark": (0.18, 0.19, 0.22), "steel": (0.62, 0.64, 0.68), "bone": (0.86, 0.80, 0.66), "horn": (0.16, 0.12, 0.10),
    "red": (0.62, 0.06, 0.05), "gold": (0.90, 0.68, 0.20), "storm": (0.35, 0.85, 1.0), "stormDark": (0.10, 0.22, 0.42),
    "violet": (0.62, 0.30, 1.0), "voidDark": (0.10, 0.06, 0.16), "green": (0.40, 0.95, 0.45), "cream": (0.92, 0.86, 0.68),
    "stone": (0.42, 0.40, 0.38), "stoneDark": (0.25, 0.24, 0.23), "egg": (0.88, 0.86, 0.62), "sac": (0.32, 0.12, 0.30),
    "bronze": (0.66, 0.42, 0.18), "rust": (0.45, 0.20, 0.10), "teal": (0.20, 0.75, 0.70), "lava": (1.0, 0.55, 0.10),
    "oxblood": (0.40, 0.08, 0.08), "ash": (0.08, 0.08, 0.09), "pale": (0.80, 0.86, 0.95), "moss": (0.36, 0.48, 0.22),
}
GLOW = {"flame", "flamehot", "storm", "violet", "green", "lava", "gold"}


# ----------------------------------------------------------------------------------------------- piece builders
class Pieces:
    """Collects new pieces in WORLD space (Z up, front -Y). Each piece becomes its own object with its own UV cell."""

    def __init__(self, ob):
        self.ob = ob; self.MW = ob.matrix_world.copy(); self.MWI = self.MW.inverted()
        self.list = []           # (name, bmesh, colour key)
        self.lo, self.hi = world_bbox([ob]); self.size = self.hi - self.lo

    # --- surface queries
    def ray(self, origin, direction):
        o_ = self.MWI @ origin; d_ = (self.MWI.to_3x3() @ direction).normalized()
        hit, loc, nrm, idx = self.ob.ray_cast(o_, d_)
        return (self.MW @ loc) if hit else None

    def top(self, x, y):
        p = self.ray(Vector((x, y, self.hi.z + 1)), Vector((0, 0, -1)))
        return p.z if p else None

    def front(self, x, z):
        p = self.ray(Vector((x, self.lo.y - 1, z)), Vector((0, 1, 0)))
        return p.y if p else None

    def side(self, sgn, y, z):
        p = self.ray(Vector((sgn * (self.hi.x + 1), y, z)), Vector((-sgn, 0, 0)))
        return p.x if p else None

    def highest(self, region):
        best = None
        for v in self.ob.data.vertices:
            p = self.MW @ v.co
            if region(p) and (best is None or p.z > best.z):
                best = p
        return best

    def extreme(self, region, key):
        best = None
        for v in self.ob.data.vertices:
            p = self.MW @ v.co
            if region(p) and (best is None or key(p) > key(best)):
                best = p
        return best

    def rel(self, fx, fy, fz):
        """a point in the bbox by fractions (0..1 from lo to hi)"""
        return Vector((self.lo.x + self.size.x * fx, self.lo.y + self.size.y * fy, self.lo.z + self.size.z * fz))

    def _add(self, bm, key, name):
        self.list.append((name or key, bm, key))

    # --- primitives (all low poly, flat shaded)
    def horn(self, base, tip, r, key, sides=6, bend=None, segs=3, name=None):
        """a tapering, optionally curved horn / spike / claw"""
        bm = bmesh.new(); bend = bend or Vector()
        pts = []
        for k in range(segs + 1):
            t = k / segs
            pts.append(base.lerp(tip, t) + bend * (4 * t * (1 - t)))
        rings = []
        for k, p in enumerate(pts[:-1]):
            ax = (pts[k + 1] - p).normalized()
            u = ax.orthogonal().normalized(); w = ax.cross(u)
            rr = r * (1 - k / segs) ** 0.9
            rings.append([bm.verts.new(p + (u * math.cos(2 * math.pi * i / sides) + w * math.sin(2 * math.pi * i / sides)) * rr)
                          for i in range(sides)])
        tipv = bm.verts.new(pts[-1]); basev = bm.verts.new(pts[0] - (pts[1] - pts[0]).normalized() * r * 0.3)
        for a, b in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides; bm.faces.new((a[i], a[j], b[j], b[i]))
        last = rings[-1]
        for i in range(sides):
            j = (i + 1) % sides; bm.faces.new((last[i], last[j], tipv)); bm.faces.new((rings[0][j], rings[0][i], basev))
        self._add(bm, key, name)

    def blob(self, c, radii, key, sub=1, rot=(0, 0, 0), name=None, jitter=0.0, seed=0):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
        rnd = random.Random(seed)
        if jitter:
            for v in bm.verts:
                v.co *= 1 + rnd.uniform(-jitter, jitter)
        M = (Matrix.Translation(c) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @
             Matrix.Rotation(rot[0], 4, "X") @ Matrix.Diagonal((*radii, 1)))
        bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
        self._add(bm, key, name)

    def box(self, c, half, key, rot=(0, 0, 0), bevel=0.0, name=None, taper=1.0):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2.0)
        if taper != 1.0:
            for v in bm.verts:
                if v.co.z > 0:
                    v.co.x *= taper; v.co.y *= taper
        if bevel:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES")
        M = (Matrix.Translation(c) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @
             Matrix.Rotation(rot[0], 4, "X") @ Matrix.Diagonal((*half, 1)))
        bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
        self._add(bm, key, name)

    def cyl(self, base, tip, r0, r1, key, sides=8, cap=True, name=None, hollow=0.0):
        bm = bmesh.new(); ax = (tip - base).normalized(); u = ax.orthogonal().normalized(); w = ax.cross(u)
        ring0 = [bm.verts.new(base + (u * math.cos(2 * math.pi * i / sides) + w * math.sin(2 * math.pi * i / sides)) * r0) for i in range(sides)]
        ring1 = [bm.verts.new(tip + (u * math.cos(2 * math.pi * i / sides) + w * math.sin(2 * math.pi * i / sides)) * r1) for i in range(sides)]
        for i in range(sides):
            j = (i + 1) % sides; bm.faces.new((ring0[i], ring0[j], ring1[j], ring1[i]))
        bm.faces.new(list(reversed(ring0)))
        if hollow:                       # a muzzle: inner ring sunk into the tip
            inner = [bm.verts.new(tip - ax * hollow * 2 + (u * math.cos(2 * math.pi * i / sides) + w * math.sin(2 * math.pi * i / sides)) * r1 * 0.7) for i in range(sides)]
            ring1b = [bm.verts.new(v.co + ax * 0.0001) for v in ring1]
            for i in range(sides):
                j = (i + 1) % sides; bm.faces.new((ring1b[i], ring1b[j], inner[j], inner[i]))
            bm.faces.new(inner)
        elif cap:
            bm.faces.new(ring1)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        self._add(bm, key, name)

    def torus(self, c, R, r, key, n=16, m=5, tilt=(0, 0, 0), name=None):
        bm = bmesh.new()
        Rm = (Matrix.Rotation(math.radians(tilt[2]), 3, "Z") @ Matrix.Rotation(math.radians(tilt[1]), 3, "Y") @
              Matrix.Rotation(math.radians(tilt[0]), 3, "X"))
        V = []
        for i in range(n):
            a = 2 * math.pi * i / n; cen = Vector((math.cos(a) * R, math.sin(a) * R, 0)); out = cen.normalized()
            for j in range(m):
                b = 2 * math.pi * j / m
                V.append(bm.verts.new(c + Rm @ (cen + out * math.cos(b) * r + Vector((0, 0, math.sin(b) * r)))))
        for i in range(n):
            for j in range(m):
                a_, b_ = i * m + j, i * m + (j + 1) % m; c_, d_ = ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j
                bm.faces.new((V[a_], V[b_], V[c_], V[d_]))
        self._add(bm, key, name)

    def shell(self, xs, ys, gap, thick, key, rise=None, name=None):
        """a plate conformed over the TOP surface (grid xs by ys, world X/Y), gap above it, thick downward"""
        nx, ny = len(xs), len(ys); top = []
        for y in ys:
            for x in xs:
                z = self.top(x, y)
                z = (z if z is not None else self.lo.z + self.size.z * 0.5) + gap + (rise(x, y) if rise else 0)
                top.append(Vector((x, y, z)))
        self._grid_solid(top, nx, ny, Vector((0, 0, -thick)), key, name)

    def front_shell(self, xs, zs, gap, thick, key, bulge=None, name=None):
        """a plate conformed over the FRONT surface (grid xs by zs), gap in front of it, thick backward"""
        nx, ny = len(xs), len(zs); pts = []
        for z in zs:
            for x in xs:
                y = self.front(x, z)
                y = (y if y is not None else self.lo.y) - gap - (bulge(x, z) if bulge else 0)
                pts.append(Vector((x, y, z)))
        self._grid_solid(pts, nx, ny, Vector((0, thick, 0)), key, name, flip=True)

    def plate(self, corners_front, depth, key, name=None, nx=4, ny=4, curve=0.0, axis=Vector((0, 1, 0))):
        """a free shield: bilinear grid between 4 corners (bl, br, tr, tl), bowed outward by curve, thick along axis"""
        bl, br, tr, tl = corners_front; pts = []
        for j in range(ny):
            t = j / (ny - 1)
            for i in range(nx):
                s = i / (nx - 1)
                p = (bl.lerp(br, s)).lerp(tl.lerp(tr, s), t)
                p = p - axis * curve * (1 - (2 * s - 1) ** 2) * (0.6 + 0.4 * (1 - (2 * t - 1) ** 2))
                pts.append(p)
        self._grid_solid(pts, nx, ny, axis * depth, key, name, flip=True)

    def _grid_solid(self, outer, nx, ny, off, key, name, flip=False):
        bm = bmesh.new()
        A = [bm.verts.new(p) for p in outer]; B = [bm.verts.new(p + off) for p in outer]
        def quad(vs):
            bm.faces.new(list(reversed(vs)) if flip else vs)
        for j in range(ny - 1):
            for i in range(nx - 1):
                a, b, c, d = j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i
                quad((A[a], A[b], A[c], A[d])); quad((B[a], B[d], B[c], B[b]))
        edge = ([j * nx for j in range(ny)] + [(ny - 1) * nx + i for i in range(1, nx)] +
                [j * nx + nx - 1 for j in range(ny - 2, -1, -1)] + [i for i in range(nx - 2, 0, -1)])
        for k in range(len(edge)):
            a, b = edge[k], edge[(k + 1) % len(edge)]
            quad((A[a], B[a], B[b], A[b]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self._add(bm, key, name)


# ----------------------------------------------------------------------------------------------- slot recipes
def r_ember(P):          # W11 ember swarm (W1): a crest of flame spikes along the back + glowing fangs
    n = 6
    for k in range(n):
        f = 0.30 + 0.55 * k / (n - 1); y = P.lo.y + P.size.y * f; z = P.top(0, y) or P.hi.z
        h = P.size.z * (0.55 - 0.25 * abs(f - 0.5))
        P.horn(Vector((0, y, z - 0.01)), Vector((0, y + P.size.y * 0.10, z + h)), P.size.x * 0.07, "flame" if k % 2 else "flamehot",
               sides=5, bend=Vector((0, P.size.y * 0.05, 0)))
    for sgn in (-1, 1):
        for k, f in enumerate((0.42, 0.62)):
            y = P.lo.y + P.size.y * f; x = sgn * P.size.x * 0.20; z = P.top(x, y) or P.hi.z
            P.horn(Vector((x, y, z - 0.01)), Vector((x + sgn * P.size.x * 0.18, y + P.size.y * 0.08, z + P.size.z * 0.28)),
                   P.size.x * 0.05, "flame", sides=5)


def r_shieldspitter(P):  # W12 (W2 serpent): a curved iron guard plate held in front of the coil, gold rim, a spike boss
    lo, hi, s = P.lo, P.hi, P.size
    zc = lo.z + s.z * 0.30
    yf = (P.front(0, zc) or lo.y) - s.y * 0.04
    w = s.x * 0.55; zb = lo.z + s.z * 0.02; zt = lo.z + s.z * 0.58; bow = s.y * 0.07
    P.plate((Vector((-w, yf, zb)), Vector((w, yf, zb)), Vector((w * 0.9, yf, zt)), Vector((-w * 0.9, yf, zt))),
            s.y * 0.05, "ironDark", nx=5, ny=4, curve=bow, name="guard")
    for z0, z1 in ((zb, zb + s.z * 0.04), (zt - s.z * 0.04, zt)):           # gold rim bands top and bottom
        P.plate((Vector((-w * 1.02, yf - s.y * 0.01, z0)), Vector((w * 1.02, yf - s.y * 0.01, z0)),
                 Vector((w * 1.0, yf - s.y * 0.01, z1)), Vector((-w * 1.0, yf - s.y * 0.01, z1))),
                s.y * 0.07, "gold", nx=5, ny=2, curve=bow, name="rim")
    zm = (zb + zt) / 2
    P.blob(Vector((0, yf - bow - s.y * 0.01, zm)), (s.x * 0.11, s.y * 0.03, s.x * 0.11), "gold", sub=1, name="boss")
    P.horn(Vector((0, yf - bow - s.y * 0.02, zm)), Vector((0, yf - bow - s.y * 0.22, zm)), s.x * 0.06, "steel", sides=6)
    for sgn in (-1, 1):
        P.horn(Vector((sgn * w * 0.85, yf - s.y * 0.01, zt - s.z * 0.01)), Vector((sgn * w * 1.0, yf - s.y * 0.02, zt + s.z * 0.16)),
               s.x * 0.04, "gold", sides=5)


def r_leaper(P):         # W13 (W3 charger): long forward horns, a tall back fin of spines, spur claws
    lo, hi, s = P.lo, P.hi, P.size
    head = P.highest(lambda p: p.y < lo.y + s.y * 0.25) or P.rel(0.5, 0.1, 0.7)
    for sgn in (-1, 1):
        base = head + Vector((sgn * s.x * 0.12, s.y * 0.02, -s.z * 0.05))
        P.horn(base, base + Vector((sgn * s.x * 0.30, -s.y * 0.38, s.z * 0.10)), s.x * 0.07, "bone", sides=7,
               bend=Vector((sgn * s.x * 0.10, 0, s.z * 0.14)), segs=4)
    for k in range(5):
        f = 0.30 + 0.12 * k; y = lo.y + s.y * f; z = P.top(0, y) or hi.z
        P.horn(Vector((0, y, z - 0.01)), Vector((0, y + s.y * 0.12, z + s.z * (0.42 - 0.05 * abs(k - 1.5)))), s.x * 0.05,
               "violet" if k % 2 == 0 else "horn", sides=4)


def r_stormflyer(P):     # W14 (W4 siren): a storm crown of crackling shards + crystal blades on the wing roots
    lo, hi, s = P.lo, P.hi, P.size
    head = P.highest(lambda p: abs(p.x) < s.x * 0.12) or P.rel(0.5, 0.5, 1.0)
    for k in range(5):
        a = math.pi * (0.15 + 0.7 * k / 4)
        base = head + Vector((math.cos(a) * s.x * 0.05, 0, -s.z * 0.03))
        P.horn(base, base + Vector((math.cos(a) * s.x * 0.12, s.y * 0.15, s.z * (0.16 + 0.06 * (k == 2)))), s.x * 0.022, "storm", sides=4)
    for sgn in (-1, 1):
        root = P.extreme(lambda p, g=sgn: g * p.x > s.x * 0.20 and g * p.x < s.x * 0.32, lambda p: p.z) or P.rel(0.5 + sgn * 0.25, 0.5, 0.8)
        for k in range(3):
            P.horn(root + Vector((0, s.y * 0.1, -s.z * 0.05 * k)), root + Vector((sgn * s.x * (0.16 + 0.05 * k), s.y * 0.6, s.z * (0.10 - 0.12 * k))),
                   s.x * 0.025, "storm" if k == 0 else "stormDark", sides=4)


def r_juggernaut(P):     # W15 (W6 armored): an iron head helm with two thick ram horns, iron shoulder plates, back spikes
    lo, hi, s = P.lo, P.hi, P.size
    P.shell([s.x * f for f in (-0.26, -0.09, 0.09, 0.26)], [lo.y + s.y * f for f in (0.04, 0.12, 0.20)], s.z * 0.02,
            s.z * 0.05, "iron", rise=lambda x, y: s.z * 0.03, name="helm")
    for sgn in (-1, 1):
        y = lo.y + s.y * 0.13; x = sgn * s.x * 0.22; z = (P.top(x, y) or hi.z) - s.z * 0.02
        base = Vector((x, y, z))
        P.horn(base, base + Vector((sgn * s.x * 0.16, -s.y * 0.16, -s.z * 0.12)), s.x * 0.085, "horn", sides=7,
               bend=Vector((sgn * s.x * 0.14, s.y * 0.02, s.z * 0.20)), segs=5)
    for k, (y0, y1) in enumerate(((0.24, 0.40), (0.38, 0.54))):
        P.shell([s.x * f for f in (-0.42, -0.21, 0.0, 0.21, 0.42)], [lo.y + s.y * f for f in (y0, (y0 + y1) / 2, y1)],
                s.z * 0.02 + 0.004 * k, s.z * 0.05, "iron" if k == 0 else "ironDark", rise=lambda x, y: s.z * 0.03 * (1 - (x / (s.x * 0.45)) ** 2))
    for k, f in enumerate((0.55, 0.66, 0.77)):
        y = lo.y + s.y * f; z = P.top(0, y) or hi.z
        P.horn(Vector((0, y, z - 0.01)), Vector((0, y + s.y * 0.05, z + s.z * 0.22)), s.x * 0.06, "steel", sides=5)


def r_warden(P):         # W16 (W8 core): two gold rings orbiting + three gold pylons + a gold crown spike
    c = (P.lo + P.hi) / 2; R = P.size.x * 0.44
    P.torus(c, R, R * 0.10, "gold", tilt=(70, 0, 20)); P.torus(c, R * 0.86, R * 0.09, "gold", tilt=(-60, 15, -30))
    top = Vector((c.x, c.y, P.hi.z))
    P.horn(top - Vector((0, 0, P.size.z * 0.03)), top + Vector((0, 0, P.size.z * 0.20)), P.size.x * 0.06, "gold", sides=6)


def r_crusher(P):        # W17 (W7 root): huge stone fists on both hands, knuckle spikes
    lo, hi, s = P.lo, P.hi, P.size
    for sgn in (-1, 1):
        hand = P.extreme(lambda p, g=sgn: g * p.x > s.x * 0.20, lambda p, g=sgn: g * p.x) or P.rel(0.5 + sgn * 0.45, 0.5, 0.3)
        c = hand + Vector((-sgn * s.x * 0.04, 0, 0))
        P.blob(c, (s.x * 0.15, s.y * 0.32, s.z * 0.11), "stone", sub=1, jitter=0.15, seed=7 + sgn)
        for k in range(3):
            P.horn(c + Vector((sgn * s.x * 0.08, s.y * (-0.18 + 0.18 * k), s.z * 0.02)),
                   c + Vector((sgn * s.x * 0.19, s.y * (-0.22 + 0.22 * k), s.z * 0.06)), s.x * 0.035, "stoneDark", sides=4)


def r_champion(P):       # W18 (W9 jaw): iron brow helm, sweeping bone horns, back plates, red ridge spikes
    lo, hi, s = P.lo, P.hi, P.size
    hx = s.x * 0.22
    P.shell([-hx, -hx * 0.33, hx * 0.33, hx], [lo.y + s.y * f for f in (0.10, 0.22, 0.34)], 0.018, 0.02, "iron", name="helm")
    for sgn in (-1, 1):
        bx, by = sgn * s.x * 0.20, lo.y + s.y * 0.24; bz = (P.top(bx, by) or hi.z) + 0.01
        P.horn(Vector((bx, by, bz)), Vector((sgn * s.x * 0.42, by + s.y * 0.10, bz + s.z * 0.75)), s.x * 0.05, "bone",
               sides=7, bend=Vector((sgn * s.x * 0.08, -s.y * 0.06, s.z * 0.10)), segs=4)
    for k, (y0, y1) in enumerate(((0.40, 0.55), (0.53, 0.68), (0.66, 0.82))):
        P.shell([s.x * f for f in (-0.28, -0.14, 0.0, 0.14, 0.28)], [lo.y + s.y * f for f in (y0, (y0 + y1) / 2, y1)],
                0.02 + 0.006 * k, 0.02, "iron" if k != 1 else "red", rise=lambda x, y: 0.03 * (1 - (x / (s.x * 0.3)) ** 2))
    for k, f in enumerate((0.45, 0.58, 0.71, 0.84)):
        y = lo.y + s.y * f; z = (P.top(0, y) or hi.z) + 0.05
        P.horn(Vector((0, y, z - 0.03)), Vector((0, y + s.y * 0.04, z + s.z * (0.28 - 0.04 * k))), s.x * 0.03, "red", sides=5)


def r_warlord(P):        # W19 (W10 brute, boss): great black shoulder horns + a crown of flame spikes
    lo, hi, s = P.lo, P.hi, P.size
    head = P.highest(lambda p: p.y < lo.y + s.y * 0.40 and abs(p.x) < s.x * 0.15) or P.rel(0.5, 0.2, 1.0)
    for sgn in (-1, 1):
        sh = P.highest(lambda p, g=sgn: g * p.x > s.x * 0.22 and g * p.x < s.x * 0.42) or P.rel(0.5 + sgn * 0.3, 0.5, 0.9)
        base = sh - Vector((0, 0, s.z * 0.02))
        P.horn(base, base + Vector((sgn * s.x * 0.20, s.y * 0.12, s.z * 0.40)), s.x * 0.065, "horn", sides=8,
               bend=Vector((sgn * s.x * 0.12, -s.y * 0.06, s.z * 0.02)), segs=5)
    for k in range(5):
        a = 2 * math.pi * k / 5 - math.pi / 2; r = s.x * 0.09
        b0 = head + Vector((math.cos(a) * r, math.sin(a) * r * 0.8, -s.z * 0.01))
        P.horn(b0, b0 + Vector((0, 0, s.z * (0.17 if k == 0 else 0.12))), s.x * 0.028, "flame" if k else "flamehot", sides=5)
    P.torus(head + Vector((0, 0, s.z * 0.005)), s.x * 0.09, s.x * 0.016, "horn", n=12, m=4)


def r_bomb(P):           # W20 ember bomb (W1): a swollen glowing ember sac on the back with a lit fuse
    lo, hi, s = P.lo, P.hi, P.size
    cy = lo.y + s.y * 0.66; cz = P.top(0, cy) or hi.z
    c = Vector((0, cy, cz + s.z * 0.18))
    P.blob(c, (s.x * 0.40, s.y * 0.28, s.z * 0.40), "lava", sub=2, jitter=0.05, seed=20, name="sac")
    for k in range(4):                               # dark iron straps over the sac
        a = math.pi * k / 4
        P.torus(c, s.x * 0.395, s.x * 0.025, "char", n=14, m=4, tilt=(90, 0, math.degrees(a)))
    tip = c + Vector((0, s.y * 0.05, s.z * 0.40))
    P.cyl(c + Vector((0, 0, s.z * 0.30)), tip, s.x * 0.05, s.x * 0.04, "char", sides=6)
    P.horn(tip, tip + Vector((0, s.y * 0.04, s.z * 0.20)), s.x * 0.06, "flamehot", sides=5)


def r_mender(P):         # W21 (W2 serpent): a floating green halo + a staff-gem crest + leaf fins
    lo, hi, s = P.lo, P.hi, P.size
    head = P.highest(lambda p: True) or P.rel(0.5, 0.3, 1.0)
    P.torus(head + Vector((0, 0, s.z * 0.16)), s.x * 0.28, s.x * 0.035, "green", n=16, m=4, tilt=(12, 0, 0), name="halo")
    P.blob(head + Vector((0, -s.y * 0.02, s.z * 0.06)), (s.x * 0.07, s.x * 0.07, s.x * 0.11), "green", sub=1, name="gem")
    for sgn in (-1, 1):
        for k in range(3):
            y = lo.y + s.y * (0.45 + 0.15 * k); x = sgn * s.x * 0.28; z = lo.z + s.z * (0.35 - 0.05 * k)
            sx = P.side(sgn, y, z) or x
            P.horn(Vector((sx, y, z)), Vector((sx + sgn * s.x * 0.28, y + s.y * 0.08, z + s.z * 0.12)), s.x * 0.06, "cream", sides=4)


def r_shade(P):          # W22 shade (W5 quill): long violet blade-wisps trailing back, a void horn crown, glowing eyes
    lo, hi, s = P.lo, P.hi, P.size
    for k in range(7):
        a = math.pi * (0.1 + 0.8 * k / 6); y = lo.y + s.y * (0.45 + 0.05 * (k % 3))
        x = math.cos(a) * s.x * 0.30; z = P.top(x, y) or hi.z
        P.horn(Vector((x, y, z - 0.01)), Vector((math.cos(a) * s.x * 0.75, y + s.y * 0.55, z + s.z * (0.25 + 0.35 * math.sin(a)))),
               s.x * 0.05, "violet" if k % 2 == 0 else "voidDark", sides=4, bend=Vector((0, 0, s.z * 0.15)))
    head = P.highest(lambda p: p.y < lo.y + s.y * 0.30) or P.rel(0.5, 0.1, 0.8)
    for sgn in (-1, 1):
        P.horn(head + Vector((sgn * s.x * 0.10, s.y * 0.03, 0)), head + Vector((sgn * s.x * 0.25, s.y * 0.20, s.z * 0.30)), s.x * 0.04, "voidDark", sides=5)


def r_mortar(P):         # W23 mortar (W3 charger): a siege barrel strapped on its back, ammo shells, glowing muzzle
    lo, hi, s = P.lo, P.hi, P.size
    cy = lo.y + s.y * 0.58; cz = P.top(0, cy) or hi.z
    base = Vector((0, cy + s.y * 0.06, cz + s.z * 0.02)); tip = base + Vector((0, -s.y * 0.12, s.z * 0.55))
    P.cyl(base, tip, s.x * 0.20, s.x * 0.16, "ironDark", sides=10, hollow=s.x * 0.05, name="barrel")
    P.torus(base.lerp(tip, 0.15), s.x * 0.205, s.x * 0.03, "bronze", n=12, m=4, tilt=(-12, 0, 0))
    P.torus(base.lerp(tip, 0.92), s.x * 0.165, s.x * 0.035, "bronze", n=12, m=4, tilt=(-12, 0, 0))
    P.blob(tip - Vector((0, -s.y * 0.012, s.z * 0.04)), (s.x * 0.11, s.x * 0.11, s.x * 0.04), "lava", sub=1, name="glow")
    P.box(Vector((0, cy + s.y * 0.06, cz)), (s.x * 0.32, s.y * 0.14, s.z * 0.04), "bronze", bevel=0.005, name="saddle")
    for sgn in (-1, 1):
        for k in range(2):
            P.blob(Vector((sgn * s.x * 0.30, cy + s.y * (0.02 + 0.12 * k), cz + s.z * 0.08)), (s.x * 0.06, s.x * 0.06, s.x * 0.10), "char", sub=1)


def r_bulwark(P):        # W24 (W6 armored): a tower shield as wide as it is, studded, with a bronze rim
    lo, hi, s = P.lo, P.hi, P.size
    yf = lo.y + s.y * 0.01; w = s.x * 0.62; zb = lo.z + s.z * 0.02; zt = lo.z + s.z * 1.02; bow = s.y * 0.06
    P.plate((Vector((-w, yf, zb)), Vector((w, yf, zb)), Vector((w, yf, zt)), Vector((-w, yf, zt))), s.y * 0.04, "bronze",
            nx=5, ny=5, curve=bow, name="tower")
    wf, zb2, zt2 = w * 0.82, zb + s.z * 0.1, zt - s.z * 0.1
    def bowed(x, z, extra):      # a point on the face of the bowed plate (same bow formula as Pieces.plate)
        u = (x + w) / (2 * w); t = (z - zb) / (zt - zb)
        return Vector((x, yf - bow * (1 - (2 * u - 1) ** 2) * (0.6 + 0.4 * (1 - (2 * t - 1) ** 2)) - extra, z))
    yfa = yf - s.y * 0.012
    P.plate((Vector((-wf, yfa, zb2)), Vector((wf, yfa, zb2)), Vector((wf, yfa, zt2)), Vector((-wf, yfa, zt2))),
            s.y * 0.02, "rust", nx=5, ny=5, curve=bow * 0.92, name="face")
    for sx in (-0.55, 0, 0.55):
        for sz in (0.25, 0.55, 0.85):
            P.blob(bowed(w * sx, lo.z + s.z * sz, s.y * 0.03), (s.x * 0.045,) * 3, "bronze", sub=1)
    c = bowed(0, lo.z + s.z * 0.55, s.y * 0.04)
    P.horn(c, c - Vector((0, s.y * 0.22, 0)), s.x * 0.08, "steel", sides=6)


def r_brood(P):          # W25 (W9 jaw): a dark veined egg sac on the back with eggs bulging out
    lo, hi, s = P.lo, P.hi, P.size
    cy = lo.y + s.y * 0.66; cz = P.top(0, cy) or hi.z
    c = Vector((0, cy, cz + s.z * 0.04))
    P.blob(c, (s.x * 0.27, s.y * 0.30, s.z * 0.55), "sac", sub=2, jitter=0.06, seed=25, name="sac")
    rnd = random.Random(25)
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.3; rr = s.x * 0.22
        p = Vector((math.cos(a) * rr, cy + math.sin(a) * rr * 1.1, cz + s.z * (0.25 + 0.20 * rnd.random())))
        P.blob(p, (s.x * (0.075 + 0.02 * rnd.random()),) * 3, "egg", sub=1)
    for dx, dy in ((0, 0), (0.07, 0.06), (-0.07, -0.05)):
        P.blob(Vector((s.x * dx, cy + s.y * dy, cz + s.z * 0.55)), (s.x * 0.075,) * 3, "egg", sub=1)


def r_broodling(P):      # W26 broodling (W1): a pale egg-shell cap on its back + tiny mandible horns
    lo, hi, s = P.lo, P.hi, P.size
    cy = lo.y + s.y * 0.6; cz = P.top(0, cy) or hi.z
    P.blob(Vector((0, cy, cz + s.z * 0.05)), (s.x * 0.30, s.y * 0.25, s.z * 0.30), "egg", sub=2, jitter=0.08, seed=26, name="shell")
    for k in range(4):
        a = 2 * math.pi * k / 4 + 0.4
        p = Vector((math.cos(a) * s.x * 0.22, cy + math.sin(a) * s.y * 0.18, cz + s.z * 0.25))
        P.horn(p, p + Vector((math.cos(a) * s.x * 0.08, math.sin(a) * s.y * 0.05, s.z * 0.16)), s.x * 0.04, "egg", sides=4)


def r_ashblade(P):       # W27 (W10 brute, twin 1): two great blades crossed on the back + a black spiked crown
    lo, hi, s = P.lo, P.hi, P.size
    head = P.highest(lambda p: p.y < lo.y + s.y * 0.40 and abs(p.x) < s.x * 0.15) or P.rel(0.5, 0.2, 1.0)
    back = P.highest(lambda p: p.y > lo.y + s.y * 0.55) or P.rel(0.5, 0.7, 0.9)
    for sgn in (-1, 1):
        hilt = Vector((-sgn * s.x * 0.10, back.y + s.y * 0.02, back.z - s.z * 0.18))
        tip = Vector((sgn * s.x * 0.42, back.y + s.y * 0.10, hi.z + s.z * 0.12))
        ax = (tip - hilt).normalized(); side = Vector((0, 1, 0)); w = (side - ax * side.dot(ax)).normalized()
        L = (tip - hilt).length; W = s.x * 0.11
        P.plate((hilt - w * W, hilt + w * W, tip - ax * L * 0.12 + w * W * 0.9, tip - ax * L * 0.12 - w * W * 0.9), s.x * 0.02,
                "steel", nx=2, ny=4, curve=0.0, axis=ax.cross(w).normalized(), name="blade")
        P.horn(tip - ax * L * 0.13, tip, W * 0.95, "steel", sides=4, segs=1)
        P.box(hilt, (s.x * 0.10, s.x * 0.025, s.x * 0.025), "ash", rot=(0, -sgn * math.atan2(ax.z, abs(ax.x)), 0))
        P.cyl(hilt - ax * s.z * 0.12, hilt, s.x * 0.022, s.x * 0.022, "lava", sides=6)
    for k in range(6):
        a = 2 * math.pi * k / 6 - math.pi / 2; r = s.x * 0.10
        b0 = head + Vector((math.cos(a) * r, math.sin(a) * r * 0.8, -s.z * 0.01))
        P.horn(b0, b0 + Vector((math.cos(a) * r * 0.25, math.sin(a) * r * 0.2, s.z * (0.16 if k == 0 else 0.11))), s.x * 0.025, "ash", sides=5)
    P.torus(head + Vector((0, 0, s.z * 0.005)), s.x * 0.10, s.x * 0.014, "lava", n=12, m=4)


def r_seer(P):           # W28 (W7 root, twin 2): a burning orb above the head, a dark halo and three ember shards
    lo, hi, s = P.lo, P.hi, P.size
    head = P.highest(lambda p: abs(p.x) < s.x * 0.25) or P.rel(0.5, 0.5, 1.0)
    oc = Vector((0, head.y, hi.z + s.z * 0.09)); orr = s.z * 0.075
    P.blob(oc, (orr,) * 3, "lava", sub=2, name="orb")
    P.torus(oc, orr * 1.7, orr * 0.13, "char", n=16, m=4, tilt=(75, 0, 0))
    for k in range(3):
        a = 2 * math.pi * k / 3; p = oc + Vector((math.cos(a) * orr * 2.4, math.sin(a) * orr * 2.4, -orr * 0.6))
        P.horn(p, p + Vector((0, 0, orr * 1.5)), orr * 0.35, "lava" if k else "flamehot", sides=5)


def r_half(P):           # W5Half (W5 quill): the splitter's half, cracked open: a glowing seam ridge
    lo, hi, s = P.lo, P.hi, P.size
    for k in range(4):
        y = lo.y + s.y * (0.35 + 0.12 * k); z = P.top(0, y) or hi.z
        P.horn(Vector((0, y, z - 0.01)), Vector((0, y + s.y * 0.06, z + s.z * 0.18)), s.x * 0.05, "storm", sides=4)


# slot: (cousin fbx, budget tris, recolour preset, recipe, note)
SLOTS = {
    "W5Half": ("w5_quill.fbx", 1700, "half", r_half, "splitter half: paler, cracked glowing seam"),
    "W11": ("w1_nuisance.fbx", 1400, "ember", r_ember, "ember swarm: flame crest"),
    "W12": ("w2_serpent.fbx", 3400, "iron", r_shieldspitter, "shield spitter: front guard plate"),
    "W13": ("w3_charger.fbx", 3400, "dusk", r_leaper, "leaping charger: long horns + back fin"),
    "W14": ("w4_siren.fbx", 3400, "storm", r_stormflyer, "storm flyer: storm crown + wing shards"),
    "W15": ("w6_armored.fbx", 3400, "juggernaut", r_juggernaut, "juggernaut: ram plate + horns + armour"),
    "W16": ("w8_core.fbx", 1400, "warden", r_warden, "warden: gold rings"),
    "W17": ("w7_root.fbx", 3400, "crusher", r_crusher, "crusher: stone fists"),
    "W18": ("w9_jaw.fbx", 3400, "iron_blood", r_champion, "champion: helm, horns, back plates"),
    "W19": ("w10_brute.fbx", 6800, "magma", r_warlord, "stage 2 boss: shoulder horns + flame crown"),
    "W20": ("w1_nuisance.fbx", 1400, "bomb", r_bomb, "ember bomb: glowing sac + fuse"),
    "W21": ("w2_serpent.fbx", 3400, "mender", r_mender, "mender: green halo + gem"),
    "W22": ("w5_quill.fbx", 3400, "shade", r_shade, "shade: violet wisps"),
    "W23": ("w3_charger.fbx", 3400, "siege", r_mortar, "mortar: siege barrel on its back"),
    "W24": ("w6_armored.fbx", 3400, "bulwark", r_bulwark, "bulwark: tower shield"),
    "W25": ("w9_jaw.fbx", 3400, "brood", r_brood, "brood mother: egg sac"),
    "W26": ("w1_nuisance.fbx", 1000, "sickly", r_broodling, "broodling: egg-shell cap"),
    "W27": ("w10_brute.fbx", 6800, "ashblade", r_ashblade, "Ashblade: crossed blades + crown"),
    "W28": ("w7_root.fbx", 6800, "seer", r_seer, "Cinder Seer: burning orb"),
}


# ----------------------------------------------------------------------------------------------- texture work
def image_pixels(img):
    W, H = img.size
    return np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)


def resample(px, W, H):
    """nearest for small palettes (keeps the flat swatches), bilinear-ish (area) for big atlases"""
    h0, w0 = px.shape[:2]
    ys = (np.arange(H) + 0.5) * h0 / H; xs = (np.arange(W) + 0.5) * w0 / W
    if w0 <= 256:
        return px[np.clip(ys.astype(int), 0, h0 - 1)][:, np.clip(xs.astype(int), 0, w0 - 1)]
    y0 = np.clip(np.floor(ys - 0.5).astype(int), 0, h0 - 1); y1 = np.clip(y0 + 1, 0, h0 - 1); fy = (ys - 0.5 - y0).clip(0, 1)[:, None, None]
    x0 = np.clip(np.floor(xs - 0.5).astype(int), 0, w0 - 1); x1 = np.clip(x0 + 1, 0, w0 - 1); fx = (xs - 0.5 - x0).clip(0, 1)[None, :, None]
    a = px[y0][:, x0]; b = px[y0][:, x1]; c = px[y1][:, x0]; d = px[y1][:, x1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def cell_rect(i):
    cw = (1 - SPLIT) / COLS; ch = 1.0 / ROWS
    col, row = i % COLS, i // COLS
    m = 0.08
    return (SPLIT + col * cw + cw * m, row * ch + ch * m, SPLIT + (col + 1) * cw - cw * m, (row + 1) * ch - ch * m)


def paint_cell(px, rect, key, seed):
    H, W = px.shape[:2]
    x0, y0, x1, y1 = rect
    # paint slightly beyond the island rect so the bake margin and mip levels pick the same colour
    pad = 0.06 * (x1 - x0)
    c0, c1 = int((x0 - pad) * W), int(math.ceil((x1 + pad) * W)); r0, r1 = int((y0 - pad) * H), int(math.ceil((y1 + pad) * H))
    base = np.array(COL[key], dtype=np.float32)
    rnd = np.random.default_rng(seed)
    hh, ww = r1 - r0, c1 - c0
    yy = np.linspace(0, 1, hh)[:, None]; xx = np.linspace(0, 1, ww)[None, :]
    if key in GLOW:              # hot centre fading to the colour at the island edge
        d = np.sqrt((yy - 0.5) ** 2 + (xx - 0.5) ** 2) * 2
        hot = np.clip(1 - d, 0, 1)[..., None]
        col = base[None, None, :] * (0.85 + 0.15 * hot) + (1 - base[None, None, :]) * 0.45 * hot ** 2
    else:                        # painted: a soft vertical gradient + fine grain, so plates are not dead flat
        grad = (0.88 + 0.18 * yy)[..., None]
        grain = rnd.normal(0, 0.012, (hh, ww, 1)).astype(np.float32)
        col = base[None, None, :] * grad + grain
    px[r0:r1, c0:c1, :3] = np.clip(col, 0, 1); px[r0:r1, c0:c1, 3] = 1


# ----------------------------------------------------------------------------------------------- build one slot
def build(slot):
    fbx, budget, preset, recipe, note = SLOTS[slot]
    reset()
    bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, fbx))
    ob = mesh_objects()[0]
    # apply the import transform so the mesh is in world space (simpler UV / bake / export)
    select_only([ob]); bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    tris0 = tri_count([ob])
    # 1. decimate to budget (leave room for the pieces: ~12 % of the budget)
    target = budget * 0.86
    if tris0 > target:
        mod = ob.modifiers.new("dec", "DECIMATE"); mod.ratio = target / tris0
        select_only([ob]); bpy.ops.object.modifier_apply(modifier="dec")
    src_img = [i for i in bpy.data.images if i.size[0] > 0][0]
    src_px = image_pixels(src_img)
    # 2. recolour
    rec = recolour(src_px, PRESETS.get(preset))
    # 3. kitbash
    P = Pieces(ob); recipe(P)
    piece_obs = []
    for k, (name, bm, key) in enumerate(P.list):
        me = bpy.data.meshes.new("%s_%s" % (slot, name)); bm.normal_update(); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(o)
        piece_obs.append((o, key))
    # 4. UV re-layout: cousin atlas -> left SPLIT, pieces -> one cell each (cells shared by colour if > 32)
    uvl = ob.data.uv_layers.active
    for d in uvl.data:
        d.uv.x = d.uv.x * SPLIT
    atlas = np.zeros((TEX, TEX, 4), dtype=np.float32)
    left = int(TEX * SPLIT)
    atlas[:, :left] = resample(rec, left, TEX)
    if len(piece_obs) > COLS * ROWS:
        raise RuntimeError("%s: %d pieces > %d cells" % (slot, len(piece_obs), COLS * ROWS))
    uvname = uvl.name
    glow_rects = []
    for i, (o, key) in enumerate(piece_obs):
        o.data.uv_layers.new(name=uvname)
        select_only([o])
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")
        x0, y0, x1, y1 = cell_rect(i)
        for d in o.data.uv_layers.active.data:
            d.uv.x = x0 + d.uv.x * (x1 - x0); d.uv.y = y0 + d.uv.y * (y1 - y0)
        paint_cell(atlas, (x0, y0, x1, y1), key, seed=i)
        if key in GLOW:
            glow_rects.append((x0, y0, x1, y1))
    # join
    if piece_obs:
        select_only([ob] + [o for o, _ in piece_obs], active=ob)
        with bpy.context.temp_override(active_object=ob, selected_editable_objects=[ob] + [o for o, _ in piece_obs]):
            bpy.ops.object.join()
    for p in ob.data.polygons:
        p.use_smooth = False
    ob.name = "%s_%s" % (slot, note.split(":")[0].title().replace(" ", ""))
    ob.data.name = ob.name
    ob.data.materials.clear()
    # 5. AO bake
    col_img = bpy.data.images.new(slot + "_color", TEX, TEX, alpha=False)
    col_img.pixels = atlas.ravel().tolist()
    ao_img = bpy.data.images.new(slot + "_ao", TEX, TEX, alpha=False, float_buffer=True)
    mat = bpy.data.materials.new(slot)
    nt = mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexImage"); tc.image = col_img
    nt.links.new(tc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ao_img; nt.nodes.active = ta
    ob.data.materials.append(mat)
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48
    sc.render.bake.margin = 6
    select_only([ob]); bpy.ops.object.bake(type="AO")
    ao = image_pixels(ao_img)[..., 0:1]
    ao = np.clip(ao, 0, 1)
    final = atlas.copy()
    shade = 0.30 + 0.70 * ao
    for x0, y0, x1, y1 in glow_rects:          # glowing pieces (flames, lava, halos, gold) barely darken
        pad = 0.06 * (x1 - x0)
        r0, r1 = int((y0 - pad) * TEX), int(math.ceil((y1 + pad) * TEX)); c0, c1 = int((x0 - pad) * TEX), int(math.ceil((x1 + pad) * TEX))
        shade[r0:r1, c0:c1] = 0.85 + 0.15 * ao[r0:r1, c0:c1]
    final[..., :3] = np.clip(atlas[..., :3] * shade, 0, 1)
    final[..., 3] = 1
    col_img.pixels = final.ravel().tolist(); col_img.update()
    os.makedirs(os.path.join(OUT, slot), exist_ok=True)
    png = os.path.join(OUT, slot, "%s_color.png" % slot.lower())
    col_img.filepath_raw = png; col_img.file_format = "PNG"; col_img.save(); col_img.pack()
    nt.nodes.active = tc; nt.nodes.remove(ta); bpy.data.images.remove(ao_img)
    # origin at the feet centre (Studio import / ModelSwap fit sees the same box as before)
    lo, hi = world_bbox([ob])
    shift = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    ob.data.transform(Matrix.Translation(-shift)); ob.location = (0, 0, 0)
    tris1 = tri_count([ob])
    # 6. proofs + export
    proof = render_proof(ob, os.path.join(OUT, slot, "%s_proof.png" % slot.lower()))
    fbx_out = os.path.join(OUT, slot, "%s.fbx" % slot.lower())
    select_only([ob])
    bpy.ops.export_scene.fbx(filepath=fbx_out, use_selection=True, object_types={"MESH"}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", axis_forward="Z", axis_up="Y",
                             bake_space_transform=True, mesh_smooth_type="FACE", use_mesh_modifiers=True,
                             add_leaf_bones=False, bake_anim=False, path_mode="COPY", embed_textures=True)
    lo, hi = world_bbox([ob]); d = hi - lo
    return {"slot": slot, "object": ob.name, "cousin": fbx, "recolour": preset, "note": note, "tris_in": tris0,
            "tris_out": tris1, "pieces": len(piece_obs), "base_size_m_xyz": [round(v, 3) for v in P.size], "size_m_xyz": [round(v, 3) for v in d],
            "fbx": os.path.relpath(fbx_out, OUT), "color": os.path.relpath(png, OUT), "proof": os.path.relpath(proof, OUT)}


def render_proof(ob, path):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_WORKBENCH"
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = False
    sc.render.resolution_x, sc.render.resolution_y = 1200, 420; sc.render.film_transparent = False
    world = bpy.data.worlds.new("w"); sc.world = world
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.45, 0.52, 1); world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35)); sc.collection.objects.link(sun)
    lo, hi = world_bbox([ob]); c = (lo + hi) / 2; d = max((hi - lo).length, 0.3)
    # three copies side by side: front 3/4, side, back 3/4 (one render)
    copies = []
    for k, yaw in enumerate((-35, 90, 145)):
        o = ob.copy(); sc.collection.objects.link(o)
        o.rotation_euler = (0, 0, math.radians(yaw)); o.location = (( k - 1) * d * 1.05, 0, 0)
        copies.append(o)
    ob.hide_render = True
    floor = bpy.data.objects.new("floor", bpy.data.meshes.new("floor")); sc.collection.objects.link(floor)
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=d * 4); bm.to_mesh(floor.data); bm.free()
    fm = bpy.data.materials.new("floor")
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.30, 0.31, 0.33, 1); floor.data.materials.append(fm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = "ORTHO"; cam.data.ortho_scale = d * 3.3
    cam.location = Vector((0, -d * 4, c.z + d * 1.2)); cam.rotation_euler = (Vector((0, 0, c.z)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)
    for o in copies + [floor, cam, sun]:
        bpy.data.objects.remove(o, do_unlink=True)
    ob.hide_render = False
    return path


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    results = []
    for slot in SLOTS:
        if ONLY and slot not in ONLY:
            continue
        try:
            r = build(slot); results.append(r); print("OK", json.dumps(r))
        except Exception as e:  # noqa
            import traceback
            print("FAIL", slot, traceback.format_exc())
    with open(os.path.join(OUT, "result_%s.json" % ("_".join(sorted(ONLY)) if ONLY else "all")), "w") as f:
        json.dump(results, f, indent=1)
