# Write the Benchmark A static body: the ORIGINAL static mesh (same verts, order, transforms) with the clean UVs as its
# only UV map and the benchmark colour map embedded. ARI re-runs rig_run.py on it (bones/weights deterministic).
import bpy, sys, os
orig, reuv_blend, color, out_fbx = sys.argv[-4:]
bpy.ops.wm.read_homefile(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'
bpy.ops.import_scene.fbx(filepath=orig, axis_forward='Z', axis_up='Y')
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]; me = ob.data
with bpy.data.libraries.load(reuv_blend) as (src, dst):
    dst.meshes = [n for n in src.meshes if n.startswith('WarriorBody')]
rm = dst.meshes[0]
assert len(rm.loops) == len(me.loops) and len(rm.polygons) == len(me.polygons), (len(rm.loops), len(me.loops))
# loop order check: polygon vertex indices identical
assert all(tuple(a.vertices) == tuple(b.vertices) for a, b in zip(rm.polygons, me.polygons))
src_uv = rm.uv_layers['UVClean'].data
old = me.uv_layers[0]; old_name = old.name
nu = me.uv_layers.new(name='tmp')
for i, d in enumerate(nu.data): d.uv = src_uv[i].uv
me.uv_layers.remove(me.uv_layers[old_name]); me.uv_layers['tmp'].name = 'UVMap'
img = bpy.data.images.load(color); img.name = 'char_warrior_color'; img.pack()
m = me.materials[0]; nt = m.node_tree
for n in nt.nodes:
    if n.type == 'TEX_IMAGE': n.image = img
for o in list(bpy.data.objects):
    if o is not ob and o.name != ob.name: bpy.data.objects.remove(o)
ob.select_set(True); bpy.context.view_layer.objects.active = ob
old_cwd = os.getcwd(); os.chdir(os.path.dirname(out_fbx))
try:
    bpy.ops.export_scene.fbx(filepath=out_fbx, use_selection=True, object_types={'MESH'}, global_scale=1.0,
                             apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z',
                             axis_up='Y', bake_space_transform=True, mesh_smooth_type='FACE',
                             use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False,
                             path_mode='COPY', embed_textures=True)
finally:
    os.chdir(old_cwd)
print('exported', out_fbx)
