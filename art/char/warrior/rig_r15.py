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
# per-role rebind zones (fractions of height; |x| in m) for the bracer panels Tripo fused toward the tabard
# optional 4th item = fixed target bone (e.g. 'LowerTorso' for hip/belt vertices that the A-pose hand pulls along),
# or a dict {'target': bone, 'only': 'light'} ('light' = only light-coloured verts, e.g. cream sleeves, not the capelet)
REBIND = {'warrior': [((0.40, 0.72, 0.24), ('arms_up',), 2.5), ((0.40, 0.78, 0.22), ('arms_up', 'windup'), 2.0)],
          'assassin': [((0.36, 0.48, 0.18), ('arms_up', 'windup'), 2.5, 'LowerTorso')],
          'archer': [((0.62, 0.80, 0.12), ('arms_up', 'windup'), 2.0, {'only': 'light'})],   # cream sleeves follow the arm
          'mage': [((0.36, 0.56, 0.30), ('arms_up', 'windup'), 2.0)]}   # fingertips fused to the robe side
JOINTS = {
    'warrior': dict(hip_z=0.52, hip_x=0.10, chest_z=0.64, neck_z=0.85, head_top=1.0, knee_z=0.28, knee_x=0.15,
                    ankle_z=0.06, ankle_x=0.16, toe_y=-0.17, sh_x=0.20, sh_z=0.80, el_x=0.33, el_z=0.64,
                    wr_x=0.39, wr_z=0.50, hand_x=0.42, hand_z=0.43),
    # measured in art/char/rig_joint_notes.md; optional per-role keys: pad_min / collar (shoulder-pad zone, |x| m),
    # torso_r (armpit split), body_d (front/back attachment depth), skirt_x (|x| of the skirt zone),
    # pad_z (fraction of H: armour-coloured, i.e. non-skin, verts above it also count as shoulder pad),
    # pad_w / pad_ramp (uniform UpperArm share across the whole pad = rigid plate; ramp width at the collar, m)
    'assassin': dict(hip_z=0.52, hip_x=0.09, chest_z=0.64, neck_z=0.85, head_top=1.0, knee_z=0.28, knee_x=0.136,
                     ankle_z=0.06, ankle_x=0.18, toe_y=-0.125, sh_x=0.18, sh_z=0.80, el_x=0.27, el_z=0.63,
                     wr_x=0.39, wr_z=0.50, hand_x=0.415, hand_z=0.44, pad_min=0.10, collar=0.12, torso_r=0.13),
    'archer': dict(hip_z=0.52, hip_x=0.09, chest_z=0.64, neck_z=0.85, head_top=1.0, knee_z=0.28, knee_x=0.14,
                   ankle_z=0.06, ankle_x=0.17, toe_y=-0.12, sh_x=0.17, sh_z=0.80, el_x=0.26, el_z=0.63,
                   wr_x=0.34, wr_z=0.50, hand_x=0.36, hand_z=0.44, pad_min=0.10, collar=0.12, torso_r=0.13,
                   pad_z=0.70, pad_w=0.35, pad_ramp=0.06,    # hood/capelet = one plate, mostly torso
                   pad_no_light=True),                         # cream sleeves stay with the arms
    'mage': dict(hip_z=0.52, hip_x=0.10, chest_z=0.64, neck_z=0.85, head_top=1.0, knee_z=0.28, knee_x=0.14,
                 ankle_z=0.06, ankle_x=0.17, toe_y=-0.12, sh_x=0.19, sh_z=0.80, el_x=0.29, el_z=0.63,
                 wr_x=0.39, wr_z=0.50, hand_x=0.41, hand_z=0.45, pad_min=0.11, collar=0.13, torso_r=0.14,
                 skirt_x=0.60, hand_y=-0.04,   # the robe flares wide: no arm weight on it; hands sit forward
                 robe=dict(hem=0.21, leg_max=0.5, r_leg=0.065, split=0.12, foot_z=0.12, hand_r=0.06)),
    'tank': dict(hip_z=0.48, hip_x=0.17, chest_z=0.64, neck_z=0.85, head_top=1.0, knee_z=0.28, knee_x=0.24,
                 ankle_z=0.075, ankle_x=0.26, toe_y=-0.17, sh_x=0.29, sh_z=0.80, el_x=0.45, el_z=0.61,
                 wr_x=0.49, wr_z=0.46, hand_x=0.50, hand_z=0.36, pad_min=0.16, collar=0.19, torso_r=0.24, body_d=0.17,
                 skirt_x=0.22,   # no wide skirt: only the narrow front belt flap
                 pad_z=0.715, pad_w=0.8, pad_ramp=0.04),    # big pauldrons hang to 0.72 H: armour-coloured verts down to here are pad
}
POLE = {}
TORSO_R = 0.15        # torso half-width (m) at the chest, for the armpit split
ARM_R = 0.05          # max distance (fraction of height) from an arm bone for a vertex to keep arm weight


