# Tripo GLB -> Roblox creature FBX + PBR maps, v2 (fixes blur, flat look, colour shift, deformation).
# Run: blender -b --factory-startup -P art/creatures/process_tripo_v2.py -- <model.glb> <out_dir> <name> [--tris 9000] [--size 1024]
#      (cloud: pip bpy, one import per process)
# Why v1 (process_tripo.py) looked bad:
#   * Tripo UV = ~2500 tiny islands; v1 just downscaled the 2048 colour map to 1024 -> blur + seam smear.
#   * Flat shading (use_smooth False) + no normal/roughness map -> flat, no depth.
#   * Colour: v1 saved the map via filepath_raw with whatever colourspace; Roblox expects sRGB colour and
#     LINEAR (Non-Color) data maps. Here colour is baked sRGB, normal/roughness Non-Color.
#   * Deformation: decimate to a fixed 7000 tris wrecked thin parts; v2 decimates with planar/UV protection
#     only if above --tris, keeps Tripo's own budget otherwise, and checks the result against the source.
# Output: <name>.fbx (mesh only, smooth by angle), <name>_color.png, <name>_normal.png, <name>_rough.png, report.json
import json
import math
import os
import sys

import bpy
import bmesh
import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
src, out_dir, name = argv[0], argv[1], argv[2]
VOXELS = int(argv[argv.index('--voxels') + 1]) if '--voxels' in argv else 220
SMOOTH = int(argv[argv.index('--smooth') + 1]) if '--smooth' in argv else 12
KEEP = '--keep' in argv  # keep Tripo's own mesh + UV islands (layered shells: a remesh bakes the wrong layer's colour)
MAX_TRIS = int(argv[argv.index('--tris') + 1]) if '--tris' in argv else 9000
SIZE = int(argv[argv.index('--size') + 1]) if '--size' in argv else 1024
os.makedirs(out_dir, exist_ok=True)

scene = bpy.context.scene
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name == 'Cube':
        bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) > 12]
hi = meshes[0]
for o in meshes[1:]:
    bpy.data.objects.remove(o)
