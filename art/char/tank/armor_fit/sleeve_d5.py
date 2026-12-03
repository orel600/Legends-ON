# REV D5 (MAX/QUINN 17.11): the D4 sleeve lames stack near the shoulder and leave the biceps bare from the side and
# the inner front. D5 adds a real upper-arm tube under the lames: two overlapping plates (upper flares over lower)
# that wrap the whole upper arm, all around incl. the inner face, from under lame 4 down to just above the elbow,
# plus one proud violet band. Thick closed shells (outer + inner wall + rims) so open ends read solid in a
# single-sided renderer. Fitted to the arm's real cross-section (the bone line runs off-centre in this mesh):
# per ring/angle radius = outermost arm surface + GAP, floor RMIN, clamped short of the torso on the inner side.
# Built for the left arm, mirrored to the right (symmetric, like knee v2).
# Usage: after exec(fit_armor.py): exec(sleeve_d5.py); build_sleeves()
import math
import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

D5_SIDES = 12          # 16 sides + bevel cost 1.1k tris per arm; 12 sides, no bevel, sharp rims = 576
D5_GAP = 0.06          # clearance over the arm
D5_RMIN = 0.40         # floor radius from the arm centre line
D5_THICK = 0.035       # shell thickness
D5_TORSO_CLEAR = 0.03  # inner side stops this short of the torso surface
D5_PLATES = (          # (t0, t1, extra radius, bottom flare) along the upper arm, 0 = shoulder joint, 1 = elbow
    (0.22, 0.62, 0.035, 0.05),
    (0.56, 0.99, 0.0, 0.04),
)
D5_BAND = (0.86, 0.91, 0.022)   # violet band on the lower plate: t0, t1, proud offset
D5_RINGS = 5
D5_ARM_REACH = 0.72   # torso-weighted faces closer than this to the arm centre count as arm (armpit skin)


def _bvh(bones):
    body = bpy.data.objects['TankBody']; dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg)
    me = ev.to_mesh(); W = ev.matrix_world; vg = {g.index: g.name for g in body.vertex_groups}

    def dom(vi):
        gs = body.data.vertices[vi].groups
        return vg[max(gs, key=lambda g: g.weight).group] if gs else ''
    verts = [W @ v.co for v in me.vertices]
    polys = [tuple(p.vertices) for p in me.polygons if dom(p.vertices[0]) in bones]
    ev.to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys)


def _arm_frame(side='L'):
    rig = bpy.data.objects['R15Rig']; W = rig.matrix_world; b = ('Left' if side == 'L' else 'Right') + 'UpperArm'
    h = W @ rig.data.bones[b].head_local; t = W @ rig.data.bones[b].tail_local
    ax = (t - h).normalized(); L = (t - h).length
    n1 = ax.cross(Vector((0, 1, 0))).normalized(); n2 = ax.cross(n1).normalized()
    return h, ax, L, n1, n2


def _centre_offset(side, h, ax, L, n1, n2):
    """mean arm-vertex offset from the bone line (in n1/n2), over the upper arm"""
    body = bpy.data.objects['TankBody']; dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg)
    me = ev.to_mesh(); Wb = ev.matrix_world; vg = {g.index: g.name for g in body.vertex_groups}
    want = ('Left' if side == 'L' else 'Right') + 'UpperArm'; xs = []; ys = []
    for v in me.vertices:
        gs = body.data.vertices[v.index].groups
        if gs and vg[max(gs, key=lambda g: g.weight).group] == want:
            p = Wb @ v.co - h; s = p.dot(ax) / L
            if 0.25 < s < 0.95:
                xs.append(p.dot(n1)); ys.append(p.dot(n2))
    ev.to_mesh_clear()
    return sum(xs) / len(xs), sum(ys) / len(ys)


