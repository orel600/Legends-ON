# Tank rod v3 (Tank overhaul, 2026-12-09). A premium rebuild of the approved Tank weapon (Orel 16.11: two rods, a
# black/purple quartered ball head, a grip with a ring; picks-final "Tank weapon: A"). Same identity, new craft:
#   * the head keeps the black/purple QUARTERS, now as forged iron lunes and faceted void-crystal lunes held by three
#     raised iron bands (equator + two meridians) with a thin glowing seam on each band, and a four-sided spike;
#   * octagonal tapered iron shaft with flanged collars, a leather-wrapped grip (ridged), a flared pommel and ring;
#   * every hard edge bevelled; palette-cell UVs (one texture set, no blur), separate metal/rough/emissive maps.
# Size: 4.6 studs tip to grip end, head 1.36 (was 5.3 / 1.7: Orel 12-09 "oversized"). Gameplay is unaffected.
# Frame (as export_rod_model.py, so KitVisuals/make_rod_rbxmx keep working): studs, rod along +X, ball at +X,
# origin = the middle of tip .. grip end.
# Run: blender -b --factory-startup -P build_rod_v3.py -- <out_dir>
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index('--') + 1]
os.makedirs(OUT, exist_ok=True)

# ---- palette (sRGB hex, metalness, roughness, emissive mask) ------------------------------------------------------
PAL = [
    ('edge', '50505C', 0.95, 0.26, 0.0),     # cell 0: bevel faces land here (bmesh bevel gives new faces index 0)
    ('glow', '8A2BFF', 0.0, 0.30, 1.00),      # seam line, the void set colour
    ('grip', '0C0B10', 0.60, 0.35, 0.0),      # LOOK_SPEC M_TankBlack
    ('iron', '3A3A44', 0.90, 0.30, 0.0),      # LOOK_SPEC M_TankIron
    ('crystal', '5A2EA8', 0.30, 0.40, 0.35),  # LOOK_SPEC M_TankPurple, always glows a little
    ('leather', '1C1412', 0.0, 0.80, 0.0),    # grip wrap
    ('blackiron', '17161C', 0.85, 0.42, 0.0), # the black head lunes: forged dark iron
]
CELL = {p[0]: i for i, p in enumerate(PAL)}
NC = 8                                    # texture cells (power of two width: 8 x 64 px); spare cells repeat the last

LEN, HEAD, TIP = 4.6, 1.36, 0.42          # tip .. grip end, head diameter, spike length past the head
GRIP_LEN, GRIP_R = 0.78, 0.17
SHAFT_R0, SHAFT_R1 = 0.115, 0.09          # shaft radius at the grip collar, under the head
BEVEL = 0.022

bm = bmesh.new()


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def sweep(profile, cells, segs, M=Matrix(), phase=0.0, smooth=True):
    """revolve profile [(r, z)] around +Z (segs sides), face cell per profile segment; transformed by M"""
    rings = []
    for (r, z) in profile:
        ring = []
        for k in range(segs):
            a = phase + 2 * math.pi * k / segs
            ring.append(bm.verts.new(M @ Vector((r * math.cos(a), r * math.sin(a), z))))
        rings.append(ring)
    faces = []
    for i in range(len(profile) - 1):
        for k in range(segs):
            q = [rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]]
            uniq = list(dict.fromkeys(q))
            if len(uniq) < 3:
                continue
            try:
                f = bm.faces.new(uniq)
            except ValueError:
                continue
            f.material_index = CELL[cells[i]]; f.smooth = smooth; faces.append(f)
    return faces


def cap(ring_r, z, cell, segs, M=Matrix(), up=True, phase=0.0):
    vs = [bm.verts.new(M @ Vector((ring_r * math.cos(phase + 2 * math.pi * k / segs),
                                   ring_r * math.sin(phase + 2 * math.pi * k / segs), z))) for k in range(segs)]
    f = bm.faces.new(vs if up else list(reversed(vs)))
    f.material_index = CELL[cell]
    return f


