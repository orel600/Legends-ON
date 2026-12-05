"""ClaudeV2 Helmet + Cloak (ARI 12-05; tank-visual-v2.md build note 10, grades-visual-ladder.md: Legendary rung,
loot slots). blender -b --factory-startup -P helmet_cloak.py -- <char_tank_rig.fbx> <armor_claude_v2 dir>
Helmet: a round void dome over the skull, open face (brow line at the front, lower at the back), shell with a
gunmetal rim and ONE thin #C06BFF seam ring, deep-purple inside. Mount Head, origin at the Head bone head.
Cloak: short and heavy, two panels split at the spine, from the shoulders to mid-thigh, clear of the Back piece:
shell outside, mid purple #3A2266 lining, gunmetal rims, no glow. Mount UpperTorso, origin at its bone head.
Same palette cells as claude_v2.py, faces snapped to cell centres, explicit outward winding (checked with backface
culling). Exports Set_ClaudeV2_Helmet.fbx, Set_ClaudeV2_Cloak.fbx and adds both to Set_ClaudeV2_mounts.json."""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

rig_fbx, d = sys.argv[-2:]
PAL = ['glow', 'shell', 'steel', 'mid', 'red', 'deep', 'cyan'] + (['gold'] if os.environ.get('GOLD_CELL') == '1' else []); C = {n: i for i, n in enumerate(PAL)}; N = len(PAL)


def load(p):
    before = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=p, axis_forward='Z', axis_up='Y')
    return [o for o in bpy.data.objects if o not in before]


bpy.ops.wm.read_homefile(use_empty=True)
robjs = load(rig_fbx)
body = max((o for o in robjs if o.type == 'MESH'), key=lambda o: len(o.data.polygons))
arm = [o for o in robjs if o.type == 'ARMATURE'][0]
bone_head = {b.name: arm.matrix_world @ b.head_local for b in arm.data.bones}
gi = {g.name: g.index for g in body.vertex_groups}
M = body.matrix_world


def region_verts(name):
    out = []
    for v in body.data.vertices:
        if v.groups:
            g = max(v.groups, key=lambda g: g.weight)
            if g.group == gi[name]:
                out.append(M @ v.co)
    return out


hv = region_verts('Head')
lo = Vector([min(p[i] for p in hv) for i in range(3)]); hi = Vector([max(p[i] for p in hv) for i in range(3)])
hc = (lo + hi) / 2; he = (hi - lo) / 2
print('head bbox', [round(x, 3) for x in lo], [round(x, 3) for x in hi])
back_y = max((M @ v.co).y for v in body.data.vertices if 0.5 < (M @ v.co).z < 2.0)     # body's back surface
# the ClaudeV2 Back piece (worn over the back): the cloak hangs behind it
bobjs = load(os.path.join(d, 'Set_ClaudeV2_Back.fbx'))
bk = [o for o in bobjs if o.type == 'MESH'][0]
bvs = [bk.matrix_world @ v.co for v in bk.data.vertices]
back_top = max(p.z for p in bvs)
# the back surface at each height (body + Back piece, near the spine): the first pass used the global maximum and
# the cloak hung ~0.8 studs off the back
BACKPTS = [M @ v.co for v in body.data.vertices] + bvs


def back_at(z, xmax):
    ys = [p.y for p in BACKPTS if abs(p.z - z) < 0.18 and abs(p.x) < xmax]
    return max(ys) if ys else back_y


for o in bobjs:
    bpy.data.objects.remove(o)


def new_mesh(name, verts, faces, cells, origin):
    bm = bmesh.new(); vs = [bm.verts.new(v - origin) for v in verts]
    uvl = bm.loops.layers.uv.new('UVMap')
    for f, c in zip(faces, cells):
        try:
            fc = bm.faces.new([vs[i] for i in f])
        except ValueError:
            continue
        for l in fc.loops:
            l[uvl].uv = ((c * 8 + 4) / (8 * N), 0.5)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); ob.location = origin; bpy.context.scene.collection.objects.link(ob)
    return ob


# ---------------- Helmet
LON, ROWS = 16, 6
# ring heights from the top (0) to the rim (1): the seam is the thin 0.38-0.43 band (a line, never a panel)
FR = [0.18, 0.38, 0.43, 0.66, 0.88, 1.0]
S_OUT = 1.13; T = 0.06
front_z = lo.z + 0.58 * (hi.z - lo.z)        # the brow: the eyes stay clear (T1.6)
back_z = lo.z + 0.22 * (hi.z - lo.z)         # the nape
top = Vector((hc.x, hc.y, hi.z + 0.04))
verts, faces, cells = [], [], []