def radius_field(side='L'):
    """r[ring][k] over D5_RINGS*3 sample rings between t 0.2 and 0.97, smoothed"""
    h, ax, L, n1, n2 = _arm_frame(side); cx, cy = _centre_offset(side, h, ax, L, n1, n2)
    s = 'Left' if side == 'L' else 'Right'
    arm = _bvh({s + 'UpperArm', s + 'LowerArm', 'UpperTorso'}); tor = _bvh({'UpperTorso', 'LowerTorso'})
    # try 2: the inner-back arm faces are skinned to UpperTorso (armpit), so they count as arm here, but only
    # within D5_ARM_REACH of the arm centre (further out it is the torso itself)
    ts = [0.2 + i * (0.97 - 0.2) / 14 for i in range(15)]; R = []; T = []
    for tt in ts:
        c = h + ax * (L * tt) + n1 * cx + n2 * cy; row = []; trow = []
        for k in range(D5_SIDES):
            a = 2 * math.pi * k / D5_SIDES; d = n1 * math.cos(a) + n2 * math.sin(a)
            row.append(body_outer_r(arm, c, d, rmax=D5_ARM_REACH)); trow.append(0)
        R.append(row); T.append(trow)
    # need = outermost arm within +-1 ring and +-1 angle, + GAP, floored
    need = []
    for i in range(len(ts)):
        row = []
        for k in range(D5_SIDES):
            m = max(R[j][(k + dk) % D5_SIDES] for j in range(max(0, i - 1), min(len(ts), i + 2)) for dk in (-1, 0, 1))
            row.append(max(D5_RMIN, m + D5_GAP))
        need.append(row)
    # angular smoothing (2 passes) so the plate stays a clean oval
    for _ in range(2):
        need = [[max(r[k], 0.5 * r[k] + 0.25 * (r[k - 1] + r[(k + 1) % D5_SIDES])) for k in range(D5_SIDES)] for r in need]
    # torso clamp: where the torso's first surface (cast from the arm centre) is closer than the plate, stop short.
    # body_outer_r gives the OUTERMOST hit; for the clamp we want the nearest torso hit
    near = []
    for i, tt in enumerate(ts):
        c = h + ax * (L * tt) + n1 * cx + n2 * cy; row = []
        for k in range(D5_SIDES):
            a = 2 * math.pi * k / D5_SIDES; d = n1 * math.cos(a) + n2 * math.sin(a)
            loc, nrm, idx, dist = tor.ray_cast(c, d, 1.5)
            row.append(dist if loc is not None else None)
        near.append(row)
    return dict(ts=ts, need=need, near=near, frame=(h, ax, L, n1, n2), centre=(cx, cy))


def _interp(field, tt):
    ts = field['ts']; need = field['need']
    if tt <= ts[0]:
        return need[0], field['near'][0]
    for i in range(len(ts) - 1):
        if ts[i] <= tt <= ts[i + 1]:
            f = (tt - ts[i]) / (ts[i + 1] - ts[i])
            r = [need[i][k] * (1 - f) + need[i + 1][k] * f for k in range(D5_SIDES)]
            nr = field['near'][i] if f < 0.5 else field['near'][i + 1]
            return r, nr
    return need[-1], field['near'][-1]


def _ring_pts(field, tt, extra, clamp=True):
    h, ax, L, n1, n2 = field['frame']; cx, cy = field['centre']
    r, near = _interp(field, tt); c = h + ax * (L * tt) + n1 * cx + n2 * cy; pts = []; clamped = 0
    for k in range(D5_SIDES):
        a = 2 * math.pi * k / D5_SIDES; d = n1 * math.cos(a) + n2 * math.sin(a); rr = r[k] + extra
        if clamp and near[k] is not None and rr > near[k] - D5_TORSO_CLEAR:
            # never below the arm surface + GAP (try 1 clamped to 0.12 and left skin showing from the back):
            # only the plate's extra/flare is trimmed where the torso is close; any overlap sits hidden in the torso
            rr = max(r[k], near[k] - D5_TORSO_CLEAR); clamped += 1
        pts.append(c + d * rr)
    return pts, c, clamped


def _shell(bm, rings_out, centres, thick):
    """closed thick tube: outer rings, inner rings (offset toward the centre line), rims at both ends"""
    n = len(rings_out[0]); outer = []; inner = []
    for ring, c in zip(rings_out, centres):
        outer.append([bm.verts.new(p) for p in ring])
        inner.append([bm.verts.new(p + (c - p).normalized() * thick) for p in ring])
    for i in range(len(outer) - 1):
        for k in range(n):
            k2 = (k + 1) % n
            bm.faces.new((outer[i][k], outer[i][k2], outer[i + 1][k2], outer[i + 1][k]))
            bm.faces.new((inner[i][k], inner[i + 1][k], inner[i + 1][k2], inner[i][k2]))
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((outer[0][k], inner[0][k], inner[0][k2], outer[0][k2]))
        bm.faces.new((outer[-1][k], outer[-1][k2], inner[-1][k2], inner[-1][k]))


