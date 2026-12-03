# Game export of the FINAL REV D3 tank armour (Claude set) - run in Blender on tank_armor_fit_revD3.blend (after
# exec of fit_armor.py). Writes assets/char/tank/armor_claude/:
#   Set_Claude_<Region>.fbx  - one FBX per region; L/R pieces are separate meshes in the same file
#   Set_Claude_palette.png   - 1 shared palette texture (the set's 5 flat colours): one material per piece
#   Set_Claude_mounts.json   - region -> bone, joint pivot (rig space, Roblox frame), cap follow rule, tris
# Frame: Roblox/FBX (Y up, front -Z, wearer's left -X), studs, rig space = the tank rig at rest, hips at 0,0,0.
# Each piece: the region's visible meshes (hidden hoops stay out) joined, modifiers applied (bevel + WEIGHTED
# NORMALS baked into custom normals), object origin at its joint, colours -> palette UVs.
import json
import os
import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = ROOT + r"\assets\char\tank\armor_claude"
REGION_BONE_X = dict(REGION_BONE); REGION_BONE_X['ShoulderCap_L'] = 'UpperTorso'; REGION_BONE_X['ShoulderCap_R'] = 'UpperTorso'
JOINT_BONE = {   # pivot = this bone's HEAD (the joint the piece hinges at)
    'Chest': 'UpperTorso', 'Back': 'UpperTorso', 'Hip': 'LowerTorso', 'Thigh': 'UpperLeg', 'Knee': 'LowerLeg',
    'Shin': 'LowerLeg', 'Boot': 'Foot', 'Shoulder': 'UpperArm', 'ShoulderCap': 'UpperArm', 'Forearm': 'LowerArm'}
PALETTE = ['plate_black', 'plate_violet_deep', 'plate_violet', 'glow_cyan', 'plate_gunmetal']


def to_roblox(v):
    return [round(-v.x, 4), round(v.z, 4), round(v.y, 4)]


def lin2srgb(c):
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def palette_image():
    W = 8 * len(PALETTE); H = 8
    img = bpy.data.images.get('Set_Claude_palette') or bpy.data.images.new('Set_Claude_palette', W, H, alpha=False)
    px = [0.0] * (W * H * 4)
    for i, mn in enumerate(PALETTE):
        m = bpy.data.materials.get(mn); bs = m.node_tree.nodes.get('Principled BSDF') if m and m.node_tree else None
        col = list(bs.inputs['Base Color'].default_value)[:3] if bs else list(m.diffuse_color)[:3]
        if mn == 'glow_cyan':
            col = [min(1.0, c * 1.6) for c in col]      # glow reads bright on the palette (real glow = Neon/VFX)
        for y in range(H):
            for x in range(i * 8, i * 8 + 8):
                k = (y * W + x) * 4; px[k:k + 4] = [lin2srgb(col[0]), lin2srgb(col[1]), lin2srgb(col[2]), 1.0]
    img.pixels = px; img.filepath_raw = os.path.join(OUT, 'Set_Claude_palette.png'); img.file_format = 'PNG'; img.save()
    return img


def palette_material(img):
    m = bpy.data.materials.get('Set_Claude_Mat') or bpy.data.materials.new('Set_Claude_Mat')
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img; tex.interpolation = 'Closest'
    bs = nt.nodes.new('ShaderNodeBsdfPrincipled'); out = nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(tex.outputs['Color'], bs.inputs['Base Color']); nt.links.new(bs.outputs[0], out.inputs[0])
    return m


def build_piece(region, mat):
    """joined, modifier-applied, rig-space mesh object for one region; origin at its joint. No bmesh round trip:
    the custom (weighted) normals from the evaluated meshes must survive, so UVs are set on mesh data and the
    parts are joined with the operator"""
    rig = bpy.data.objects['R15Rig']; root = bpy.data.objects[region]
    side = 'Left' if region.endswith('_L') else ('Right' if region.endswith('_R') else '')
    base = region.split('_')[0]; jb = JOINT_BONE[base]; jb = jb if jb in ('UpperTorso', 'LowerTorso') else side + jb
    J = rig.matrix_world @ rig.data.bones[jb].head_local
    dg = bpy.context.evaluated_depsgraph_get(); parts = []
    for o in [x for x in root.children_recursive if x.type == 'MESH' and not x.get('dropped_revC')]:
        ev = o.evaluated_get(dg); me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
        me.transform(Matrix.Translation(-J) @ o.matrix_world)
        cells = []
        for sl in o.material_slots:
            n = (sl.material.name if sl.material else 'plate_black').split('.')[0]
            cells.append(PALETTE.index(n) if n in PALETTE else 0)
        if not me.uv_layers:
            me.uv_layers.new(name='UVMap')
        uv = me.uv_layers.active.data
        for poly in me.polygons:
            cell = cells[poly.material_index] if poly.material_index < len(cells) else 0
            u = (cell * 8 + 4) / (8 * len(PALETTE))
            for li in poly.loop_indices:
                uv[li].uv = (u, 0.5)
            poly.material_index = 0
        me.materials.clear(); me.materials.append(mat)
        po = bpy.data.objects.new('tmp_' + o.name, me); bpy.context.scene.collection.objects.link(po); parts.append(po)
    win = bpy.context.window_manager.windows[0]
    for x in bpy.context.scene.objects:
        x.select_set(False)
    for x in parts:
        x.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    with bpy.context.temp_override(window=win, active_object=parts[0], selected_editable_objects=parts, selected_objects=parts):
        bpy.ops.object.join()
    ob = parts[0]; ob.name = f"Set_Claude_{region}"; ob.data.name = ob.name
    for x in ob.data.uv_layers[1:]:
        ob.data.uv_layers.remove(x)
    ob.location = J
    return ob, J, jb


