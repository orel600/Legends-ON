# R15 skinned-mesh rig test for a static Tripo character (warrior first). Local only: no upload, no animation export.
# Input: assets/char/<role>/char_<role>_static.fbx (already 5.5 studs, feet at origin, facing -Y in Blender).
# 1. weld the flat-shaded split vertices (bone-heat weighting needs a connected surface; UVs are per corner, kept)
# 2. armature with Roblox R15 bone names + hierarchy (HumanoidRootPart > LowerTorso > UpperTorso > Head, arms,
#    legs), joints from per-character fractions of the body height + measured arm positions; rest pose = the mesh's
#    own A-pose (Roblox's skinned-avatar importer accepts A- or T-pose rests)
# 3. automatic (bone heat) weights, limited to 4 influences per vertex and normalised (Roblox's limit)
# 4. export assets/char/<role>/char_<role>_rig.fbx (mesh + armature, no animation), path-clean
# 5. test poses (arms up / stride / attack wind-up) rendered for review
import math
import os
import bmesh
import bpy
from mathutils import Quaternion, Vector

ST = 0.28
# joint positions as (x_frac_of_halfwidth_or_abs_m, z_frac_of_height); warrior measured from cross-sections
JOINTS = {
    'warrior': dict(hip_z=0.52, hip_x=0.10, chest_z=0.64, neck_z=0.85, head_top=1.0, knee_z=0.28, knee_x=0.15,
                    ankle_z=0.06, ankle_x=0.16, toe_y=-0.17, sh_x=0.20, sh_z=0.80, el_x=0.33, el_z=0.64,
                    wr_x=0.39, wr_z=0.50, hand_x=0.42, hand_z=0.43),
}
POLE = {}
ARM_R = 0.05          # max distance (fraction of height) from an arm bone for a vertex to keep arm weight