def _orient_outward(bm, axis_pts):
    """closed shells: consistent winding, then flip a whole island if its volume is negative"""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def _mark_sharp(me, deg=60):
    bm = bmesh.new(); bm.from_mesh(me)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(deg):
            e.smooth = False
    bm.to_mesh(me); bm.free()


def _mk(name, bm, mat, parent):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me); parent.users_collection[0].objects.link(ob)
    ob.parent = parent; ob.matrix_parent_inverse = parent.matrix_world.inverted()
    _mark_sharp(me)
    wn = ob.modifiers.new('RevD_WNormal', 'WEIGHTED_NORMAL'); wn.keep_sharp = True
    ob['armor_candidate'] = True; ob['revD5'] = True
    return ob


def build_side(side='L'):
    pose('rest'); bpy.context.view_layer.update()
    field = radius_field(side); root = bpy.data.objects['Shoulder_' + side]
    for o in list(root.children_recursive):
        if o.get('revD5'):
            bpy.data.objects.remove(o, do_unlink=True)
    blk = bpy.data.materials['plate_black']; vio = bpy.data.materials['plate_violet']
    made = []; clamped = 0
    for pi, (t0, t1, extra, flare) in enumerate(D5_PLATES):
        bm = bmesh.new(); rings = []; cs = []
        for j in range(D5_RINGS):
            tt = t0 + (t1 - t0) * j / (D5_RINGS - 1)
            fl = flare * max(0.0, (j - (D5_RINGS - 3)) / 2.0)           # flare only over the last two rings
            pts, c, cl = _ring_pts(field, tt, extra); clamped += cl
            pts = [c + (p - c) * (1 + fl) for p in pts]; rings.append(pts); cs.append(c)
        _shell(bm, rings, cs, D5_THICK); _orient_outward(bm, cs)
        made.append(_mk(f'Shoulder_tube_{pi + 1}_{side}', bm, blk, root))
    t0, t1, off = D5_BAND; bm = bmesh.new(); rings = []; cs = []
    for tt in (t0, t1):
        pts, c, cl = _ring_pts(field, tt, off); rings.append(pts); cs.append(c)
    _shell(bm, rings, cs, D5_THICK); _orient_outward(bm, cs)
    made.append(_mk(f'Shoulder_tube_band_{side}', bm, vio, root))
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in made)
    return dict(objects=[o.name for o in made], tris_source=tris, torso_clamped_pts=clamped, centre=[round(x, 3) for x in field['centre']])


def mirror_to_right():
    """R tubes = mirror of L across Blender X (wearer's left is +X), normals flipped back outward"""
    rootR = bpy.data.objects['Shoulder_R']
    for o in list(rootR.children_recursive):
        if o.get('revD5'):
            bpy.data.objects.remove(o, do_unlink=True)
    out = []
    for o in [x for x in bpy.data.objects['Shoulder_L'].children_recursive if x.get('revD5')]:
        me = o.data.copy(); me.transform(Matrix.Scale(-1, 4, Vector((1, 0, 0))) @ o.matrix_world)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(o.name[:-2] + '_R', me); rootR.users_collection[0].objects.link(ob)
        ob.parent = rootR; ob.matrix_parent_inverse = rootR.matrix_world.inverted()
        for m in o.modifiers:
            n = ob.modifiers.new(m.name, m.type)
            if m.type == 'BEVEL':
                n.width = m.width; n.segments = m.segments; n.limit_method = m.limit_method; n.angle_limit = m.angle_limit; n.use_clamp_overlap = True
            else:
                n.keep_sharp = True
        ob['armor_candidate'] = True; ob['revD5'] = True; out.append(ob.name)
    return out


def build_sleeves():
    r = build_side('L'); r['right'] = mirror_to_right(); return r
