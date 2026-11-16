# Tank jump + landing TRIAL (experimental; run inside char_tank_static.blend saved as char_tank_anim_trial.blend).
# Free local rig: R15-named armature + bone-heat auto weights on a welded copy of the Tripo body, leg IK,
# weapons/chain bone-parented to UpperTorso, a 40-frame (24 fps) crouch / jump / heavy landing clip.
# This is the record of what was run for the trial (steps were executed one by one via the Blender MCP).
import math
import bmesh
import bpy
from mathutils import Quaternion, Vector

# joints (m) measured from the body's cross-sections; character faces -Y, its left = +X
J = {'hips': (0, 0.02, 0.82), 'chest': (0, 0.02, 1.04), 'neck': (0, 0.0, 1.36), 'headtop': (0, 0.0, 1.61)}
for s, sx in (('Left', 1), ('Right', -1)):
    J[s + 'Shoulder'] = (0.29 * sx, 0.07, 1.29); J[s + 'Elbow'] = (0.45 * sx, 0.03, 0.98)
    J[s + 'Wrist'] = (0.49 * sx, 0.06, 0.74); J[s + 'HandEnd'] = (0.50 * sx, 0.06, 0.58)
    J[s + 'Hip'] = (0.17 * sx, 0.01, 0.78); J[s + 'Knee'] = (0.24 * sx, -0.055, 0.45)
    J[s + 'Ankle'] = (0.26 * sx, 0.035, 0.12); J[s + 'Toe'] = (0.27 * sx, -0.135, 0.04)
POLE = {'Left': -75, 'Right': -105}       # IK pole angles found by search (rest knee shift 0.3 mm)


def build_rig():
    sc = bpy.context.scene
    arm = bpy.data.armatures.new('TankRig'); rig = bpy.data.objects.new('TankRig', arm); sc.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); E = arm.edit_bones

    def bone(name, h, t, parent=None, conn=False, deform=True):
        b = E.new(name); b.head = Vector(h); b.tail = Vector(t); b.use_deform = deform
        if parent:
            b.parent = E[parent]; b.use_connect = conn
    bone('HumanoidRootPart', (0, 0, 0), (0, 0, 0.3), deform=False)
    bone('LowerTorso', J['hips'], J['chest'], 'HumanoidRootPart')
    bone('UpperTorso', J['chest'], J['neck'], 'LowerTorso', True)
    bone('Head', J['neck'], J['headtop'], 'UpperTorso', True)
    for s in ('Left', 'Right'):
        bone(s + 'UpperArm', J[s + 'Shoulder'], J[s + 'Elbow'], 'UpperTorso')
        bone(s + 'LowerArm', J[s + 'Elbow'], J[s + 'Wrist'], s + 'UpperArm', True)
        bone(s + 'Hand', J[s + 'Wrist'], J[s + 'HandEnd'], s + 'LowerArm', True)
        bone(s + 'UpperLeg', J[s + 'Hip'], J[s + 'Knee'], 'LowerTorso')
        bone(s + 'LowerLeg', J[s + 'Knee'], J[s + 'Ankle'], s + 'UpperLeg', True)
        bone(s + 'Foot', J[s + 'Ankle'], J[s + 'Toe'], s + 'LowerLeg')
        a = Vector(J[s + 'Ankle']); k = Vector(J[s + 'Knee'])
        bone(s + 'FootIK', a, a + Vector((0, -0.12, 0)), deform=False)
        bone(s + 'KneePole', k + Vector((0, -0.6, 0)), k + Vector((0, -0.6, 0.08)), deform=False)
    bpy.ops.object.mode_set(mode='POSE')
    for s in ('Left', 'Right'):
        c = rig.pose.bones[s + 'LowerLeg'].constraints.new('IK'); c.target = rig; c.subtarget = s + 'FootIK'
        c.pole_target = rig; c.pole_subtarget = s + 'KneePole'; c.pole_angle = math.radians(POLE[s]); c.chain_count = 2
        cr = rig.pose.bones[s + 'Foot'].constraints.new('COPY_ROTATION'); cr.target = rig; cr.subtarget = s + 'FootIK'
    bpy.ops.object.mode_set(mode='OBJECT')
    # welded copy of the Tripo body (its flat-shaded split islands break bone-heat weighting), auto weights
    src = bpy.data.objects['TankBody']
    rb = src.copy(); rb.data = src.data.copy(); rb.name = rb.data.name = 'TankBodyRigged'; sc.collection.objects.link(rb)
    bm = bmesh.new(); bm.from_mesh(rb.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005); bm.to_mesh(rb.data); bm.free()
    src.hide_set(True); src.hide_render = True
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    rb.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for n in ('TankWeaponL', 'TankWeaponR', 'TankChain'):
        ob = bpy.data.objects[n]; mw = ob.matrix_world.copy()
        ob.parent = rig; ob.parent_type = 'BONE'; ob.parent_bone = 'UpperTorso'
        bpy.context.view_layer.update(); ob.matrix_world = mw
    return rig