def band(radius, width, height, segs, M, cells=('edge', 'iron', 'glow', 'iron', 'edge')):
    """a raised ring (rectangular section swept around +Z of M): inner face iron, outer face split into strips"""
    w = width / 2; r0, r1 = radius - 0.01, radius + height
    n = len(cells)
    prof = [(r0, -w)]
    cl = ['iron']                                  # bottom side
    prof.append((r1, -w))
    for i, c in enumerate(cells):                  # outer face, strips from -w to +w
        prof.append((r1, -w + width * (i + 1) / n)); cl.append(c)
    prof.append((r0, w)); cl.append('iron')        # top side
    prof.append((r0, -w)); cl.append('iron')       # inner face (closes the loop)
    return sweep(prof, cl, segs, M, smooth=False)


def basis(z_axis, origin):
    z = Vector(z_axis).normalized()
    x = Vector((1, 0, 0)) if abs(z.x) < 0.9 else Vector((0, 1, 0))
    x = (x - z * x.dot(z)).normalized(); y = z.cross(x)
    m = Matrix(((x.x, y.x, z.x, 0), (x.y, y.y, z.y, 0), (x.z, y.z, z.z, 0), (0, 0, 0, 1)))
    return Matrix.Translation(origin) @ m


# ---- build along +Z, grip end at z = 0 ------------------------------------------------------------------------------
z_grip0, z_grip1 = 0.12, 0.12 + GRIP_LEN
z_head = LEN - TIP - HEAD / 2
R = HEAD / 2

# pommel: flared octagonal cap (iron, bright rim) + a ring below it
sweep([(0.0, 0.0), (0.16, 0.0), (0.23, 0.035), (0.23, 0.07), (0.19, 0.11), (0.15, 0.13)],
      ['iron', 'edge', 'edge', 'iron', 'iron'], 8, phase=math.pi / 8, smooth=False)
ring_m = basis((0, 1, 0), Vector((0, 0, -0.10)))
sweep([(0.13 + 0.035 * math.cos(t), 0.035 * math.sin(t)) for t in [2 * math.pi * i / 4 for i in range(5)]],
      ['iron'] * 4, 8, ring_m)

# grip: leather wrap with raised ridges (spiral read through alternating radii), black end bands
nr = 5
prof = [(0.15, 0.13), (GRIP_R + 0.01, z_grip0)]
cl = ['iron']
for i in range(nr):
    a = z_grip0 + (i + 0.15) * GRIP_LEN / nr; b = z_grip0 + (i + 0.85) * GRIP_LEN / nr; c = z_grip0 + (i + 1) * GRIP_LEN / nr
    prof += [(GRIP_R, a), (GRIP_R + 0.018, (a + b) / 2), (GRIP_R, b), (GRIP_R - 0.012, c)]
    cl += ['grip', 'leather', 'leather', 'leather']
sweep(prof, cl, 8, phase=math.pi / 8)

# guard collar: flanged iron (wide, bevelled, glow line), then the shaft
zc = z_grip1
sweep([(GRIP_R - 0.012, zc), (0.25, zc + 0.02), (0.27, zc + 0.06), (0.27, zc + 0.085), (0.26, zc + 0.095),
       (0.27, zc + 0.105), (0.27, zc + 0.13), (0.16, zc + 0.18), (SHAFT_R0, zc + 0.20)],
      ['iron', 'edge', 'iron', 'glow', 'glow', 'iron', 'edge', 'iron'], 8, phase=math.pi / 8, smooth=False)

# shaft: octagonal taper with two forged bands and a flared neck under the head
zs0, zs1 = zc + 0.20, z_head - R * 0.80
def lerp_r(z):
    return SHAFT_R0 + (SHAFT_R1 - SHAFT_R0) * (z - zs0) / (zs1 - zs0)