def build(role, root):
    J = JOINTS[role]
    bpy.ops.wm.read_homefile(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.ops.import_scene.fbx(filepath=os.path.join(root, 'assets', 'char', role, f'char_{role}_static.fbx'),
                             axis_forward='Z', axis_up='Y')
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']      # body only (the tank file also holds its weapons)
    body = next((o for o in meshes if 'body' in o.name.lower()), max(meshes, key=lambda o: len(o.data.vertices)))
    for o in meshes:
        if o is not body:
            bpy.data.objects.remove(o)
    body.data.transform(body.matrix_world); body.matrix_world.identity()
    H = max(v.co.z for v in body.data.vertices)
    bm = bmesh.new(); bm.from_mesh(body.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(body.data); bm.free()
    z = lambda f: f * H
    P = {'hips': (0, 0, z(J['hip_z'])), 'chest': (0, 0, z(J['chest_z'])), 'neck': (0, 0, z(J['neck_z'])),
         'top': (0, 0, z(J['head_top']))}
    for s, sx in (('Left', 1), ('Right', -1)):          # character's left = +X (it faces -Y)
        P[s + 'Shoulder'] = (sx * J['sh_x'], 0, z(J['sh_z'])); P[s + 'Elbow'] = (sx * J['el_x'], 0.01, z(J['el_z']))
        hy = J.get('hand_y', 0.0)                         # hands held in front of the body line (mage)
        P[s + 'Wrist'] = (sx * J['wr_x'], hy, z(J['wr_z'])); P[s + 'HandEnd'] = (sx * J['hand_x'], hy, z(J['hand_z']))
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
    bone('Root', P['hips'], (0, 0, z(J['hip_z']) + 0.10), deform=False)          # Roblox spec: Root at 0,0,0
    bone('HumanoidRootNode', P['hips'], (0, 0, z(J['hip_z']) + 0.12), 'Root', deform=False)
    bone('LowerTorso', P['hips'], P['chest'], 'HumanoidRootNode')                   # spec: LowerTorso at 0,0,0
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
    hand_r = J['robe']['hand_r'] if 'robe' in J else 0.0   # robe roles: never strip arm weight near the hands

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
                torso_zone = abs(v.co.x) < J.get('skirt_x', J['el_x'] - 0.02) and v.co.z < z(J['chest_z'])   # skirt/tabard area only
                near_hand = hand_r and min(segd(v.co, *segs[side + k]) for k in ('LowerArm', 'Hand')) < hand_r
                if torso_zone and d > ARM_R * H and not near_hand:
                    add += e.weight; e.weight = 0.0
        if add > 0:
            cur = next((e.weight for e in v.groups if e.group == lt.index), 0.0)
            lt.add([v.index], cur + add, 'REPLACE'); moved += 1
    padded, pit = shoulder_cleanup(body, J, H, z)
    robe_n = robe_blend(body, arm, J, H) if 'robe' in J else 0
    # max 4 influences, normalised; drop the non-deforming root group if any
    for gname in ('Root', 'HumanoidRootNode', 'HumanoidRootPart'):   # spec: no influences on the root joints
        g = body.vertex_groups.get(gname)
        if g:
            body.vertex_groups.remove(g)
    # fallback: loose bits bone heat could not reach (e.g. a detached hair strip) -> 100% nearest deform bone
    deform = [b for b in arm.bones if b.use_deform]
    fixed = 0
    for v in body.data.vertices:
        if sum(e.weight for e in v.groups) < 1e-4:
            best = min(deform, key=lambda b: segd(v.co, b.head_local, b.tail_local))
            for e in list(v.groups):
                body.vertex_groups[e.group].remove([v.index])
            body.vertex_groups[best.name].add([v.index], 1.0, 'REPLACE'); fixed += 1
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
    return body, rig, {'H_studs': round(H / ST, 2), 'verts': len(body.data.vertices), 'unweighted': unweighted, 'unweighted_fixed': fixed, 'arm_weight_moved': moved, 'robe_verts': robe_n, 'pad_verts_rigid': padded, 'armpit_verts_to_torso': pit,
                       'bones': [b.name for b in arm.bones]}


def light_verts(body):
    """vertex indices whose averaged texture colour is light (all channels > 0.45): cream cloth, not skin/armour"""
    return set(range(len(body.data.vertices))) - armour_verts(body, True) - skin_verts(body)


def skin_verts(body):
    return set(range(len(body.data.vertices))) - armour_verts(body, False)


def robe_blend(body, arm, J, H):
    """Stiff robe: below the hips, every vertex that is not leg/boot (farther than r_leg from the leg bones, above
    foot_z) gets LowerTorso + a leg share growing linearly to leg_max at the hem, split softly between the left and
    right UpperLeg by x (no hard seam between the legs), so the hem follows a stride without splitting."""
    R = J['robe']; vg = body.vertex_groups; n = 0
    top = J['hip_z'] * H; hem = R['hem'] * H
    segs = {b.name: (b.head_local, b.tail_local) for b in arm.bones}

    def segd(p, h, t):
        ab = t - h; u = max(0.0, min(1.0, (p - h).dot(ab) / max(ab.length_squared, 1e-12)))
        return (p - (h + ab * u)).length
    legs = [s + k for s in ('Left', 'Right') for k in ('UpperLeg', 'LowerLeg', 'Foot')]
    for v in body.data.vertices:
        if not (R['foot_z'] * H < v.co.z < top):
            continue
        if min(segd(v.co, *segs[b]) for b in legs) < R['r_leg']:
            continue
        hands = min(segd(v.co, *segs[s + k]) for s in ('Left', 'Right') for k in ('LowerArm', 'Hand'))
        if hands < R['hand_r']:                            # the A-pose hands hang beside the robe
            continue
        w = R['leg_max'] * max(0.0, min(1.0, (top - v.co.z) / (top - hem)))
        sl = max(0.0, min(1.0, 0.5 + v.co.x / R['split']))  # left = +X
        for e in list(v.groups):
            vg[e.group].remove([v.index])
        vg['LowerTorso'].add([v.index], 1.0 - w, 'REPLACE')
        if w * sl > 1e-3:
            vg['LeftUpperLeg'].add([v.index], w * sl, 'REPLACE')
        if w * (1 - sl) > 1e-3:
            vg['RightUpperLeg'].add([v.index], w * (1 - sl), 'REPLACE')
        n += 1
    return n


def armour_verts(body, exclude_light=False):
    """vertex indices whose texture colour is NOT skin (warm, light), sampled at each corner's UV and averaged"""
    import numpy as np
    me = body.data
    img = [n.image for m in me.materials for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image][0]
    w, h = img.size; px = np.empty(w * h * 4, dtype=np.float32); img.pixels.foreach_get(px); px = px.reshape(h, w, 4)
    uv = me.uv_layers.active.data; acc = {}
    for p in me.polygons:
        for li, vi in zip(p.loop_indices, p.vertices):
            u, v = uv[li].uv
            acc.setdefault(vi, []).append(px[int(v * h) % h, int(u * w) % w, :3])
    out = set()
    for vi, cs in acc.items():
        c = np.mean(cs, axis=0)
        if not (c[0] > 0.45 and c[0] > c[2] * 1.4 and c[1] > 0.25) and not (exclude_light and min(c) > 0.45):
            out.add(vi)
    return out


def shoulder_cleanup(body, J, H, z):
    """Manual weight fixes, done procedurally so they repeat exactly:
    - shoulder pads: verts above the shoulder joint and outside the neck become RIGID: 100% UpperArm (outer part)
      blending to 100% UpperTorso toward the collar, so the pad moves as one plate with the arm and no longer bends
    - armpit sliver: side-torso verts below the shoulder and inside the arm's root lose their arm weight to UpperTorso
    """
    vg = body.vertex_groups; ut = vg['UpperTorso']; padded = pit = 0; band = []
    armour = armour_verts(body, J.get('pad_no_light', False)) if 'pad_z' in J else set()
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0].data
    rig_bones = {b.name: (b.head_local, b.tail_local) for b in arm.bones}
    for v in body.data.vertices:
        x, zz = v.co.x, v.co.z
        side = 'Left' if x > 0 else 'Right'
        ua = vg[side + 'UpperArm']
        ax = abs(x)
        col = J.get('collar', 0.13)
        low_pad = 'pad_z' in J and zz > z(J['pad_z']) and v.index in armour
        if (zz > z(J['sh_z']) - 0.03 or low_pad) and ax > J.get('pad_min', 0.11):   # shoulder pad region
            if 'pad_w' in J:   # one plate: the same arm/torso mix everywhere, short ramp only at the collar seam
                t = J['pad_w'] * max(0.0, min(1.0, (ax - col) / J.get('pad_ramp', 0.04)))
            else:              # 0 at the collar .. 1 at the outer pad
                t = max(0.0, min(1.0, (ax - col) / (J['sh_x'] + 0.04 - col)))
            for e in list(v.groups):
                vg[e.group].remove([v.index])
            if t > 0:
                ua.add([v.index], t, 'REPLACE')
            if t < 1:
                ut.add([v.index], 1 - t, 'REPLACE')
            padded += 1
        elif z(J['chest_z']) - 0.06 < zz < z(J['sh_z']) - 0.03:                # armpit band: crisp arm/torso split
            h, t = (rig_bones[side + 'UpperArm'])
            ab = t - h; u = max(0.0, min(1.0, (v.co - h).dot(ab) / ab.length_squared))
            d_arm = (v.co - (h + ab * u)).length
            d_torso = max(0.0, Vector((v.co.x, v.co.y * 1.6, 0)).length - J.get('torso_r', TORSO_R))   # distance outside the torso
            to_arm = d_arm < d_torso
            keep = side + 'UpperArm' if to_arm else 'UpperTorso'
            for e in list(v.groups):
                vg[e.group].remove([v.index])
            vg[keep].add([v.index], 1.0, 'REPLACE'); band.append(v.index); pit += 1
    # soften the band's hard split: 2 passes of neighbour averaging of the arm weight (arm vs UpperTorso only)
    import bmesh as _bm
    bm = _bm.new(); bm.from_mesh(body.data); bm.verts.ensure_lookup_table()
    bandset = set(band)
    for _ in range(2):
        cur = {}
        for i in band:
            side = 'Left' if body.data.vertices[i].co.x > 0 else 'Right'
            gi = vg[side + 'UpperArm'].index
            cur[i] = next((e.weight for e in body.data.vertices[i].groups if e.group == gi), 0.0)
        for i in band:
            nb = [e.other_vert(bm.verts[i]).index for e in bm.verts[i].link_edges]
            vals = [cur.get(j, None) for j in nb]
            vals = [x for x in vals if x is not None] + [cur[i]] * 2
            w = sum(vals) / len(vals)
            side = 'Left' if body.data.vertices[i].co.x > 0 else 'Right'
            if w > 0.001:
                vg[side + 'UpperArm'].add([i], w, 'REPLACE')
            else:
                vg[side + 'UpperArm'].remove([i])
            if w < 0.999:
                ut.add([i], 1 - w, 'REPLACE')
            else:
                ut.remove([i])
    bm.free()
    return padded, pit


ATTACH = {  # name: (bone, offset from the bone head in metres, Blender axes, built-space: character faces -Y)
    'Root_Att': ('LowerTorso', (0, 0, 0)), 'WaistCenter_Att': ('LowerTorso', (0, 0, 0.0)),
    'WaistFront_Att': ('LowerTorso', (0, -0.10, 0)), 'WaistBack_Att': ('LowerTorso', (0, 0.10, 0)),
    'Neck_Att': ('Head', (0, 0, 0)), 'BodyFront_Att': ('UpperTorso', (0, -0.11, 0.10)),
    'BodyBack_Att': ('UpperTorso', (0, 0.11, 0.10)), 'LeftCollar_Att': ('UpperTorso', (0.12, 0, 0.30)),
    'RightCollar_Att': ('UpperTorso', (-0.12, 0, 0.30)), 'FaceCenter_Att': ('Head', (0, 0, 0.10)),
    'FaceFront_Att': ('Head', (0, -0.09, 0.10)), 'Hat_Att': ('Head', (0, 0, 0.23)), 'Hair_Att': ('Head', (0, 0, 0.23)),
    'LeftShoulder_Att': ('LeftUpperArm', (0, 0, 0.03)), 'RightShoulder_Att': ('RightUpperArm', (0, 0, 0.03)),
    'LeftGrip_Att': ('LeftHand', 'mid'), 'RightGrip_Att': ('RightHand', 'mid'),
    'LeftFoot_Att': ('LeftFoot', (0, 0, -0.03)), 'RightFoot_Att': ('RightFoot', (0, 0, -0.03)),
}


def rebind_stretched(body, rig, test_poses=('arms_up',), ratio=2.5, max_rest_len=0.08, zone=None, target=None, only=None):
    """Bracer/forearm faces that still stretch into long panels when the arms rise: their vertices carry weight
    from bones they do not belong to (torso/skirt). Re-weight those vertices 100% to the nearest ARM bone
    (UpperArm / LowerArm / Hand of their side, by distance to the bone segment). Keeps the mesh intact."""
    me = body.data; vg = body.vertex_groups
    rest = [v.co.copy() for v in me.vertices]
    hit = set()
    for p in test_poses:
        pose(rig, p)
        dg = bpy.context.evaluated_depsgraph_get(); ev = body.evaluated_get(dg); em = ev.to_mesh()
        posed = [v.co.copy() for v in em.vertices]; ev.to_mesh_clear()
        for f in me.polygons:
            if zone and not zone(f.center):
                continue
            vs = list(f.vertices)
            for i in range(len(vs)):
                a, b = vs[i], vs[(i + 1) % len(vs)]
                l0 = (rest[a] - rest[b]).length
                if l0 < max_rest_len and (posed[a] - posed[b]).length > ratio * max(l0, 0.004):
                    hit.update(vs); break
    pose(rig, 'rest')
    if only is not None:
        hit &= only
    segs = {b.name: (b.head_local, b.tail_local) for b in rig.data.bones}

    def segd(p, h, t):
        ab = t - h; u = max(0.0, min(1.0, (p - h).dot(ab) / max(ab.length_squared, 1e-12)))
        return (p - (h + ab * u)).length
    for i in hit:
        co = rest[i]; side = 'Left' if co.x > 0 else 'Right'
        best = target or min((side + k for k in ('UpperArm', 'LowerArm', 'Hand')), key=lambda n: segd(co, *segs[n]))
        for e in list(me.vertices[i].groups):
            vg[e.group].remove([i])
        vg[best].add([i], 1.0, 'REPLACE')
    return len(hit)


def fix_panels(role, body, rig):
    H = max(v.co.z for v in body.data.vertices); n = 0
    for (z0, z1, xmin), poses, ratio, *tg in REBIND.get(role, []):
        opt = tg[0] if tg and isinstance(tg[0], dict) else {'target': tg[0] if tg else None}
        only = None
        if opt.get('only') == 'light':
            only = light_verts(body)
        n += rebind_stretched(body, rig, test_poses=poses, ratio=ratio, target=opt.get('target'), only=only,
                              zone=lambda c, z0=z0, z1=z1, xmin=xmin: z0 * H < c.z < z1 * H and abs(c.x) > xmin)
    return n


def to_roblox_space(body, rig):
    """Roblox space as the 3D Importer actually reads it (Studio test import, 17.11.2026):
    - FACING -Z (model LookVector). Built space faces -Y, which the exporter (axis_forward='Z') writes as -Z, so NO
      turn. The old 180 deg turn to +Z made the imported warrior face backwards.
    - SCALE: the importer ignores the FBX unit and reads 1 m as 1 stud (the warrior came in 0.28x), so the geometry
      and bones are baked x 1/ST here: values in the file are studs.
    - Y up, Root and LowerTorso at 0,0,0."""
    from mathutils import Matrix
    hips = rig.data.bones['LowerTorso'].head_local.copy()
    M = Matrix.Scale(1.0 / ST, 4) @ Matrix.Translation(-hips)
    body.data.transform(M)
    win = bpy.context.window_manager.windows[0]
    with bpy.context.temp_override(window=win, active_object=rig, object=rig, selected_objects=[rig]):
        bpy.ops.object.mode_set(mode='EDIT')
        # set from stored values: transforming bone by bone double-moves CONNECTED children (their head = parent tail)
        orig = {b.name: (b.head.copy(), b.tail.copy(), b.roll) for b in rig.data.edit_bones}
        for b in rig.data.edit_bones:
            b.use_connect = False
        for b in rig.data.edit_bones:
            h, t, r = orig[b.name]
            b.head = M @ h; b.tail = M @ t; b.roll = r
        for b in rig.data.edit_bones:
            if b.parent and (b.head - b.parent.tail).length < 1e-5:
                b.use_connect = True
        bpy.ops.object.mode_set(mode='OBJECT')
    return M


def add_attachments(rig, M, role='warrior'):
    """tiny mesh objects named *_Att, bone-parented (the importer turns _Att meshes into Attachments).
    Offsets are the warrior's; front/back depth and collar width scale with the role's body_d / sh_x."""
    J = JOINTS[role]; ky = J.get('body_d', 0.11) / 0.11; kx = J['sh_x'] / 0.20
    made = []
    for name, (bn, off) in ATTACH.items():
        b = rig.data.bones[bn]
        if off != 'mid' and name.startswith(('Body', 'Waist')):
            off = (off[0], off[1] * ky, off[2])
        elif off != 'mid' and 'Collar' in name:
            off = (off[0] * kx, off[1], off[2])
        if off == 'mid':
            p = (b.head_local + b.tail_local) / 2
        else:
            p = b.head_local + (M.to_3x3() @ Vector(off))
        me = bpy.data.meshes.new(name); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=0.01); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
        o.parent = rig; o.parent_type = 'BONE'; o.parent_bone = bn
        bpy.context.view_layer.update()
        o.matrix_world = Matrix_from(p)
        made.append(name)
    return made


def Matrix_from(p):
    from mathutils import Matrix
    return Matrix.Translation(p)


def export(body, rig, path, extra=()):
    win = bpy.context.window_manager.windows[0]
    for o in bpy.context.scene.objects:
        o.select_set(False)
    sel = [body, rig] + list(extra)
    for o in sel:
        o.select_set(True)
    bpy.context.view_layer.objects.active = rig
    old = os.getcwd(); os.chdir('C:\\')
    try:
        with bpy.context.temp_override(window=win, selected_objects=sel, active_object=rig):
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