KEYS = {1: dict(hrp=0, ik=0, lean=0, up=0, arm=0, fore=0, head=0),
        9: dict(hrp=-0.16, ik=0, lean=12, up=8, arm=25, fore=-10, head=-6),
        13: dict(hrp=0.06, ik=0, lean=5, up=0, arm=-45, fore=-15, head=4),
        16: dict(hrp=0.35, ik=0.30, lean=0, up=-2, arm=-55, fore=-15, head=4),
        20: dict(hrp=0.55, ik=0.42, lean=-2, up=-3, arm=-60, fore=-10, head=2),
        26: dict(hrp=0.12, ik=0.10, lean=4, up=2, arm=-35, fore=-10, head=0),
        28: dict(hrp=0.0, ik=0.0, lean=8, up=4, arm=-25, fore=-10, head=-3),
        31: dict(hrp=-0.26, ik=0.0, lean=22, up=10, arm=-20, fore=-25, head=-8),
        34: dict(hrp=-0.20, ik=0.0, lean=18, up=8, arm=-12, fore=-15, head=-5),
        40: dict(hrp=-0.04, ik=0.0, lean=4, up=2, arm=0, fore=0, head=0)}


def animate(rig):
    P = rig.pose.bones; B = rig.data.bones; X = Vector((1, 0, 0))
    sc = bpy.context.scene; sc.render.fps = 24; sc.frame_start, sc.frame_end = 1, 40
    for b in P:
        b.rotation_mode = 'QUATERNION'

    def wrot(name, deg):                       # rotation about world X, expressed in the bone's local space
        R = B[name].matrix_local.to_quaternion()
        return R.inverted() @ Quaternion(X, math.radians(deg)) @ R
    for f, k in KEYS.items():
        P['HumanoidRootPart'].location = B['HumanoidRootPart'].matrix_local.to_3x3().inverted() @ Vector((0, 0, k['hrp']))
        P['HumanoidRootPart'].keyframe_insert('location', frame=f)
        for s in ('Left', 'Right'):
            P[s + 'FootIK'].location = B[s + 'FootIK'].matrix_local.to_3x3().inverted() @ Vector((0, 0, k['ik']))
            P[s + 'FootIK'].keyframe_insert('location', frame=f)
            for bn, key in ((s + 'UpperArm', 'arm'), (s + 'LowerArm', 'fore')):
                P[bn].rotation_quaternion = wrot(bn, k[key]); P[bn].keyframe_insert('rotation_quaternion', frame=f)
        for bn, key in (('LowerTorso', 'lean'), ('UpperTorso', 'up'), ('Head', 'head')):
            P[bn].rotation_quaternion = wrot(bn, k[key]); P[bn].keyframe_insert('rotation_quaternion', frame=f)
    for n in ('TankWeaponL', 'TankWeaponR'):            # secondary bounce of the rigid weapons
        ob = bpy.data.objects[n]
        for f, d in {1: 0, 13: -3, 20: 2, 26: 0, 28: 0, 31: 6, 34: -3, 37: 1.5, 40: 0}.items():
            ob.delta_rotation_euler = (math.radians(d), 0, 0); ob.keyframe_insert('delta_rotation_euler', frame=f)
    ch = bpy.data.objects['TankChain']
    for f, d in {1: 0, 20: 0.03, 26: 0, 28: 0, 31: -0.035, 34: 0.015, 37: -0.005, 40: 0}.items():
        ch.delta_location = (0, 0, d); ch.keyframe_insert('delta_location', frame=f)


if __name__ == '__main__':
    animate(build_rig())