zb1, zb2 = zs0 + (zs1 - zs0) * 0.36, zs0 + (zs1 - zs0) * 0.70
prof = [(SHAFT_R0, zs0)]; cl = []
for zb in (zb1, zb2):
    r = lerp_r(zb)
    prof += [(r, zb - 0.07), (r + 0.045, zb - 0.045), (r + 0.045, zb + 0.045), (r, zb + 0.07)]
    cl += ['iron', 'edge', 'blackiron', 'edge']
prof += [(SHAFT_R1, zs1 - 0.10), (SHAFT_R1 + 0.10, zs1 - 0.02), (R * 0.62, zs1 + 0.04)]
cl += ['iron', 'iron', 'edge']
sweep(prof, cl, 8, phase=math.pi / 8, smooth=False)

# head: sphere in quarters (4 lunes x 2 hemispheres alternate black iron / void crystal), faceted crystal
NU, NV = 20, 8
hc = Vector((0, 0, z_head))
verts = [[None] * NU for _ in range(NV + 1)]
for j in range(NV + 1):
    th = math.pi * j / NV
    for i in range(NU):
        ph = 2 * math.pi * i / NU
        verts[j][i] = bm.verts.new(hc + Vector((R * math.sin(th) * math.cos(ph), R * math.sin(th) * math.sin(ph),
                                               -R * math.cos(th))))
for j in range(NV):
    for i in range(NU):
        q = [verts[j][i], verts[j][(i + 1) % NU], verts[j + 1][(i + 1) % NU], verts[j + 1][i]]
        q = list(dict.fromkeys(q))
        if len(q) < 3:
            continue
        try:
            f = bm.faces.new(q)
        except ValueError:
            continue
        lune = int(((i + 0.5) / NU) * 4) % 4          # quarter around the axis (bands sit on 0, 90, 180, 270 deg)
        hemi = 0 if j < NV / 2 else 1
        crystal = (lune + hemi) % 2 == 0
        f.material_index = CELL['crystal' if crystal else 'blackiron']
        f.smooth = not crystal                          # crystal lunes stay faceted, iron lunes smooth
# three raised bands on the quarter lines: equator (around Z) and two meridians (around X and Y)
band(R, 0.13, 0.045, 20, Matrix.Translation(hc))
band(R, 0.11, 0.04, 20, basis((1, 0, 0), hc))
band(R, 0.11, 0.04, 20, basis((0, 1, 0), hc))
# eight studs where the bands cross the 45-deg lines on the equator, pointing out
for k in range(4):
    a = math.pi / 4 + k * math.pi / 2
    d = Vector((math.cos(a), math.sin(a), 0))
    sweep([(0.075, 0.0), (0.075, 0.03), (0.0, 0.10)], ['edge', 'iron'], 4, basis(d, hc + d * (R + 0.02)),
          phase=math.pi / 4, smooth=False)
# spike: four-sided, bevelled base collar
zt = z_head + R * 0.92
sweep([(R * 0.36, zt - 0.02), (0.15, zt + 0.06), (0.13, zt + 0.10), (0.11, zt + 0.12), (0.0, LEN)],
      ['iron', 'edge', 'glow', 'iron'], 4, phase=math.pi / 4, smooth=False)
# bottom of the head: a short iron neck cup closes it to the shaft
sweep([(0.0, z_head - R * 1.0), (R * 0.45, z_head - R * 0.88), (R * 0.62, zs1 + 0.04)],
      ['iron', 'edge'], 8, phase=math.pi / 8, smooth=False)

bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

# bevel hard edges (> 40 deg), keep cells
hard = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(55)]
if hard:
    bmesh.ops.bevel(bm, geom=hard, offset=BEVEL, segments=1, affect='EDGES', profile=0.5, clamp_overlap=True)

# palette UVs: every face samples exactly one cell centre
uvl = bm.loops.layers.uv.new('PaletteUV')
for f in bm.faces:
    u = (f.material_index + 0.5) / NC
    for l in f.loops:
        l[uvl].uv = (u, 0.5)

