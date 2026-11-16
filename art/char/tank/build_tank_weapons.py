# Run only in char_tank_weapons.blend or a new empty file: build() deletes every object in the open scene.
# Tank weapons + chain, hand-built faceted low-poly (style: docs/concept/art-style.md). No textures, flat colours.
# Units: Blender metres, 1 stud = 0.28 m (art/WORKFLOW.md section 3). Tank (R15) ~5.5 studs = 1.54 m.
# Proportions (v2, MAX's re-measure of the reference: ball ~30% of the length, rod section ~4.5%, ball ~1.7-2x head):
#   total length tip -> grip end LEN, ball diameter BALL, tip past the ball TIP_OUT, rod section ROD, grip block
#   GRIP_LEN x GRIP_W (reference detail: ~0.16 x 0.10 of the length), ring at the grip end.
# Weapon axis = +Z, pivot (origin) at the GRIP CENTRE (where the hand holds it), ball end up.
# Chain: rigid alternating links hanging between the two grip rings in the reference's carry pose
#   (rings ~2.2 studs apart, sag ~0.9 stud). Separate object, unrigged; origin at the midpoint between the rings.
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

ST = 0.28                                   # metres per stud
LEN, BALL, TIP_OUT, ROD = 5.3, 1.7, 0.6, 0.25           # studs
GRIP_LEN, GRIP_W = 0.85, 0.6
RING_R, RING_r = 0.2, 0.06
LINK_LEN, LINK_W, LINK_r = 0.32, 0.18, 0.045


def mat(name, rgb, rough=0.6, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*rgb, 1); b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal; m.diffuse_color = (*rgb, 1)
    return m


M_IRON = mat('M_TankIron', (0.045, 0.045, 0.05), 0.55, 0.6)
M_BLACK = mat('M_TankBlack', (0.018, 0.017, 0.022), 0.7)
M_PURPLE = mat('M_TankPurple', (0.20, 0.12, 0.44), 0.6)
MATS = [M_IRON, M_BLACK, M_PURPLE]          # material indices 0, 1, 2


def checker(bm, faces, centre, axes):
    """black/purple by octant parity of the face centre around `centre` (axes = 3 orthonormal vectors)"""
    for f in faces:
        c = f.calc_center_median() - centre
        p = sum(1 for a in axes if c.dot(a) > 0) % 2
        f.material_index = 1 if p == 0 else 2


def weapon_mesh(name):
    bm = bmesh.new()
    rod_w = ROD * ST
    grip_c = LEN - GRIP_LEN / 2                  # grip centre measured from the tip (studs); pivot goes here
    z_tip = grip_c * ST
    z_ball = z_tip - (TIP_OUT + BALL / 2) * ST
    z_grip_top, z_grip_bot = z_tip - (LEN - GRIP_LEN) * ST, z_tip - LEN * ST
    # rod: square section from the tip to the grip block (passes through the ball)
    r = bmesh.ops.create_cube(bm, size=1.0)['verts']
    bmesh.ops.scale(bm, vec=(rod_w, rod_w, z_tip - z_grip_top + 0.02), verts=r)
    bmesh.ops.translate(bm, vec=(0, 0, (z_tip + z_grip_top) / 2), verts=r)
    for f in {f for v in r for f in v.link_faces}:
        f.material_index = 0
    # chamfer the tip end slightly
    top = [v for v in r if v.co.z > z_tip - 1e-4]
    bmesh.ops.scale(bm, vec=(0.7, 0.7, 1.0), verts=top, space=Matrix.Translation((0, 0, -z_tip)))
    # ball: UV sphere 12 x 8 (equator + quadrant lines are edges), poles along the rod
    bs = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=BALL / 2 * ST)
    bmesh.ops.translate(bm, vec=(0, 0, z_ball), verts=bs['verts'])
    checker(bm, {f for v in bs['verts'] for f in v.link_faces}, Vector((0, 0, z_ball)),
            [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))])
    # grip block: 0.5 x 0.5 x 0.75 st, cut once per axis -> 2x2 checker on every face
    g = bmesh.new()
    gv = bmesh.ops.create_cube(g, size=1.0)['verts']
    bmesh.ops.scale(g, vec=(GRIP_W * ST, GRIP_W * ST, z_grip_top - z_grip_bot), verts=gv)
    bmesh.ops.subdivide_edges(g, edges=list(g.edges), cuts=1, use_grid_fill=True)
    zc = (z_grip_top + z_grip_bot) / 2
    bmesh.ops.translate(g, vec=(0, 0, zc), verts=list(g.verts))
    checker(g, list(g.faces), Vector((0, 0, zc)), [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))])
    tmp = bpy.data.meshes.new('tmp_grip'); g.to_mesh(tmp); g.free(); bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    # ring at the grip end: low-poly torus in the XZ plane, hanging below the grip
    ring = ring_geom(bm, Vector((0, 0, z_grip_bot - (RING_R - RING_r * 0.5) * ST)), RING_R * ST, RING_r * ST, 'XZ')
    for f in ring:
        f.material_index = 0
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in MATS:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = False
    return me


