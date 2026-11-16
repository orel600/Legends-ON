# Clean up one Tripo creature GLB for Roblox, in a fresh UNSAVED Blender session (path-clean FBX):
#   weld Tripo's split vertices, decimate to <= MAX_TRIS, rotate so the creature faces Blender -Y (= Roblox -Z),
#   scale uniformly to FIT its WaveConfig BodySize, origin at the feet (flyers: body centre), texture <= 1024 px
#   embedded. Then run fbx_strip_paths.py on the FBX.
# The GLB must already be copied into art/creatures/src/<name>/model.glb (inside the project folder).
import math
import os
import bmesh
import bpy
from mathutils import Matrix, Vector

ST = 0.28
MAX_TRIS = 7000


def run(root, name, wave, body_size, yaw_deg=0.0, origin='feet', fit='xyz', export=True):
    src = os.path.join(root, 'art', 'creatures', 'src', name, 'model.glb')
    out_fbx = os.path.join(root, 'assets', 'creatures', f'{wave.lower()}_{name.split("_", 1)[1]}.fbx')
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.ops.import_scene.gltf(filepath=src)
    obs = [o for o in bpy.data.objects if o.type == 'MESH']
    # one mesh (Tripo gives one); apply its transform into the mesh
    ob = obs[0]
    for o in bpy.data.objects:
        if o.type != 'MESH':
            bpy.data.objects.remove(o)
    ob.data.transform(ob.matrix_world); ob.matrix_world = Matrix.Identity(4); ob.parent = None
    ob.name = ob.data.name = f'{wave.upper()}_{name.split("_", 1)[1].capitalize()}'
    tris0 = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(ob.data); bm.free()
    # decimate if needed (collapse keeps UVs)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > MAX_TRIS:
        m = ob.modifiers.new('Dec', 'DECIMATE'); m.ratio = MAX_TRIS / tris * 0.97; m.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = ob
        with bpy.context.temp_override(object=ob, active_object=ob):
            bpy.ops.object.modifier_apply(modifier='Dec')
    # orientation: yaw so the creature faces -Y
    ob.data.transform(Matrix.Rotation(math.radians(yaw_deg), 4, 'Z'))
    vs = [v.co for v in ob.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    size = hi - lo
    bw, bh, bl = body_size
    s = min(bw * ST / size.x, bl * ST / size.y, bh * ST / size.z) if fit == 'xyz' else \
        min(bw * ST / size.x, bl * ST / size.y)      # 'xy': flyers, BodySize height is only the hitbox thickness
    c = (lo + hi) / 2
    oz = lo.z if origin == 'feet' else c.z
    ob.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-c.x, -c.y, -oz)))
    for p in ob.data.polygons:
        p.use_smooth = False
    # texture <= 1024, packed (embedded on export)
    imgs = [n.image for mat in ob.data.materials if mat and mat.node_tree for n in mat.node_tree.nodes
            if n.type == 'TEX_IMAGE' and n.image]
    new_imgs = []
    for img in imgs:
        # write a real <=1024 px copy into the (untracked) src folder and embed THAT (scaling a packed image
        # does not replace its packed bytes)
        if max(img.size) > 1024:
            img.scale(1024, 1024)
        p = os.path.join(os.path.dirname(src), 'color_1024.png')
        img.filepath_raw = p; img.file_format = 'PNG'; img.save()
        ni = bpy.data.images.load(p, check_existing=False); ni.pack(); ni.name = f'{ob.name}_color'
        ni.filepath = f'{ob.name}_color.png'
        for ipf in ni.packed_files:
            ipf.filepath = ni.filepath
        for mat in ob.data.materials:
            if mat and mat.node_tree:
                for n in mat.node_tree.nodes:
                    if n.type == 'TEX_IMAGE' and n.image == img:
                        n.image = ni
        new_imgs.append(ni)
    imgs = new_imgs
    if not export:
        return {'fbx': os.path.basename(out_fbx), 'object': ob.name, 'path': out_fbx}
    win = bpy.context.window_manager.windows[0]
    for x in bpy.context.view_layer.objects:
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
    return {'fbx': os.path.basename(out_fbx), 'object': ob.name, 'tris_in': tris0,
            'tris_out': sum(len(p.vertices) - 2 for p in ob.data.polygons),
            'size_studs_WxHxL': (round(ob.dimensions.x / ST, 2), round(ob.dimensions.z / ST, 2), round(ob.dimensions.y / ST, 2)),
            'textures': [(i.name, tuple(i.size)) for i in imgs]}
