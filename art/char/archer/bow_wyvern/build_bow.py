# Bow C 'Wyvern' (Orel's pick 4.12): same pipeline as bow_wildwatch/build_bow.py; bow.js VARIANTS.C (angular wing limbs,
# three steel feathers per limb, hooked tips). Nocks = pts[3] = (y +-2.12, z -1.12): the string sits 1.12 studs behind
# the grip (a real brace height), tips at y +-2.5. Trim #C8D0E0 m.9 r.28, core r.36 (bow.js v3).
# Archer bow "Wildwatch Talon" (ARI 4.12.2026): replaces the bow Orel rejected. Source: the class preview's code-built
# bow (art/vfx/class-preview-3d/bow.js on claude/project-thread-lowcoy), exported as src/Bow_C_Wyvern.obj.
# This script cleans it, gives it a palette UV atlas + PBR maps, renders a proof next to the preview and exports the
# Roblox mesh. Run: blender -b --factory-startup -P art/char/archer/bow_wildwatch/build_bow.py -- <repo>
# Frame (= the preview's and the game's): grip at the origin, limbs along +Y / -Y (string nocks at y = +-1.36),
# +Z toward the target, holder units = studs (the archer rig is ~5.5 tall).
# Materials (bow.js): core #14161D metal .55 rough .38 | trim #C3CBDC metal .85 rough .30 |
#   glow #0B1030 metal .2 rough .4, emissive #3F6BFF (the set colour drives it) | grip wrap #241A14 rough .9.
# Export note: with axis_forward Z / axis_up Y, Roblox shows a Blender mesh turned 180 deg about up (the Tank rod: its
# ball came in at -X), so the mesh is turned 180 deg about Blender Z before export and lands in Roblox in the OBJ frame.
import json
import math
import os
import struct
import sys
import zlib

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO = sys.argv[sys.argv.index('--') + 1]
PROOF = sys.argv[sys.argv.index('--') + 2] if len(sys.argv) > sys.argv.index('--') + 2 else None
HERE = os.path.join(REPO, 'art', 'char', 'archer', 'bow_wyvern')
OUT = os.path.join(REPO, 'assets', 'char', 'archer', 'bow_wyvern')
os.makedirs(OUT, exist_ok=True)
SIZE = 256
ORDER = ['BowCore', 'BowTrim', 'BowGlow', 'BowWrap']
MATS = {   # name: (sRGB hex, metalness, roughness, emissive mask, quadrant centre uv (Blender, v up))
    'BowCore': ('#14161D', 0.55, 0.36, 0, (0.25, 0.75)),
    'BowTrim': ('#C8D0E0', 0.90, 0.28, 0, (0.75, 0.75)),
    'BowGlow': ('#0B1030', 0.20, 0.40, 255, (0.25, 0.25)),
    'BowWrap': ('#241A14', 0.00, 0.90, 0, (0.75, 0.25)),
}
EMISSIVE = '#3F6BFF'


def hexrgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def lin(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def png(path, w, h, pixel):
    raw = b''.join(b'\x00' + b''.join(bytes(pixel(x, y)) for x in range(w)) for y in range(h))
    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
                           + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


def quad(x, y):   # PNG pixel (y = 0 top) -> material (Blender uv v = 1 - y)
    u, v = (x + 0.5) / SIZE, 1 - (y + 0.5) / SIZE
    for n, m in MATS.items():
        cu, cv = m[4]
        if abs(u - cu) < 0.25 and abs(v - cv) < 0.25:
            return n
    return 'BowCore'


# ------------------------------------------------------------------ maps (sRGB colour, linear-ish greyscale masks)
g = lambda v: (v, v, v)
png(os.path.join(OUT, 'bow_color.png'), SIZE, SIZE, lambda x, y: hexrgb(MATS[quad(x, y)][0]))
png(os.path.join(OUT, 'bow_metalness.png'), SIZE, SIZE, lambda x, y: g(round(MATS[quad(x, y)][1] * 255)))
png(os.path.join(OUT, 'bow_roughness.png'), SIZE, SIZE, lambda x, y: g(round(MATS[quad(x, y)][2] * 255)))
png(os.path.join(OUT, 'bow_emissive_mask.png'), SIZE, SIZE, lambda x, y: g(MATS[quad(x, y)][3]))

# ------------------------------------------------------------------ import + clean
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bpy.ops.wm.obj_import(filepath=os.path.join(HERE, 'src', 'Bow_C_Wyvern.obj'), forward_axis='NEGATIVE_Z', up_axis='Y')
objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
raw_tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)
mats = {}
for n in ORDER:
    m = bpy.data.materials.new('P_' + n); m.use_nodes = True
    bsdf = m.node_tree.nodes['Principled BSDF']; c = hexrgb(MATS[n][0])
    bsdf.inputs['Base Color'].default_value = (*[lin(v) for v in c], 1)
    bsdf.inputs['Metallic'].default_value = MATS[n][1]; bsdf.inputs['Roughness'].default_value = MATS[n][2]
    if MATS[n][3]:
        e = hexrgb(EMISSIVE)
        bsdf.inputs['Emission Color'].default_value = (*[lin(v) for v in e], 1)
        bsdf.inputs['Emission Strength'].default_value = 1.2
    mats[n] = m