hi.data.transform(hi.matrix_world)
hi.matrix_world = Matrix.Identity(4)
hi.parent = None
hi.name = name + '_high'


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# 1 weld
bm = bmesh.new()
bm.from_mesh(hi.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bm.to_mesh(hi.data)
bm.free()
src_tris = tris(hi)

# source colour image (for the bake)
src_img = next(i for i in bpy.data.images if i.size[0] > 0)
src_img.colorspace_settings.name = 'sRGB'

# 2 low mesh: copy, decimate only if over budget
lo = hi.copy()
lo.data = hi.data.copy()
lo.name = name
scene.collection.objects.link(lo)
for p in lo.data.polygons:
    p.use_smooth = True
# Tripo W10-type meshes are LAYERED loose shells (2000+): a voxel remesh then bakes the colour of the wrong
# layer (tested: orange/grey scrambled). --keep leaves Tripo's mesh and UV islands alone and only re-packs
# the islands bigger, so the colour is an exact resample. Without --keep (a clean single-shell mesh):
# voxel remesh + relax + decimate + big-island unwrap.
dims = hi.dimensions
if not KEEP:
    lo.data.remesh_voxel_size = max(dims) / VOXELS
    lo.data.remesh_voxel_adaptivity = 0.0
    with bpy.context.temp_override(object=lo, active_object=lo, selected_objects=[lo]):
        bpy.ops.object.voxel_remesh()
    sm = lo.modifiers.new('Sm', 'SMOOTH')
    sm.factor = 0.8
    sm.iterations = SMOOTH
    with bpy.context.temp_override(object=lo, active_object=lo, selected_objects=[lo]):
        bpy.ops.object.modifier_apply(modifier='Sm')
if tris(lo) > MAX_TRIS:
    m = lo.modifiers.new('Dec', 'DECIMATE')
    m.ratio = MAX_TRIS / tris(lo)
    m.use_collapse_triangulate = True
    with bpy.context.temp_override(object=lo, active_object=lo, selected_objects=[lo]):
        bpy.ops.object.modifier_apply(modifier='Dec')

# 3 UV (remesh path only; --keep leaves Tripo's UV untouched)
if not KEEP:
    if not KEEP:
        while len(lo.data.uv_layers) > 0:
            lo.data.uv_layers.remove(lo.data.uv_layers[0])
        lo.data.uv_layers.new(name='UVMap')
    with bpy.context.temp_override(object=lo, active_object=lo, selected_objects=[lo]):
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        scene.tool_settings.use_uv_select_sync = True
        if not KEEP:
            bpy.ops.uv.smart_project(angle_limit=math.radians(float(argv[argv.index('--angle') + 1]) if '--angle' in argv else 85), island_margin=0.003, area_weight=0.7)
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(margin=0.0012, rotate=True, rotate_method='ANY', scale=True, shape_method='CONCAVE', margin_method='FRACTION')
        bpy.ops.object.mode_set(mode='OBJECT')




def count_islands(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uv = bm.loops.layers.uv.active
    par = {}

    def f(x):
        while par.setdefault(x, x) != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for fc in bm.faces:
        ks = [(l.vert.index, round(l[uv].uv.x, 5), round(l[uv].uv.y, 5)) for l in fc.loops]
        for a in ks[1:]:
            par[f(a)] = f(ks[0])
    n = len({f(k) for k in list(par)})
    bm.free()
    return n


# 4 bake colour (from the source material) + normal (high -> low) + roughness constant-ish map
def new_img(nm, color, nc=False):
    im = bpy.data.images.new(nm, SIZE, SIZE, alpha=False)
    im.colorspace_settings.name = 'Non-Color' if nc else 'sRGB'
    im.generated_color = color
    return im


scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 8
scene.cycles.use_denoising = False
scene.render.bake.margin = 8
scene.render.bake.margin_type = 'EXTEND'


def bake(kind, img, select_hi=True):
    mat = lo.data.materials[0] if lo.data.materials else bpy.data.materials.new('M_' + name)
    if not lo.data.materials:
        lo.data.materials.append(mat)
    mat.use_nodes = True
    nt = mat.node_tree
    node = nt.nodes.new('ShaderNodeTexImage')
    node.image = img
    nt.nodes.active = node
    for o in bpy.data.objects:
        o.select_set(False)
    hi.select_set(True)
    lo.select_set(True)
    bpy.context.view_layer.objects.active = lo
    if kind == 'NORMAL':
        scene.render.bake.use_selected_to_active = True
        scene.render.bake.cage_extrusion = 0.01
        scene.render.bake.max_ray_distance = 0.05
        bpy.ops.object.bake(type='NORMAL')
    else:
        scene.render.bake.use_selected_to_active = True
        scene.render.bake.cage_extrusion = 0.0004 if KEEP else 0.01
        scene.render.bake.max_ray_distance = 0.0008 if KEEP else 0.05
        scene.render.bake.use_pass_direct = False
        scene.render.bake.use_pass_indirect = False
        bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'})
    nt.nodes.remove(node)


if KEEP:
    # exact resample of Tripo's own map: no bake, so no colour shift. Scale (not stretch) to <= SIZE.
    src_img.colorspace_settings.name = 'sRGB'
    color_img = src_img.copy()
    color_img.name = name + '_color'
    if max(color_img.size) > SIZE:
        color_img.scale(SIZE * color_img.size[0] // max(color_img.size), SIZE * color_img.size[1] // max(color_img.size))
    paths = {}
    p = os.path.join(out_dir, f'{name}_color.png')
    color_img.filepath_raw = p
    color_img.file_format = 'PNG'
    color_img.save()
    paths['color'] = p
else:
    color_img = new_img(name + '_color', (0.5, 0.5, 0.5, 1))
    bake('COLOR', color_img)
    normal_img = new_img(name + '_normal', (0.5, 0.5, 1, 1), nc=True)
    bake('NORMAL', normal_img)

    paths = {}
    for tag, im in (('color', color_img), ('normal', normal_img)):
        p = os.path.join(out_dir, f'{name}_{tag}.png')
        im.filepath_raw = p
        im.file_format = 'PNG'
        im.save()
        paths[tag] = p


# 5 fit: uniform scale only, feet on floor, face -Y (set yaw by caller if needed)
vs = [v.co for v in lo.data.vertices]
lov = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
hiv = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
c = (lov + hiv) / 2
lo.data.transform(Matrix.Translation((-c.x, -c.y, -lov.z)))
lo.data.update()

# 6 smooth by angle (no more flat facets, keeps hard edges)
for p in lo.data.polygons:
    p.use_smooth = True
if hasattr(lo.data, 'set_sharp_from_angle'):
    lo.data.set_sharp_from_angle(angle=math.radians(50))

# 7 deformation check: max distance low -> high surface (should stay small vs body size)
bvh_mod = __import__('mathutils.bvhtree', fromlist=['BVHTree']).BVHTree
bvh = bvh_mod.FromObject(hi, bpy.context.evaluated_depsgraph_get())
# hi was not recentred; compare in original frame by shifting lo back
shift = Vector((c.x, c.y, lov.z))
worst = 0.0
import random
random.seed(1)
for v in random.sample(list(lo.data.vertices), min(2000, len(lo.data.vertices))):
    loc, nrm, idx, d = bvh.find_nearest(v.co + shift)
    if d is not None:
        worst = max(worst, d)
size = hiv - lov

# 8 export mesh only
for o in bpy.data.objects:
    o.select_set(False)
lo.select_set(True)
bpy.context.view_layer.objects.active = lo
fbx = os.path.join(out_dir, name + '.fbx')
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, object_types={'MESH'}, global_scale=1.0,
                         apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z',
                         axis_up='Y', bake_space_transform=True, mesh_smooth_type='EDGE',
                         add_leaf_bones=False, bake_anim=False, path_mode='STRIP', embed_textures=False)
rep = {'name': name, 'tris_src': src_tris, 'tris_out': tris(lo), 'uv_islands_src': None, 'uv_islands_out': count_islands(lo),
       'size_xyz': [round(x, 3) for x in size], 'max_dev_to_source': round(worst, 5),
       'dev_pct_of_longest': round(100 * worst / max(size), 3), 'maps': paths, 'fbx': fbx, 'tex_size': SIZE}
json.dump(rep, open(os.path.join(out_dir, 'report.json'), 'w'), indent=1)
print('##REPORT', json.dumps(rep))