def dome_pt(j, k, s):
    lon = 2 * math.pi * j / LON                 # 0 = front (-Y)
    w = (1 - math.cos(lon)) / 2                 # 0 at the front, 1 at the back
    zb = front_z + (back_z - front_z) * w
    latb = math.asin(max(-0.95, min(0.95, (zb - hc.z) / (he.z * s))))
    lat = math.pi / 2 - (math.pi / 2 - latb) * FR[k - 1]
    return hc + Vector((he.x * s * math.cos(lat) * math.sin(lon), -he.y * s * math.cos(lat) * math.cos(lon),
                        he.z * s * math.sin(lat))) + Vector((0, 0, 0.03))


outer = [[dome_pt(j, k, S_OUT) for j in range(LON)] for k in range(1, ROWS + 1)]
inner = [[hc + (p - hc) * (1 - T / max(he.x, he.y)) for p in row] for row in outer]
it = len(verts); verts.append(top); ib = len(verts); verts.append(hc + (top - hc) * (1 - T / he.z))
oi = []; ii = []
for row in outer:
    oi.append(list(range(len(verts), len(verts) + LON))); verts += row
for row in inner:
    ii.append(list(range(len(verts), len(verts) + LON))); verts += row
SEAM_ROW = 1
for j in range(LON):
    j2 = (j + 1) % LON
    faces.append((it, oi[0][j2], oi[0][j])); cells.append(C['shell'])           # outward: CCW seen from outside
    faces.append((ib, ii[0][j], ii[0][j2])); cells.append(C['deep'])
    for k in range(ROWS - 1):
        c = C['glow'] if k == SEAM_ROW else (C['steel'] if k == ROWS - 2 else C['shell'])
        faces.append((oi[k][j], oi[k][j2], oi[k + 1][j2], oi[k + 1][j])); cells.append(c)
        faces.append((ii[k][j], ii[k + 1][j], ii[k + 1][j2], ii[k][j2])); cells.append(C['deep'])
    k = ROWS - 1                                                                  # the rim (bottom edge)
    faces.append((oi[k][j], oi[k][j2], ii[k][j2], ii[k][j])); cells.append(C.get('gold', C['steel']))   # thin rim (gold band with GOLD_CELL=1)
helmet = new_mesh('Set_ClaudeV2_Helmet', verts, faces, cells, bone_head['Head'])

# ---------------- Cloak (two panels)
cols, rows_n, gap = 3, 4, 0.08
ut = bone_head['UpperTorso']
half = abs(bone_head['RightUpperArm'].x) * 0.82
z_top = min(back_top, bone_head['Head'].z - 0.15) - 0.05
z_bot = bone_head['LeftLowerLeg'].z + 0.25 * (bone_head['LeftUpperLeg'].z - bone_head['LeftLowerLeg'].z) * 2
verts, faces, cells = [], [], []
TH = 0.07
for side in (-1, 1):
    W = cols + 1; n0 = len(verts); grid = []
    for r in range(rows_n + 1):
        s = r / rows_n
        w = half * (0.78 + 0.32 * s)
        z = z_top + (z_bot - z_top) * s
        y = max(back_at(z, w), back_at(z_top, w) - 0.25 * s) + 0.08 + 0.10 * s * s
        row = []
        for c in range(cols + 1):
            k = c / cols
            x = side * (gap / 2 + (w - gap / 2) * k)
            row.append(Vector((x, y + 0.06 * math.cos(math.pi * k / 2) - 0.10 * k * k, z + 0.10 * s * s * k * k)))
        grid.append(row)
    for row in grid:
        verts += row                                                        # outer skin (away from the body)
    verts += [p + Vector((0, -TH, 0)) for row in grid for p in row]         # lining, toward the body
    off = (rows_n + 1) * W

    def q(a, b, c_, d_, cell, flip):
        faces.append((a, d_, c_, b) if flip else (a, b, c_, d_)); cells.append(cell)
    fl = side > 0
    for r in range(rows_n):
        for c in range(cols):
            a, b, cc, dd = n0 + r * W + c, n0 + r * W + c + 1, n0 + (r + 1) * W + c + 1, n0 + (r + 1) * W + c
            q(a, b, cc, dd, C['shell'], not fl)                             # outer faces +Y (behind the hero)
            q(a + off, b + off, cc + off, dd + off, C['mid'], fl)           # lining faces -Y
    for r in range(rows_n):
        for c in (0, cols):
            a, dd = n0 + r * W + c, n0 + (r + 1) * W + c
            q(a, a + off, dd + off, dd, C['steel'], (c == 0) != fl)
    for r in (0, rows_n):
        for c in range(cols):
            a, b = n0 + r * W + c, n0 + r * W + c + 1
            q(a, b, b + off, a + off, C['steel'], (r == 0) != fl)
