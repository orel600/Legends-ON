# Dead / withered tree for the dark ruin rooms (MAX 17.11; DANA rooms-upgrade-prep §3: one real model, reused at
# different rotations and scales; reads as a black silhouette against the starfield). Units = studs (1 Blender unit
# = 1 stud; the Roblox importer reads the file's numbers as studs). Pivot = trunk base centre at (0,0,0), Z up in
# Blender (exported Y up, front -Z). No leaves, no claw/animal motifs: branches end in blunt tapered tips, angles are
# irregular and mostly upward-reaching, a few broken stubs.
# Usage (Blender MCP): ROOT = <worktree>; exec(open(ROOT + r'\art\env\tree\build_tree_dead.py').read()); build()
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Quaternion

SEED = 1704
HEIGHT = 17.0          # trunk + crown, studs (the procedural placeholder is 14)
BASE_R = 1.15          # trunk radius at the base (flare adds more)
SIDES = 6


def _rot_towards(d, axis, ang):
    return (Quaternion(axis, ang) @ d).normalized()


def skeleton(rng):
    """list of (points, radii) chains; each chain is a polyline with tapering radius"""
    chains = []
    # trunk: leaning, twisting, 9 segments to ~62% height
    pts = [Vector((0, 0, 0))]; rad = [BASE_R]
    d = Vector((0.08, 0.05, 1)).normalized(); seg = HEIGHT * 0.62 / 9
    for i in range(9):
        d = _rot_towards(d, Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized(), math.radians(rng.uniform(4, 11)))
        d.z = max(d.z, 0.75); d.normalize()
        pts.append(pts[-1] + d * seg); rad.append(BASE_R * (1 - 0.55 * (i + 1) / 9))
    chains.append((pts, rad))

    def branch(start, d0, r0, length, depth):
        p = [start.copy()]; r = [r0]; d = d0.copy(); n = 5 if depth == 0 else 4
        for i in range(n):
            d = _rot_towards(d, Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.2, 0.4))).normalized(), math.radians(rng.uniform(8, 22)))
            if d.z < 0.15:
                d.z = 0.15 + rng.uniform(0, 0.2); d.normalize()
            p.append(p[-1] + d * (length / n)); r.append(max(0.06, r0 * (1 - 0.8 * (i + 1) / n)))
        chains.append((p, r))
        if depth < 2:
            k = rng.randint(1, 2) if depth == 0 else rng.randint(0, 2)
            for j in range(k):
                idx = rng.randint(2, len(p) - 2)
                side = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized()
                nd = (d0 * 0.4 + side * 0.9 + Vector((0, 0, rng.uniform(0.2, 0.7)))).normalized()
                branch(p[idx], nd, r[idx] * 0.75, length * rng.uniform(0.45, 0.65), depth + 1)

    top = pts[-1]; topd = (pts[-1] - pts[-2]).normalized()
    # crown: 3-4 main limbs splitting from the upper trunk, irregular, reaching up and out
    n_main = rng.choice([3, 4])
    for k in range(n_main):
        ang = k / n_main * 2 * math.pi + rng.uniform(-0.5, 0.5)
        out = Vector((math.cos(ang), math.sin(ang), 0))
        d0 = (topd * rng.uniform(0.6, 1.1) + out * rng.uniform(0.6, 1.0)).normalized()
        start_i = len(pts) - 1 - rng.randint(0, 2)
        branch(pts[start_i], d0, rad[start_i] * 0.8, HEIGHT * rng.uniform(0.38, 0.52), 0)
    # two low side limbs / broken stubs on the trunk
    for k in range(2):
        i = rng.randint(3, 5); ang = rng.uniform(0, 2 * math.pi)
        out = Vector((math.cos(ang), math.sin(ang), 0.35)).normalized()
        p0 = pts[i]; L = rng.uniform(1.6, 3.2)
        chains.append(([p0, p0 + out * L * 0.6, p0 + (out + Vector((0, 0, 0.3))).normalized() * L], [rad[i] * 0.45, rad[i] * 0.3, 0.12]))
    # root flare: 5 short roots
    for k in range(5):
        ang = k / 5 * 2 * math.pi + rng.uniform(-0.3, 0.3); out = Vector((math.cos(ang), math.sin(ang), 0))
        chains.append(([Vector((0, 0, 0.9)), out * 1.4 + Vector((0, 0, 0.25)), out * 2.3 + Vector((0, 0, -0.15))], [BASE_R * 0.6, BASE_R * 0.38, 0.14]))
    return chains


def sweep(bm, pts, rad, sides=SIDES, twist=0.0):
    """tube along a polyline (parallel-transport frames), capped at the tip"""
    prev_ring = None; n_prev = None
    for i, p in enumerate(pts):
        if i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            t = (pts[i] - pts[i - 1]).normalized()
        else:
            t = ((pts[i + 1] - pts[i]).normalized() + (pts[i] - pts[i - 1]).normalized()).normalized()
        if n_prev is None:
            n_prev = t.orthogonal().normalized()
        n = (n_prev - t * n_prev.dot(t)).normalized(); b = t.cross(n); n_prev = n
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides + twist * i
            ring.append(bm.verts.new(p + (n * math.cos(a) + b * math.sin(a)) * rad[i]))
        if prev_ring:
            for s in range(sides):
                bm.faces.new((prev_ring[s], prev_ring[(s + 1) % sides], ring[(s + 1) % sides], ring[s]))
        prev_ring = ring
    tip = bm.verts.new(pts[-1] + (pts[-1] - pts[-2]).normalized() * rad[-1] * 1.5)
    for s in range(sides):
        bm.faces.new((prev_ring[s], prev_ring[(s + 1) % sides], tip))


def build(name='tree_dead'):
    rng = random.Random(SEED)
    for o in list(bpy.data.objects):
        if o.name == name:
            bpy.data.objects.remove(o, do_unlink=True)
    bm = bmesh.new()
    for pts, rad in skeleton(rng):
        sides = SIDES if rad[0] > 0.3 else 5 if rad[0] > 0.15 else 4
        sweep(bm, pts, rad, sides=sides, twist=rng.uniform(-0.15, 0.15))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    mat = bpy.data.materials.get('M_TreeDead') or bpy.data.materials.new('M_TreeDead')
    mat.use_nodes = True; bs = mat.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value = (0.0168, 0.0116, 0.0091, 1)     # sRGB 35,28,24 (ArenaConfig Colors.Trunk)
    bs.inputs['Roughness'].default_value = 0.95
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = False                                                 # faceted low-poly bark, reads crisp
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    zs = [v.co.z for v in me.vertices]; xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]
    return dict(tris=tris, height=round(max(zs) - min(zs), 2), min_z=round(min(zs), 2),
                width=(round(max(xs) - min(xs), 2), round(max(ys) - min(ys), 2)))
