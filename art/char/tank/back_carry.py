# Back carry for the static tank (Orel: weapons BEHIND THE BACK, replaces the shoulder carry).
# Run inside char_tank_static.blend (or char_tank_anim_trial.blend). Each weapon is aimed from a grip point
# to a ball point; the whole weapon is then pushed straight back (+Y, the character faces -Y) until every sampled
# section (grip block, rod, ball) clears the body's back surface (rays from behind) by MARGIN. The chain is
# rebuilt between the two grip rings and pushed back the same way.
#   option 'V': grips together low at the spine, balls up and out behind the shoulders
#   option 'X': crossed, each grip low on one side, ball up behind the opposite shoulder
import os
import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ST = 0.28
MARGIN = 0.012
HERE = os.path.dirname(bpy.data.filepath)
OPTIONS = {
    'V': {'R': ((0.10, 0.95), (0.40, 0.80)), 'L': ((-0.10, 0.95), (-0.40, 0.80))},   # grip (x, z), dir (x, z)
    'X': {'R': ((-0.20, 0.86), (0.72, 0.70)), 'L': ((0.20, 0.86), (-0.72, 0.70))},   # balls spread behind the shoulders
}
X_DEPTH = {'R': 0.0, 'L': 0.085}          # crossed rods sit at different depths so they don't intersect


def lib():
    ns = {'__name__': 'lib'}
    exec(open(os.path.join(HERE, 'build_tank_weapons.py'), encoding='utf-8').read().replace('N_LINKS = build()', ''), ns)
    return ns


def body_bvh():
    body = bpy.data.objects.get('TankBodyRigged') or bpy.data.objects['TankBody']
    dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg)
    bm = bmesh.new(); bm.from_mesh(ev.to_mesh()); bm.transform(body.matrix_world); t = BVHTree.FromBMesh(bm); bm.free(); ev.to_mesh_clear()
    return t


def back_y(bv, x, z):
    h = bv.ray_cast(Vector((x, 3.0, z)), Vector((0, -1, 0)))
    return h[0].y if h[0] is not None else -9.0


DBG = {}


def place(option='X', y0=0.0):
    ns = lib(); bv = body_bvh()
    L_, G_, RO, BA, TIP = ns['LEN'], ns['GRIP_LEN'], ns['ROD'], ns['BALL'], ns['TIP_OUT']
    rings = {}
    for side in ('R', 'L'):
        (gx, gz), (dx, dz) = OPTIONS[option][side]
        d = Vector((dx, 0, dz)).normalized()
        G = Vector((gx, y0, gz))
        # sections along the weapon: (distance from grip centre along d in m, clearance radius in m)
        secs = [(t * ST, 0.5 * ns['GRIP_W'] * ST + 0.006) for t in (-G_ / 2, 0, G_ / 2)]   # grip block half-width
        secs += [(t * ST, 0.5 * RO * ST * 1.42) for t in [G_ / 2 + i * 0.25 for i in range(int((L_ - G_) / 0.25) + 1)]]
        bc = L_ - G_ / 2 - TIP - BA / 2
        secs += [((bc + o) * ST, (BA / 2) * ST * (1 - abs(o) / (BA / 2)) ** 0.5 if abs(o) < BA / 2 else 0.0) for o in (-0.7, -0.4, 0, 0.4, 0.7)]
        def need(t, rr, G, d):
            p = G + d * t; n = -9.0
            for ox in (-rr, 0.0, rr):
                for oz in (-rr, 0.0, rr):
                    n = max(n, back_y(bv, p.x + ox, p.z + oz) + rr + MARGIN - p.y)
            return n
        # 1) seat the grip just behind the lower back
        G.y += max(need(t, rr, G, d) for t, rr in secs[:3])
        # 2) tilt the rod back so the ball clears the shoulders/head, keeping the grip where it is
        for _ in range(4):
            nb = max(need(t, rr, G, d) for t, rr in secs[-5:])
            if nb <= 0:
                break
            tip = G + d * (bc * ST); tip.y += nb
            d = (tip - G).normalized()
        # 3) any remaining overlap along the rod: push the whole weapon back
        G.y += max(0.0, max(need(t, rr, G, d) for t, rr in secs))
        if option == 'X':
            G.y += X_DEPTH[side]          # the left weapon sits one rod-width further back where the rods cross
        ax = Vector((1 if side == 'R' else -1, 0, 0))
        z = d; x = (ax - z * z.dot(ax)).normalized(); y = z.cross(x)
        DBG[side] = (tuple(round(v, 3) for v in G), tuple(round(v, 3) for v in d))
        ob = bpy.data.objects[f'TankWeapon{side}']
        par = ob.parent; ob.parent = None
        ob.matrix_world = Matrix.Translation(G) @ Matrix((x, y, z)).transposed().to_4x4()
        rings[side] = G - d * ((G_ / 2 + ns['RING_R'] - ns['RING_r'] * 0.5) * ST)
    # chain between the rings, hanging (sag in -Z), then pushed back clear of the body
    span = (rings['R'] - rings['L']).length
    cme, n = ns['chain_mesh']('TankChain', span=span, sag=0.7 * ST)
    ch = bpy.data.objects['TankChain']; ch.parent = None
    old = ch.data; ch.data = cme
    if old.users == 0:
        bpy.data.meshes.remove(old)
    mid = (rings['R'] + rings['L']) / 2
    a = (rings['R'] - rings['L']).normalized()
    zc = Vector((0, 0, 1)); zc = (zc - a * zc.dot(a)).normalized(); yc = zc.cross(a)
    ch.matrix_world = Matrix.Translation(mid) @ Matrix((a, yc, zc)).transposed().to_4x4()
    bpy.context.view_layer.update()
    worst = max(back_y(bv, v.x, v.z) + 0.006 - v.y for v in [ch.matrix_world @ q.co for q in list(cme.vertices)[::3]])
    return {'option': option, 'chain_span_studs': round(span / ST, 2), 'links': n,
            'chain_worst_clearance_m': round(-worst, 3)}