def build(role, root):
    J = JOINTS[role]
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.ops.import_scene.fbx(filepath=os.path.join(root, 'assets', 'char', role, f'char_{role}_static.fbx'),
                             axis_forward='Z', axis_up='Y')
    body = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    body.data.transform(body.matrix_world); body.matrix_world.identity()
    H = max(v.co.z for v in body.data.vertices)
    bm = bmesh.new(); bm.from_mesh(body.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(body.data); bm.free()
    z = lambda f: f * H
    P = {'hips': (0, 0, z(J['hip_z'])), 'chest': (0, 0, z(J['chest_z'])), 'neck': (0, 0, z(J['neck_z'])),
         'top': (0, 0, z(J['head_top']))}
    for s, sx in (('Left', 1), ('Right', -1)):          # character's left = +X (it faces -Y)
        P[s + 'Shoulder'] = (sx * J['sh_x'], 0, z(J['sh_z'])); P[s + 'Elbow'] = (sx * J['el_x'], 0.01, z(J['el_z']))
        P[s + 'Wrist'] = (sx * J['wr_x'], 0, z(J['wr_z'])); P[s + 'HandEnd'] = (sx * J['hand_x'], 0, z(J['hand_z']))
        P[s + 'Hip'] = (sx * J['hip_x'], 0, z(J['hip_z'])); P[s + 'Knee'] = (sx * J['knee_x'], -0.01, z(J['knee_z']))
        P[s + 'Ankle'] = (sx * J['ankle_x'], 0.01, z(J['ankle_z'])); P[s + 'Toe'] = (sx * J['ankle_x'], J['toe_y'], 0.01)
    arm = bpy.data.armatures.new('R15Rig'); rig = bpy.data.objects.new('R15Rig', arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    for o in bpy.context.scene.objects:
        o.select_set(False)
    rig.select_set(True)
    win = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(window=win, active_object=rig, object=rig, selected_objects=[rig]):
        bpy.ops.object.mode_set(mode='EDIT')
    E = arm.edit_bones

    def bone(n, h, t, parent=None, conn=False, deform=True):
        b = E.new(n); b.head = Vector(h); b.tail = Vector(t); b.use_deform = deform
        if parent:
            b.parent = E[parent]; b.use_connect = conn
    bone('HumanoidRootPart', (0, 0, z(J['hip_z'])), (0, 0, z(J['hip_z']) + 0.12), deform=False)
    bone('LowerTorso', P['hips'], P['chest'], 'HumanoidRootPart')
    bone('UpperTorso', P['chest'], P['neck'], 'LowerTorso', True)
    bone('Head', P['neck'], P['top'], 'UpperTorso', True)
    for s in ('Left', 'Right'):
        bone(s + 'UpperArm', P[s + 'Shoulder'], P[s + 'Elbow'], 'UpperTorso')
        bone(s + 'LowerArm', P[s + 'Elbow'], P[s + 'Wrist'], s + 'UpperArm', True)
        bone(s + 'Hand', P[s + 'Wrist'], P[s + 'HandEnd'], s + 'LowerArm', True)
        bone(s + 'UpperLeg', P[s + 'Hip'], P[s + 'Knee'], 'LowerTorso')
        bone(s + 'LowerLeg', P[s + 'Knee'], P[s + 'Ankle'], s + 'UpperLeg', True)
        bone(s + 'Foot', P[s + 'Ankle'], P[s + 'Toe'], s + 'LowerLeg', True)
    with bpy.context.temp_override(window=win, active_object=rig, object=rig, selected_objects=[rig]):
        bpy.ops.object.mode_set(mode='OBJECT')
    for o in bpy.context.scene.objects:
        o.select_set(False)
    body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    with bpy.context.temp_override(window=win, active_object=rig, object=rig, selected_objects=[body, rig],
                                   selected_editable_objects=[body, rig]):
        bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    # cleanup (like the guardian cloak fix): skirt/tabard vertices that bone heat gave to an ARM bone although they
    # are far from that arm's bones (the A-pose hands hang next to the hips) -> move that weight to LowerTorso
    names = {g.index: g.name for g in body.vertex_groups}
    segs = {b.name: (b.head_local, b.tail_local) for b in arm.bones}
    lt = body.vertex_groups['LowerTorso']; moved = 0

    def segd(p, h, t):
        ab = t - h; u = max(0.0, min(1.0, (p - h).dot(ab) / max(ab.length_squared, 1e-12)))
        return (p - (h + ab * u)).length
    for v in body.data.vertices:
        add = 0.0
        for e in list(v.groups):
            n = names[e.group]
            if 'Arm' in n or 'Hand' in n:
                side = n[:4] if n.startswith('Left') else n[:5]
                d = min(segd(v.co, *segs[side + k]) for k in ('UpperArm', 'LowerArm', 'Hand'))
                torso_zone = abs(v.co.x) < J['el_x'] - 0.02 and v.co.z < z(J['chest_z'])   # skirt/tabard area only
                if torso_zone and d > ARM_R * H:
                    add += e.weight; e.weight = 0.0
        if add > 0:
            cur = next((e.weight for e in v.groups if e.group == lt.index), 0.0)
            lt.add([v.index], cur + add, 'REPLACE'); moved += 1
    # max 4 influences, normalised; drop the non-deforming root group if any
    g = body.vertex_groups.get('HumanoidRootPart')
    if g:
        body.vertex_groups.remove(g)
    unweighted = 0
    for v in body.data.vertices:
        gs = sorted(v.groups, key=lambda e: -e.weight)
        for e in gs[4:]:
            body.vertex_groups[e.group].remove([v.index])
        gs = sorted(v.groups, key=lambda e: -e.weight)[:4]
        s = sum(e.weight for e in gs)
        if s < 1e-6:
            unweighted += 1
            continue
        for e in gs:
            e.weight /= s
    return body, rig, {'H_studs': round(H / ST, 2), 'verts': len(body.data.vertices), 'unweighted': unweighted, 'arm_weight_moved': moved,
                       'bones': [b.name for b in arm.bones]}


def export(body, rig, path):
    win = bpy.context.window_manager.windows[0]
    for o in bpy.context.scene.objects:
        o.select_set(False)
    body.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    old = os.getcwd(); os.chdir('C:\\')
    try:
        with bpy.context.temp_override(window=win, selected_objects=[body, rig], active_object=rig):
            bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={'MESH', 'ARMATURE'},
                                     global_scale=1.0, apply_unit_scale=True, apply_scale_options='FBX_SCALE_UNITS',
                                     axis_forward='Z', axis_up='Y', bake_space_transform=False,
                                     mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False,
                                     primary_bone_axis='Y', secondary_bone_axis='X', armature_nodetype='NULL',
                                     bake_anim=False, path_mode='COPY', embed_textures=True)
    finally:
        os.chdir(old)


def wrot(rig, name, axis, deg):
    R = rig.data.bones[name].matrix_local.to_quaternion()
    return R.inverted() @ Quaternion(axis, math.radians(deg)) @ R


POSES = {   # (bone, world axis, degrees); character faces -Y, so +X rotation pitches the front down
    'arms_up': [('LeftUpperArm', (0, 1, 0), -120), ('RightUpperArm', (0, 1, 0), 120),
                ('LeftLowerArm', (0, 1, 0), -20), ('RightLowerArm', (0, 1, 0), 20)],
    'stride': [('LeftUpperLeg', (1, 0, 0), 35), ('LeftLowerLeg', (1, 0, 0), -45), ('RightUpperLeg', (1, 0, 0), -30),
               ('RightLowerLeg', (1, 0, 0), -15), ('LeftUpperArm', (1, 0, 0), -30), ('RightUpperArm', (1, 0, 0), 30),
               ('LowerTorso', (0, 0, 1), 8)],
    'windup': [('UpperTorso', (0, 0, 1), 35), ('LowerTorso', (1, 0, 0), 10), ('RightUpperArm', (1, 0, 0), -50),
               ('RightUpperArm', (0, 1, 0), 60), ('RightLowerArm', (1, 0, 0), -70), ('LeftUpperArm', (1, 0, 0), -40),
               ('LeftLowerArm', (1, 0, 0), -60), ('LeftUpperLeg', (1, 0, 0), 25), ('LeftLowerLeg', (1, 0, 0), -30),
               ('RightUpperLeg', (1, 0, 0), -15), ('RightLowerLeg', (1, 0, 0), -20)],
}


def pose(rig, name):
    for b in rig.pose.bones:
        b.rotation_mode = 'QUATERNION'; b.rotation_quaternion = (1, 0, 0, 0)
    for bn, ax, deg in POSES.get(name, []):
        pb = rig.pose.bones[bn]
        pb.rotation_quaternion = wrot(rig, bn, Vector(ax), deg) @ pb.rotation_quaternion
    bpy.context.view_layer.update()