# frame: +Z -> +X (ball at +X), origin = middle of tip .. grip end (z = LEN/2)
bm.transform(Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Translation((0, 0, -LEN / 2)))
me = bpy.data.meshes.new('TankRodV3'); bm.to_mesh(me); bm.free()
for p in me.polygons:
    p.material_index = 0
ob = bpy.data.objects.new('TankRodV3', me)
for o in list(bpy.data.objects):
    if o is not ob:
        bpy.data.objects.remove(o)
bpy.context.scene.collection.objects.link(ob)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
# sharp edges by angle -> split normals (FBX keeps them)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.mark_sharp(clear=True); bpy.ops.object.mode_set(mode='OBJECT')
es = ob.modifiers.new('split', 'EDGE_SPLIT'); es.split_angle = math.radians(32); es.use_edge_sharp = False
bpy.ops.object.modifier_apply(modifier='split')

# ---- textures: Color / Metalness / Roughness / Emissive mask (NC cells x 1, 64 px per cell, 16 px tall) ------------
W, H, CW = NC * 64, 16, 64
def write_png(name, fn):
    img = bpy.data.images.new(name, W, H, alpha=False)
    px = []
    for y in range(H):
        for x in range(W):
            px += fn(PAL[min(x // CW, len(PAL) - 1)]) + [1.0]
    img.pixels = px
    path = os.path.join(OUT, name + '.png'); img.filepath_raw = path; img.file_format = 'PNG'; img.save()
    return img, path
col_img, _ = write_png('tank_rod_v3_color', lambda p: [int(p[1][i:i + 2], 16) / 255 for i in (0, 2, 4)])
col_img.colorspace_settings.name = 'sRGB'
write_png('tank_rod_v3_metalness', lambda p: [p[2]] * 3)
write_png('tank_rod_v3_roughness', lambda p: [p[3]] * 3)
write_png('tank_rod_v3_emissive_mask', lambda p: [p[4]] * 3)

mat = bpy.data.materials.new('M_TankRodV3'); mat.use_nodes = True
nt = mat.node_tree; bsdf = nt.nodes['Principled BSDF']
t = nt.nodes.new('ShaderNodeTexImage'); t.image = col_img; t.interpolation = 'Closest'
nt.links.new(t.outputs['Color'], bsdf.inputs['Base Color'])
bsdf.inputs['Metallic'].default_value = 0.7; bsdf.inputs['Roughness'].default_value = 0.35
me.materials.clear(); me.materials.append(mat)

# ---- export -----------------------------------------------------------------------------------------------------------
xs = [v.co for v in me.vertices]
mn = [min(v[i] for v in xs) for i in range(3)]; mx = [max(v[i] for v in xs) for i in range(3)]
grip_c = -LEN / 2 + z_grip0 + GRIP_LEN / 2
head_c = -LEN / 2 + z_head
bounds = dict(size=[mx[0] - mn[0], mx[2] - mn[2], mx[1] - mn[1]],
              centre=[(mx[0] + mn[0]) / 2, (mx[2] + mn[2]) / 2, -(mx[1] + mn[1]) / 2],
              grip_centre_x=grip_c, ball_centre_x=head_c, ring_x=-LEN / 2 - 0.10,
              tris=sum(len(p.vertices) - 2 for p in me.polygons))
old = os.getcwd(); os.chdir('C:\\')
try:
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, 'char_tank_rod_v3.fbx'), use_selection=True,
                             object_types={'MESH'}, global_scale=1.0, apply_unit_scale=True,
                             apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y',
                             bake_space_transform=True, mesh_smooth_type='FACE', add_leaf_bones=False,
                             bake_anim=False, path_mode='COPY', embed_textures=True)
finally:
    os.chdir(old)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'char_tank_rod_v3.blend'))
json.dump({k: ([round(x, 4) for x in v] if isinstance(v, list) else (round(v, 4) if isinstance(v, float) else v))
           for k, v in bounds.items()}, open(os.path.join(OUT, 'char_tank_rod_v3_bounds.json'), 'w'), indent=1)
print('ROD ' + json.dumps(bounds))