cloak = new_mesh('Set_ClaudeV2_Cloak', verts, faces, cells, ut)

# normals: make every face point away from its piece's interior (outer skin out, lining in) - verified by render
for ob in (helmet, cloak):
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()

tris = {}
for ob in (helmet, cloak):
    tris[ob.name] = sum(len(p.vertices) - 2 for p in ob.data.polygons)
img = bpy.data.images.load(os.path.join(d, 'Set_ClaudeV2_palette.png'))
for old_m in [m_ for m_ in bpy.data.materials if m_.name.startswith('Set_ClaudeV2')]:
    old_m.name = 'old_' + old_m.name             # (the imported Back piece's material: blender_check flagged '.001')
mat = bpy.data.materials.new('Set_ClaudeV2'); mat.use_nodes = True
tx = mat.node_tree.nodes.new('ShaderNodeTexImage'); tx.image = img; tx.interpolation = 'Closest'
mat.node_tree.links.new(tx.outputs['Color'], mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
for ob, fn in ((helmet, 'Set_ClaudeV2_Helmet.fbx'), (cloak, 'Set_ClaudeV2_Cloak.fbx')):
    ob.data.materials.append(mat)
    for o in bpy.data.objects:
        o.select_set(o is ob)
    bpy.context.view_layer.objects.active = ob
    old = os.getcwd(); os.chdir(d)
    try:
        bpy.ops.export_scene.fbx(filepath=os.path.join(d, fn), use_selection=True, object_types={'MESH'}, global_scale=1.0,
                                 apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z',
                                 axis_up='Y', bake_space_transform=False, mesh_smooth_type='OFF',
                                 use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False, path_mode='STRIP',
                                 embed_textures=False)
    finally:
        os.chdir(old)
rb = lambda v: [round(-v.x, 4), round(v.z, 4), round(v.y, 4)]   # export_armor.py to_roblox
mp = os.path.join(d, 'Set_ClaudeV2_mounts.json'); m = json.load(open(mp))
m['pieces']['Helmet'] = dict(object='Set_ClaudeV2_Helmet', mount_bone='Head', joint_bone='Head', pivot_rig_roblox=rb(bone_head['Head']),
                             tris=tris['Set_ClaudeV2_Helmet'], file='Set_ClaudeV2_Helmet.fbx', slot='helmet (loot only)')
m['pieces']['Cloak'] = dict(object='Set_ClaudeV2_Cloak', mount_bone='UpperTorso', joint_bone='UpperTorso',
                            pivot_rig_roblox=rb(ut), tris=tris['Set_ClaudeV2_Cloak'], file='Set_ClaudeV2_Cloak.fbx',
                            slot='cloak (loot only)', note='hangs behind the Back piece; the rods carried on the back may need BOB\'s carry offset')
m['tris_total'] = sum(p.get('tris', 0) for p in m['pieces'].values())
json.dump(m, open(mp, 'w'), indent=1)
print('TRIS', tris, 'set total', m['tris_total'])

# backface-culled checks: the body + helmet + cloak, front / back / side
for o in robjs:
    if o.type == 'MESH':
        o.hide_render = o is not body
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sc.display.shading.light = 'STUDIO'
sc.display.shading.color_type = 'TEXTURE'; sc.display.shading.show_backface_culling = True
sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 700, 800
sc.world = bpy.data.worlds.new('w'); sc.world.color = (0.35, 0.37, 0.4)
cd = bpy.data.cameras.new('c'); cd.type = 'ORTHO'; cd.ortho_scale = 6.5; cam = bpy.data.objects.new('c', cd)
sc.collection.objects.link(cam); sc.camera = cam
tgt = Vector((0, 0, 0.6))
for tag, dv in (('front', Vector((0, -1, 0))), ('back', Vector((0, 1, 0))), ('side', Vector((1, 0.15, 0)))):
    cam.location = tgt + dv.normalized() * 30
    cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = os.path.join(d, 'hc_check_%s.png' % tag); bpy.ops.render.render(write_still=True)
print('done')