def ring_geom(bm, centre, R, r, plane, seg=8, sides=4):
    """faceted torus; plane 'XZ' (ring axis = Y) or 'YZ' (axis = X); returns the faces"""
    verts = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        u = Vector((math.cos(a), 0, math.sin(a))) if plane == 'XZ' else Vector((0, math.cos(a), math.sin(a)))
        ax = Vector((0, 1, 0)) if plane == 'XZ' else Vector((1, 0, 0))
        row = []
        for j in range(sides):
            b = 2 * math.pi * j / sides + math.pi / 4
            row.append(bm.verts.new(centre + u * (R + r * math.cos(b)) + ax * (r * math.sin(b))))
        verts.append(row)
    faces = []
    for i in range(seg):
        for j in range(sides):
            a, b, c, d = verts[i][j], verts[(i + 1) % seg][j], verts[(i + 1) % seg][(j + 1) % sides], verts[i][(j + 1) % sides]
            faces.append(bm.faces.new((a, b, c, d)))
    return faces


def link_geom(bm, centre, direction, length, width, r, twist):
    """elongated low-poly chain link (stadium shape), long axis = direction, plane rotated by twist about it"""
    bm2 = bmesh.new(); seg = 10; sides = 4
    pts = []
    half = (length - width) / 2; rad = width / 2
    for i in range(seg):                                   # stadium outline in local XZ (long axis Z)
        a = 2 * math.pi * i / seg
        x = rad * math.cos(a); z = rad * math.sin(a) + (half if math.sin(a) >= 0 else -half)
        pts.append(Vector((x, 0, z)))
    rows = []
    for i, p in enumerate(pts):
        nxt, prv = pts[(i + 1) % seg], pts[i - 1]
        t = (nxt - prv).normalized(); n = t.cross(Vector((0, 1, 0))).normalized()
        row = []
        for j in range(sides):
            b = 2 * math.pi * j / sides + math.pi / 4
            row.append(bm2.verts.new(p + n * (r * math.cos(b)) + Vector((0, 1, 0)) * (r * math.sin(b))))
        rows.append(row)
    for i in range(seg):
        for j in range(sides):
            bm2.faces.new((rows[i][j], rows[(i + 1) % seg][j], rows[(i + 1) % seg][(j + 1) % sides], rows[i][(j + 1) % sides]))
    rot = Vector((0, 0, 1)).rotation_difference(direction.normalized()).to_matrix().to_4x4() @ Matrix.Rotation(twist, 4, 'Z')
    bmesh.ops.transform(bm2, matrix=Matrix.Translation(centre) @ rot, verts=bm2.verts)
    me = bpy.data.meshes.new('tmp'); bm2.to_mesh(me); bm2.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)


def chain_mesh(name, span=2.2 * ST, sag=0.9 * ST, link_len=LINK_LEN * ST):
    bm = bmesh.new()
    a, b = Vector((-span / 2, 0, 0)), Vector((span / 2, 0, 0))
    # catenary-ish parabola, sampled by arc length into links
    P = [Vector((x, 0, -sag * (1 - (2 * x / span) ** 2))) for x in [(-span / 2) + span * i / 400 for i in range(401)]]
    L = [0.0]
    for i in range(1, len(P)):
        L.append(L[-1] + (P[i] - P[i - 1]).length)
    pitch = link_len * 0.72                                 # links overlap (interlock)
    n = int(L[-1] / pitch)
    pitch = L[-1] / n
    for k in range(n):
        s0, s1 = k * pitch, (k + 1) * pitch
        def at(s):
            i = min(range(len(L)), key=lambda q: abs(L[q] - s)); return P[i]
        p0, p1 = at(s0), at(s1)
        link_geom(bm, (p0 + p1) / 2, p1 - p0, link_len, LINK_W * ST, LINK_r * ST, (math.pi / 2) * (k % 2))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    me.materials.append(M_IRON)
    for p in me.polygons:
        p.use_smooth = False
    return me, n


def build():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    col = bpy.context.scene.collection
    wa = bpy.data.objects.new('TankWeaponA', weapon_mesh('TankWeaponA')); col.objects.link(wa)
    wb = bpy.data.objects.new('TankWeaponB', wa.data); col.objects.link(wb)       # linked copy for the second hand
    wb.location = (1.2, 0, 0)
    me, n = chain_mesh('TankChain'); ch = bpy.data.objects.new('TankChain', me); col.objects.link(ch)
    ch.location = (2.6, 0, 0)
    return n


N_LINKS = build()