bm = bmesh.new()
for o in objs:
    me = o.data
    names = [(m.name.split('.')[0] if m else 'BowWrap') for m in me.materials]
    names = [n if n in MATS else 'BowWrap' for n in names] or ['BowWrap']
    b2 = bmesh.new(); b2.from_mesh(me); b2.transform(o.matrix_world)
    for f in b2.faces:
        f.material_index = ORDER.index(names[min(f.material_index, len(names) - 1)])
    bmesh.ops.remove_doubles(b2, verts=b2.verts, dist=1e-4)
    bmesh.ops.dissolve_degenerate(b2, edges=b2.edges, dist=1e-5)
    bmesh.ops.recalc_face_normals(b2, faces=b2.faces)
    tmp = bpy.data.meshes.new('tmp'); b2.to_mesh(tmp); b2.free()
    bm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
for o in objs:
    bpy.data.objects.remove(o)
bmesh.ops.triangulate(bm, faces=bm.faces[:])
me = bpy.data.meshes.new('Bow_C_Wyvern'); bm.to_mesh(me); bm.free()
for n in ORDER:
    me.materials.append(mats[n])
uv = me.uv_layers.new(name='PaletteUV')
for p in me.polygons:
    cu, cv = MATS[ORDER[p.material_index]][4]
    for li in p.loop_indices:
        uv.data[li].uv = (cu, cv)
    p.use_smooth = False
ob = bpy.data.objects.new('Bow_C_Wyvern', me); bpy.context.scene.collection.objects.link(ob)
tris = len(me.polygons)

# bounds in the OBJ / Roblox frame: Blender (x, y, z) = OBJ (x, -z, y)
vs = [v.co for v in me.vertices]
lo = [min(v[i] for v in vs) for i in range(3)]; hi = [max(v[i] for v in vs) for i in range(3)]
rb_lo = (lo[0], lo[2], -hi[1]); rb_hi = (hi[0], hi[2], -lo[1])
bounds = dict(size=[round(rb_hi[i] - rb_lo[i], 4) for i in range(3)],
              centre=[round((rb_hi[i] + rb_lo[i]) / 2, 4) for i in range(3)],
              nock_top=[0.0, 2.12, -1.12], nock_bot=[0.0, -2.12, -1.12],
              tris=tris, raw_tris=raw_tris)
json.dump(bounds, open(os.path.join(OUT, 'bow_bounds.json'), 'w', encoding='utf-8'), indent=1)

# ------------------------------------------------------------------ proof renders (same 3 views as bow_preview.png)
if PROOF:
    # the string (proof only, not exported): nock to nock; Blender (x, y, z) = OBJ (x, -z, y)
    cu = bpy.data.curves.new('String', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = 0.012
    sp = cu.splines.new('POLY'); sp.points.add(1)
    for pt, n in zip(sp.points, (bounds['nock_top'], bounds['nock_bot'])):
        pt.co = (n[0], -n[2], n[1], 1)
    sm = bpy.data.materials.new('StringMat'); sm.use_nodes = True
    sm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.8, 0.8, 0.85, 1); cu.materials.append(sm)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('String', cu))
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'; sc.render.resolution_x, sc.render.resolution_y = 400, 600
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.0025, 0.003, 0.005, 1)
    for i, (rot, en) in enumerate((((50, 0, -30), 3.0), ((60, 0, 150), 1.5))):
        s = bpy.data.objects.new('Sun%d' % i, bpy.data.lights.new('Sun%d' % i, 'SUN')); sc.collection.objects.link(s)
        s.data.energy = en; s.rotation_euler = [math.radians(a) for a in rot]
    cam = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 6.2
    paths = []
    # front (looking from the target, -Y in Blender = +Z in OBJ), side (from +X), three-quarter
    for name, d in (('front', Vector((0, -1, 0))), ('side', Vector((-1, 0, 0))), ('q34', Vector((-0.7, -0.7, 0.15)))):
        cam.location = d.normalized() * 8
        cam.rotation_euler = (-cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(PROOF, 'bow_%s.png' % name)
        bpy.ops.render.render(write_still=True); paths.append(sc.render.filepath)
    bounds['proof'] = paths

# ------------------------------------------------------------------ export (turned 180 deg about up, see the note)
ob.data.transform(Matrix.Rotation(math.pi, 4, 'Z'))
for x in bpy.context.scene.objects:
    x.select_set(False)
ob.select_set(True); bpy.context.view_layer.objects.active = ob
old = os.getcwd(); os.chdir('C:\\')
try:
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, 'Bow_C_Wyvern.fbx'), use_selection=True,
                             object_types={'MESH'}, global_scale=1.0, apply_unit_scale=True,
                             apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z', axis_up='Y',
                             bake_space_transform=True, mesh_smooth_type='FACE', add_leaf_bones=False, bake_anim=False,
                             path_mode='STRIP')
finally:
    os.chdir(old)
ob.data.transform(Matrix.Rotation(math.pi, 4, 'Z'))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, 'bow_wyvern.blend'), copy=True)
print('BOW ' + json.dumps(bounds))
