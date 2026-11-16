# Clean up one Tripo player-character body (static, body only) for Roblox, in a fresh UNSAVED Blender session:
# weld, decimate to <= MAX_TRIS, face Blender -Y (= Roblox -Z), scale so the body is HEIGHT studs tall, origin at the
# feet centre, real <= 1024 px texture embedded, path-clean FBX (then run art/char/tank/fbx_strip_paths.py).
# Source GLB must be inside the project: art/char/<role>/src/model.glb (untracked).
import math
import os
import bmesh
import bpy
from mathutils import Matrix

ST = 0.28
MAX_TRIS = 8000
HEIGHT = 5.5


def run(root, role, yaw_deg=-90.0):
    src = os.path.join(root, 'art', 'char', role, 'src', 'model.glb')
    out_dir = os.path.join(root, 'assets', 'char', role); os.makedirs(out_dir, exist_ok=True)
    out_fbx = os.path.join(out_dir, f'char_{role}_static.fbx')
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.ops.import_scene.gltf(filepath=src)
    ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    for o in list(bpy.data.objects):
        if o is not ob:
            bpy.data.objects.remove(o)
    ob.data.transform(ob.matrix_world); ob.matrix_world = Matrix.Identity(4)
    ob.name = ob.data.name = f'{role.capitalize()}Body'
    tris0 = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bm.to_mesh(ob.data); bm.free()
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > MAX_TRIS:
        m = ob.modifiers.new('Dec', 'DECIMATE'); m.ratio = MAX_TRIS / tris * 0.97; m.use_collapse_triangulate = True
        with bpy.context.temp_override(object=ob, active_object=ob):
            bpy.ops.object.modifier_apply(modifier='Dec')
    ob.data.transform(Matrix.Rotation(math.radians(yaw_deg), 4, 'Z'))
    vs = [v.co for v in ob.data.vertices]
    zmin = min(v.z for v in vs); zmax = max(v.z for v in vs)
    s = HEIGHT * ST / (zmax - zmin)
    feet = [v for v in vs if v.z < zmin + 0.05 * (zmax - zmin)]
    cx = (min(v.x for v in feet) + max(v.x for v in feet)) / 2; cy = (min(v.y for v in feet) + max(v.y for v in feet)) / 2
    ob.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-cx, -cy, -zmin)))
    for p in ob.data.polygons:
        p.use_smooth = False
    imgs = [n.image for mt in ob.data.materials if mt and mt.node_tree for n in mt.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image]
    for img in imgs:
        if max(img.size) > 1024:
            img.scale(1024, 1024)
        p = os.path.join(os.path.dirname(src), 'color_1024.png')
        img.filepath_raw = p; img.file_format = 'PNG'; img.save()
        ni = bpy.data.images.load(p, check_existing=False); ni.pack(); ni.name = f'char_{role}_color'
        ni.filepath = f'char_{role}_color.png'
        for ipf in ni.packed_files:
            ipf.filepath = ni.filepath
        for mt in ob.data.materials:
            for n in mt.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and n.image == img:
                    n.image = ni
    win = bpy.context.window_manager.windows[0]
    for x in bpy.context.scene.objects:
        x.select_set(False)
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    old = os.getcwd(); os.chdir('C:\\')
    try:
        with bpy.context.temp_override(window=win, selected_objects=[ob], active_object=ob):
            bpy.ops.export_scene.fbx(filepath=out_fbx, use_selection=True, object_types={'MESH'}, global_scale=1.0,
                                     apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z',
                                     axis_up='Y', bake_space_transform=True, mesh_smooth_type='FACE',
                                     use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False,
                                     path_mode='COPY', embed_textures=True)
    finally:
        os.chdir(old)
    return {'fbx': os.path.relpath(out_fbx, root), 'object': ob.name, 'tris_in': tris0,
            'tris_out': sum(len(p.vertices) - 2 for p in ob.data.polygons),
            'size_studs_WxHxD': (round(ob.dimensions.x / ST, 2), round(ob.dimensions.z / ST, 2), round(ob.dimensions.y / ST, 2))}
