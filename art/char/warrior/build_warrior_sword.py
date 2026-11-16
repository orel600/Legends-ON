# Run only in char_warrior_sword.blend or a new empty file: build() deletes every object in the open scene.
# Warrior two-handed sword, hand-built faceted low-poly (style: docs/concept/art-style.md). Flat colours, no textures.
# Proportions measured on the approved warrior concept's sword detail (bottom right, 1536 px image):
#   total pommel tip -> blade tip 740 px; pommel 44 px; grip 146 px (22 px thick); cross-guard 45 px deep x 190 px
#   wide; blade 488 px incl. a 68 px diamond tip, 62 px wide. Expressed as fractions of the total length below.
# Units: Blender metres, 1 stud = 0.28 m (art/WORKFLOW.md). Axis: blade along +Z, pivot at the GRIP CENTRE.
import math
import bmesh
import bpy
from mathutils import Matrix, Vector

ST = 0.28
TOTAL = 4.8                        # studs, pommel tip to blade tip (two-handed, ~5.5-stud character)
F = {                              # fractions of TOTAL, measured on the reference
    'pommel': 44 / 740, 'grip': 146 / 740, 'guard_depth': 45 / 740, 'blade': 437 / 740, 'tip': 68 / 740,
    'pommel_w': 44 / 740, 'grip_w': 22 / 740, 'guard_span': 190 / 740, 'blade_w': 62 / 740,
}
BLADE_T = 0.10                     # studs, blade thickness at the ridge (not visible in the side drawing)
GUARD_T = 0.16                     # studs, guard thickness across the blade plane
WRAPS = 7                          # grip wrap bands


def L(key):
    return F[key] * TOTAL * ST     # metres


def mat(name, rgb, rough=0.6, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*rgb, 1); b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal; m.diffuse_color = (*rgb, 1)
    return m


M_STEEL = mat('M_WarriorSteel', (0.42, 0.43, 0.45), 0.4, 0.7)
M_COPPER = mat('M_WarriorCopper', (0.50, 0.24, 0.08), 0.45, 0.6)
M_TEAL = mat('M_WarriorGripTeal', (0.018, 0.045, 0.06), 0.8)
MATS = [M_STEEL, M_COPPER, M_TEAL]


def ring(bm, z, pts):
    return [bm.verts.new((x, y, z)) for x, y in pts]


def bridge(bm, a, b, mi):
    n = len(a)
    for i in range(n):
        f = bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])); f.material_index = mi


def cap(bm, r, apex, mi, flip=False):
    v = bm.verts.new(apex); n = len(r)
    for i in range(n):
        f = bm.faces.new((r[(i + 1) % n], r[i], v) if not flip else (r[i], r[(i + 1) % n], v)); f.material_index = mi


def hexsec(w, t):                  # faceted blade cross-section: edges at +-x, flats on the faces
    return [(w / 2, 0), (w * 0.3, t / 2), (-w * 0.3, t / 2), (-w / 2, 0), (-w * 0.3, -t / 2), (w * 0.3, -t / 2)]


def octa(r):
    return [(r * math.cos(math.pi / 8 + i * math.pi / 4), r * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]


def build_mesh(name):
    bm = bmesh.new()
    zg_bot = -L('grip') / 2; zg_top = L('grip') / 2                  # grip centred on the pivot
    z_guard_top = zg_top + L('guard_depth')
    z_tip0 = z_guard_top + L('blade'); z_tip = z_tip0 + L('tip')
    z_pom = zg_bot - L('pommel')
    # blade: hex section, slight taper, diamond point
    w0, w1, t = L('blade_w'), L('blade_w') * 0.88, BLADE_T * ST
    r0 = ring(bm, zg_top + 0.01, hexsec(w0, t)); r1 = ring(bm, z_tip0, hexsec(w1, t))
    bridge(bm, r0, r1, 0); cap(bm, r1, (0, 0, z_tip), 0, flip=True); cap(bm, r0, (0, 0, zg_top), 0)
    # grip: octagonal, wrap bands alternate the radius
    gr = L('grip_w') / 2; prev = None
    for i in range(WRAPS * 2 + 1):
        z = zg_bot + (zg_top - zg_bot) * i / (WRAPS * 2)
        r = ring(bm, z, octa(gr * (1.12 if i % 2 else 1.0)))
        if prev:
            bridge(bm, prev, r, 2)
        prev = r if i else r
        if i == 0:
            first = r
    # pommel: faceted octagonal bipyramid, point down
    pr = L('pommel_w') / 2
    pm = ring(bm, zg_bot - L('pommel') * 0.45, octa(pr))
    cap(bm, pm, (0, 0, zg_bot + 0.002), 1, flip=True); cap(bm, pm, (0, 0, z_pom), 1)
    # cross-guard: bar along X with pointed ends, plus a short diamond langet each way along the blade
    span, depth, gt = L('guard_span'), L('guard_depth'), GUARD_T * ST
    zc = zg_top + depth / 2
    g = bmesh.new()
    gv = bmesh.ops.create_cube(g, size=1.0)['verts']
    bmesh.ops.scale(g, vec=(span * 0.78, gt, depth), verts=gv); bmesh.ops.translate(g, vec=(0, 0, zc), verts=gv)
    for sx in (1, -1):                                               # tapered arms with pointed ends
        end = [v for v in g.verts if v.co.x * sx > span * 0.38]
        for v in end:
            v.co.z = zc + (v.co.z - zc) * 0.6; v.co.y *= 0.8
        tipv = g.verts.new((sx * span / 2, 0, zc))
        quad = sorted(end, key=lambda v: math.atan2(v.co.z - zc, v.co.y))
        face = [f for f in g.faces if all(v in end for v in f.verts)][0]
        bmesh.ops.delete(g, geom=[face], context='FACES_ONLY')
        for i in range(4):
            a, b = quad[i], quad[(i + 1) % 4]
            g.faces.new((a, b, tipv) if sx > 0 else (b, a, tipv))
    bmesh.ops.recalc_face_normals(g, faces=g.faces)
    for f in g.faces:
        f.material_index = 1
    # centre gem: octahedron on both faces of the guard
    for sy in (1, -1):
        c = Vector((0, sy * gt / 2, zc)); rr = depth * 0.45
        pts = [g.verts.new(c + Vector(p)) for p in ((rr, 0, 0), (0, 0, rr), (-rr, 0, 0), (0, 0, -rr))]
        apex = g.verts.new(c + Vector((0, sy * rr * 0.9, 0)))
        for i in range(4):
            a, b = pts[i], pts[(i + 1) % 4]
            f = g.faces.new((a, b, apex) if sy > 0 else (b, a, apex)); f.material_index = 1
    tmp = bpy.data.meshes.new('tmp_guard'); g.to_mesh(tmp); g.free(); bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in MATS:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = False
    return me


def build():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    ob = bpy.data.objects.new('WarriorSword', build_mesh('WarriorSword'))
    bpy.context.scene.collection.objects.link(ob)
    return ob


if __name__ in ('__main__', 'sword'):
    build()