def export_all():
    os.makedirs(OUT, exist_ok=True)
    pose('rest'); img = palette_image(); mat = palette_material(img)
    regs = sorted(region_objs()) + ['ShoulderCap_L', 'ShoulderCap_R']
    pieces = {}; total = 0
    for r in regs:
        ob, J, jb = build_piece(r, mat)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons); total += tris
        pieces[r] = dict(object=ob.name, mount_bone=REGION_BONE_X.get(r, REGION_BONE.get(r)), joint_bone=jb,
                         pivot_rig_roblox=to_roblox(J), tris=tris)
    # one FBX per region (L/R together)
    groups = {}
    for r in pieces:
        groups.setdefault(r.split('_')[0], []).append(r)
    files = []
    win = bpy.context.window_manager.windows[0]
    for g, members in sorted(groups.items()):
        objs = [bpy.data.objects[pieces[m]['object']] for m in members]
        for o in bpy.context.scene.objects:
            o.select_set(False)
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        path = os.path.join(OUT, f'Set_Claude_{g}.fbx'); old = os.getcwd(); os.chdir('C:\\')
        try:
            with bpy.context.temp_override(window=win, selected_objects=objs, active_object=objs[0]):
                bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH'}, global_scale=1.0,
                                         apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS', axis_forward='Z',
                                         axis_up='Y', bake_space_transform=False, mesh_smooth_type='OFF',
                                         use_mesh_modifiers=False, add_leaf_bones=False, bake_anim=False,
                                         path_mode='STRIP', embed_textures=False)
        finally:
            os.chdir(old)
        files.append(path)
        for m in members:
            pieces[m]['file'] = os.path.basename(path)
    rig = bpy.data.objects['R15Rig']
    bones = {b.name: to_roblox(rig.matrix_world @ b.head_local) for b in rig.data.bones if b.name not in ('Root', 'HumanoidRootNode')}
    doc = dict(
        set='Claude', version='REV D3 (17.11.2026)', frame='Roblox/FBX: Y up, front -Z, wearer-left -X, studs; rig space = tank rig at rest, hips at 0,0,0',
        texture='Set_Claude_palette.png (one shared palette; every piece has ONE material). Cyan cells = glow trims: real glow needs Neon/VFX at runtime.',
        mount_rule=('Each MeshPart is rigid. At spawn (rig at rest), offset = boneRestWorldCFrame:Inverse() * partRestCFrame, where partRestCFrame is the '
                    "part's CFrame in the imported model placed at the rig's rest frame (rig space). Each frame: part.CFrame = bone.TransformedWorldCFrame * offset."),
        cap_rule=('ShoulderCap_L/R: mounted on UpperTorso, pivot at the UpperArm bone head (pivot_rig_roblox). Each frame: rel = UpperTorso^-1 * UpperArm '
                  '(rotations); axis-angle of rel, components scaled in the TORSO frame by (lateral 0.30, front 0.85, vertical 0.40); cap = '
                  'UpperTorso * [rotation about the pivot] * offset. A single follow factor fails (0.5 clips at 120 deg, 0.8 swings over the face in a crouch).'),
        item_groups={'Legs': ['Thigh_L', 'Thigh_R', 'Knee_L', 'Knee_R', 'Shin_L', 'Shin_R', 'Boot_L', 'Boot_R']},
        tris_total=total, pieces=pieces, rig_bone_heads_roblox=bones)
    with open(os.path.join(OUT, 'Set_Claude_mounts.json'), 'w', encoding='utf-8') as fh:
        json.dump(doc, fh, indent=1)
    return dict(files=[os.path.basename(f) for f in files], tris_total=total, n_pieces=len(pieces))
