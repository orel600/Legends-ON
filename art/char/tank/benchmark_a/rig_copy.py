"""Tank Benchmark A rig copy (ARI 12-05): the production char_tank_rig.fbx with ONLY its UVs and texture swapped for the
benchmark ones (bones, weights, vertex order untouched; the production file is not modified).
blender -b --factory-startup -P rig_copy.py -- <char_tank_rig.fbx> <char_tank_static_benchA.fbx> <tank_color.png> <out.fbx>
The rig body was built from the same static (rig_run.py), face for face: the UVs move per (face, corner), checked by
the corner positions after fitting the two bounding boxes. Exported with rig_r15.py's own settings, then re-imported
and compared bone by bone against the original."""
import os
import sys

import bpy
from mathutils import Vector

rig_fbx, static_fbx, color, out = sys.argv[-4:]


def load(p):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=p, axis_forward='Z', axis_up='Y')
    return [o for o in bpy.data.objects if o not in before]


def bones_of(objs):
    arm = [o for o in objs if o.type == 'ARMATURE'][0]
    return {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local, b.matrix_local.copy()) for b in arm.data.bones}


bpy.ops.wm.read_homefile(use_empty=True)
robjs = load(rig_fbx)
body = max((o for o in robjs if o.type == 'MESH'), key=lambda o: len(o.data.polygons))
ref_bones = bones_of(robjs)
sobjs = load(static_fbx)
st = [o for o in sobjs if o.type == 'MESH'][0]
rm, sm = body.data, st.data
print('faces rig', len(rm.polygons), 'static', len(sm.polygons), 'verts', len(rm.vertices), len(sm.vertices))
assert len(rm.polygons) == len(sm.polygons)


def wv(o):
    M = o.matrix_world; return [M @ v.co for v in o.data.vertices]


rv, sv = wv(body), wv(st)
bb = lambda vs: (Vector([min(v[i] for v in vs) for i in range(3)]), Vector([max(v[i] for v in vs) for i in range(3)]))
rlo, rhi = bb(rv); slo, shi = bb(sv)
nz = lambda v, lo, hi: Vector([(v[i] - lo[i]) / max(hi[i] - lo[i], 1e-9) for i in range(3)])
worst = 0.0
for rp, sp in zip(rm.polygons, sm.polygons):
    for a, b in zip(rp.loop_indices, sp.loop_indices):
        d = (nz(rv[rm.loops[a].vertex_index], rlo, rhi) - nz(sv[sm.loops[b].vertex_index], slo, shi)).length
        worst = max(worst, d)
print('worst corner offset (bbox-normalised)', round(worst, 4))
assert worst < 0.02, worst
suv = sm.uv_layers.active.data
lay = rm.uv_layers.active
for rp, sp in zip(rm.polygons, sm.polygons):
    for a, b in zip(rp.loop_indices, sp.loop_indices):
        lay.data[a].uv = suv[b].uv
img = bpy.data.images.load(color); img.name = 'char_tank_color_benchA'; img.pack()
for m in rm.materials:
    if m and m.node_tree:
        for n in m.node_tree.nodes:
            if n.type == 'TEX_IMAGE':
                n.image = img
for o in sobjs:
    bpy.data.objects.remove(o)
for o in bpy.data.objects:
    o.select_set(o in robjs)
bpy.context.view_layer.objects.active = body
old = os.getcwd(); os.chdir(os.path.dirname(out))
try:
    bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH', 'ARMATURE'},
                             global_scale=1.0, apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS',
                             axis_forward='Z', axis_up='Y', bake_space_transform=False,
                             mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False,
                             primary_bone_axis='Y', secondary_bone_axis='X', armature_nodetype='NULL',
                             bake_anim=False, path_mode='COPY', embed_textures=True)
finally:
    os.chdir(old)
bpy.ops.wm.read_homefile(use_empty=True)
new_bones = bones_of(load(out))
bd = max(max((ref_bones[n][0] - new_bones[n][0]).length, (ref_bones[n][1] - new_bones[n][1]).length) for n in ref_bones)
missing = set(ref_bones) - set(new_bones)
print('bones', len(new_bones), 'missing', missing, 'max head/tail drift', round(bd, 5))
assert not missing and bd < 1e-3
print('exported', out)
